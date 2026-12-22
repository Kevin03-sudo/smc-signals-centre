# Gold trend, long only (and both), trade based on H1 path: daily close (17:00 NY) decides; entry next H1 open; stop = k ATR14 trailing from highest close (chandelier); trend filter; after spread 0.30 + swap
import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__))); from common import *; from numba import njit; import itertools
def prep(s):
    g=pd.read_parquet(P+f'data/pq/{s}_60.parquet'); ny=pd.to_datetime(g.time,unit='s',utc=True).dt.tz_convert('America/New_York'); q=(ny+pd.Timedelta(hours=7)).dt.tz_localize(None).dt.normalize(); g['k']=(q-pd.Timestamp('1970-01-01')).dt.days.values
    a=g.groupby('k').agg(h=('high','max'),l=('low','min'),c=('close','last'),n=('time','size')).reset_index(); a=a[((a.k+3)%7<5)&(a.n>=8)].reset_index(drop=True); lastix=g.reset_index().groupby('k')['index'].max(); a['ix']=np.minimum(lastix.loc[a.k].values+1,len(g)-1)
    pc=a.c.shift().fillna(a.c); a['atr']=(np.maximum(a.h,pc)-np.minimum(a.l,pc)).ewm(alpha=1/14,adjust=False).mean(); return g,a
@njit
def tr(o,h,l,T,ix,c,atr,up,dn,xl,xs,k,trail,side,sp,warm):
    out=[]; i=warm; n=len(ix)
    while i<n-1:
        d=1 if (up[i] and side>=0) else (-1 if (dn[i] and side<=0) else 0)
        if d==0: i+=1; continue
        e=o[ix[i]]+d*sp/2; r0=k*atr[i]; st=e-d*r0; best=c[i]; j=i+1; b=ix[i]; px=0.0; tx=0; why=0
        while True:
            end=ix[j]
            while b<end:
                if d>0 and l[b]<=st: px=min(st,o[b]); tx=T[b]; why=1; break
                if d<0 and h[b]>=st: px=max(st,o[b]); tx=T[b]; why=1; break
                b+=1
            if why: break
            best=max(best,c[j]) if d>0 else min(best,c[j])
            if trail: 
                ns=best-d*k*atr[j]; st=max(st,ns) if d>0 else min(st,ns)
            if (d>0 and xl[j]) or (d<0 and xs[j]): px=o[ix[j]]; tx=T[ix[j]]; why=2; break
            j+=1
            if j>=n: px=o[ix[n-1]]; tx=T[ix[n-1]]; why=3; break
        out.append((T[ix[i]],tx,d,e,px-d*sp/2,r0,why)); i=max(i+1,j if why==2 else j)
        if why==3: break
    return out
_G={}
def bg(s='XAUUSD',ent='donch20',ex='sma50',k=3.0,trail=1,side=1,filt='sma200',sp=None):
    if s not in _G: _G[s]=prep(s)
    g,a=_G[s]; c=a.c; f=np.zeros(len(a),bool); hh=lambda n:a.h.rolling(n).max().shift(); ll=lambda n:a.l.rolling(n).min().shift(); m=lambda n:c.rolling(n).mean()
    F=(c>m(200)).values if filt=='sma200' else (c>c.shift(252)).values if filt=='mom12' else np.ones(len(a),bool); Fs=~F if filt else np.ones(len(a),bool)
    if ent.startswith('donch'): n=int(ent[5:]); up=(c>hh(n)).values&F; dn=(c<ll(n)).values&Fs
    elif ent=='state': up=F; dn=Fs
    elif ent=='ibs': ib=(c-a.l)/(a.h-a.l); up=(ib<.2).values&F; dn=(ib>.8).values&Fs
    if ex.startswith('sma'): n=int(ex[3:]); xl=(c<m(n)).values; xs=(c>m(n)).values
    elif ex.startswith('don'): n=int(ex[3:]); xl=(c<ll(n)).values; xs=(c>hh(n)).values
    elif ex=='ibs': ib=(c-a.l)/(a.h-a.l); xl=(ib>.6).values; xs=(ib<.4).values
    else: xl=xs=f
    sp=SP.get(s,0.3) if sp is None else sp
    t=pd.DataFrame(tr(g.open.values,g.high.values,g.low.values,g.time.values,a.ix.values,c.values,a.atr.values,up,dn,xl,xs,k,trail,side,sp,253),columns='t0 t1 dir e x risk why'.split())
    t['fin']=[fin_rate(p,d)*nights(p,q)/365*e for p,q,d,e in zip(t.t0,t.t1,t.dir,t.e)]; t['r']=(t.dir*(t.x-t.e)-t.fin)/t.risk; t['y']=pd.to_datetime(t.t0,unit='s').dt.year; t['days']=(t.t1-t.t0)/86400; return t
def line(t): return ' | '.join(f"{b['avg']:+.3f}R x{b['n']} t{b['t']:+.1f} pf{b['pf']:.2f} tot{b['tot']:+.0f} dd{b['dd']:.0f}" if b['n']>1 else '-' for b in [stats(t.r[m]) for m in (t.y<=2014,(t.y>2014)&(t.y<=2020),t.y>2020)])
if __name__=='__main__':
    print('GOLD per trade in R after spread and swap: 2007-14 | 2015-20 | 2021-26')
    for ent,ex,k,trl,filt in [('donch20','none',3,1,'sma200'),('donch55','none',3,1,'sma200'),('donch20','don10',3,0,'sma200'),('donch55','don20',3,0,'sma200'),('donch20','sma50',3,0,'sma200'),('state','sma200',3,1,'sma200'),('state','sma200',5,1,'sma200'),('donch20','none',4,1,'sma200'),('donch20','none',5,1,'sma200'),('donch20','none',3,1,''),('donch20','none',3,1,'mom12'),('ibs','ibs',2,0,'sma200'),('ibs','ibs',2,0,'')]:
        t=bg(ent=ent,ex=ex,k=k,trail=trl,filt=filt); t2=bg(ent=ent,ex=ex,k=k,trail=trl,filt=filt,side=-1); print(f'{ent:8}{ex:7} k{k} trail{trl} {filt:7} hold {t.days.mean():3.0f}d LONG',line(t)); print(f'{"":46}SHORT',line(t2))
