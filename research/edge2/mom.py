# MOM on 15M candles: noise-area breakout. Check at 10:00,10:30..15:30 NY; flat at 16:00. band = mult x average |close/open930-1| at that minute over the last L sessions, around max/min(open930, previous 16:00 close). Hard stop = k x ATR14 of the cash session... at the broker.
import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__))); from m15 import *
def cube(s):
    g=m15(s); g=g[(g.m>=570)&(g.m<960)&(g.wd<5)]; cnt=g.groupby('day').size(); ok=cnt[cnt>=24].index; g=g[g.day.isin(ok)]
    ix=pd.MultiIndex.from_product([ok,range(570,960,15)]); q=g.drop_duplicates(['day','m']).set_index(['day','m']).reindex(ix); c=q.close.groupby(level=0).ffill().groupby(level=0).bfill(); f=lambda x:x.fillna(c).values.reshape(-1,26)
    days=np.array(ok); y=pd.to_datetime(days,unit='D').year.values; return days,y,f(q.open),f(q.high),f(q.low),c.values.reshape(-1,26)
@njit
def mom(o,h,l,c,L,mult,step,k,spbp,sides,last,maxtr):
    D,n=c.shape; out=[]; mv=np.abs(c/o[:,:1]-1); rng=np.zeros(D); atr=np.zeros(D)
    for d in range(D):
        pc=c[d-1,n-1] if d else o[d,0]; rng[d]=max(h[d].max(),pc)-min(l[d].min(),pc)
    for d in range(max(L,14),D):
        a=rng[d-14:d].mean(); U0=max(o[d,0],c[d-1,n-1]); D0=min(o[d,0],c[d-1,n-1]); pos=0; e=0.0; st=0.0; nt=0; k0=0; cost=spbp/1e4
        for b in range(1,n):
            if pos!=0 and (pos>0 and l[d,b]<=st or pos<0 and h[d,b]>=st):
                x=min(st,o[d,b]) if pos>0 else max(st,o[d,b]); out.append((d,pos,k0,b,pos*(x-e)-cost*e,k*a,e,1)); pos=0
            t=b+1 # closes at 570+15*t
            if t%step!=0 and b!=n-1: continue
            s=mv[d-L:d,b].mean(); up=U0*(1+mult*s); dn=D0*(1-mult*s); px=c[d,b]
            if pos!=0 and (b==n-1 or pos>0 and px<up or pos<0 and px>dn):
                out.append((d,pos,k0,b,pos*(px-e)-cost*e,k*a,e,2)); pos=0
            if pos==0 and t<=last and nt<maxtr:
                if px>up and sides>=0: pos=1
                elif px<dn and sides<=0: pos=-1
                if pos!=0: e=px; st=e-pos*k*a; nt+=1; k0=b
    return out
_C={}
def bm(s,L=14,mult=1.0,step=2,k=1.0,sp=1.5,sides=0,last=24,maxtr=9):
    if s not in _C: _C[s]=cube(s)
    days,y,o,h,l,c=_C[s]; t=pd.DataFrame(mom(o,h,l,c,L,mult,step,k,sp,sides,last,maxtr),columns='d dir k0 k1 g risk e why'.split()); t['y']=y[t.d]; t['day']=days[t.d]; t['r']=t.g/t.risk; t['ra']=t.r*k; t['pct']=t.g/t.e*100; return t
def line(t,col='ra'):
    q=[stats(t[col][m]) for m in (t.y<=2008,(t.y>2008)&(t.y<=2014),(t.y>2014)&(t.y<=2020),t.y>2020)]
    return ' | '.join(f"{b['avg']:+.3f} x{b['n']} t{b['t']:+.1f} pf{b['pf']:.2f}" for b in q)
if __name__=='__main__':
    print('avg per trade in session ATRs after 1.5bp: 2003-08 | 2009-14 || 2015-20 | 2021-26')
    for s in ['SPX500USD','NAS100USD']:
        print(s)
        for nm,kw in [('BASE L14 x1 30m stop1',{}),('x1.25',dict(mult=1.25)),('x1.5',dict(mult=1.5)),('x2',dict(mult=2)),('x.75',dict(mult=.75)),('L20',dict(L=20)),('L30',dict(L=30)),('every 15m',dict(step=1)),('every 60m',dict(step=4)),('stop .5',dict(k=.5)),('stop .75',dict(k=.75)),('stop 2',dict(k=2)),('longs',dict(sides=1)),('shorts',dict(sides=-1)),('no entry after 15:00',dict(last=22)),('no entry after 14:00',dict(last=18)),('1 trade/day',dict(maxtr=1)),('2 trades/day',dict(maxtr=2)),('cost 0',dict(sp=0)),('cost 3bp',dict(sp=3))]:
            print(f'  {nm:24}',line(bm(s,**kw)))
