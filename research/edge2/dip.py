# DIP: once a weekday at decision time D (New York minutes): IBS = (last-low)/(high-low) of the 24h before (or the cash session); buy if < lo; exit at a later decision if IBS > hi, or after maxd weekdays; hard stop k x ATR14 (daily).
import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__))); from m15 import *
def days(s,D,cash):
    g=m15(s); m=g.m.values; T=g.time.values; sess=(g.day.values+(m>=D)).astype(int)  # session = 24h ending at D
    g=g.assign(s=sess); q=g[(m>=570)&(m<D)] if cash else g
    a=q.groupby('s').agg(h=('high','max'),l=('low','min'),c=('close','last'),o=('open','first'),tl=('time','last'),n=('time','size')).reset_index()
    if not cash: # weekend sessions roll into Monday
        wd=(a.s+3)%7; a['k']=np.where(wd==5,a.s+2,np.where(wd==6,a.s+1,a.s)); a=a.groupby('k').agg(h=('h','max'),l=('l','min'),c=('c','last'),tl=('tl','last'),n=('n','sum')).reset_index()
    a=a[a.n>=(20 if cash else 50)].reset_index(drop=True)
    ix=np.searchsorted(T,a.tl.values)+1; a['ix']=np.minimum(ix,len(T)-1)   # entry bar: the next 15M candle's open
    late=(T[a.ix]-a.tl.values)>3600*3; a['ok']=~late
    pc=a.c.shift(1).fillna(a.c); tr=np.maximum(a.h,pc)-np.minimum(a.l,pc); a['atr']=tr.ewm(alpha=1/14,adjust=False).mean(); a['ibs']=(a.c-a.l)/(a.h-a.l).clip(lower=1e-9); a['sma']=a.c.rolling(200).mean()
    return g,a
@njit
def run(o,h,l,T,ix,ok,ibs,atr,c,sma,lo,hi,maxd,k,filt,spbp):
    out=[]; i=20; n=len(ix)
    while i<n-1:
        if not(ok[i] and ibs[i]<lo and (filt==0 or c[i]>sma[i])): i+=1; continue
        e=o[ix[i]]*(1+spbp/2e4); st=e-k*atr[i]; j=i+1; px=0.0; why=0; tx=0
        b=ix[i]
        while True:
            end=ix[j]
            while b<end:
                if l[b]<=st: px=min(st,o[b]); why=1; tx=T[b]; break
                b+=1
            if why: break
            if ok[j] and (ibs[j]>hi or j-i>=maxd): px=o[ix[j]]; tx=T[ix[j]]; why=2; break
            j+=1
            if j>=n: px=o[ix[n-1]]; tx=T[ix[n-1]]; why=3; break
        out.append((T[ix[i]],tx,e,px*(1-spbp/2e4),k*atr[i],why)); 
        while i<n and T[ix[i]]<tx: i+=1
        if why==3: break
    return out
def bt(s,D=960,cash=0,lo=.2,hi=.8,maxd=10,k=3.0,filt=0,sp=1.5,_c={}):
    if (s,D,cash) not in _c: _c[(s,D,cash)]=days(s,D,cash)
    g,a=_c[(s,D,cash)]
    t=pd.DataFrame(run(g.open.values,g.high.values,g.low.values,g.time.values,a.ix.values,a.ok.values,a.ibs.values,a.atr.values,a.c.values,a.sma.values,lo,hi,maxd,k,filt,sp),columns=['t0','t1','e','x','risk','why'])
    n=[nights(x,y) for x,y in zip(t.t0,t.t1)]; t['fin']=[fin_rate(x,1)*m/365*e for x,m,e in zip(t.t0,n,t.e)]
    t['pct']=(t.x-t.e-t.fin)/t.e*100; t['r']=(t.x-t.e-t.fin)/t.risk; t['atr']=t.risk/k; t['ra']=(t.x-t.e-t.fin)/t.atr; t['y']=pd.to_datetime(t.t0,unit='s').dt.year; return t
def line(t,col='ra'):
    q=[stats(t[col][m]) for m in (t.y<=2014,(t.y>2014)&(t.y<=2020),t.y>2020)]
    return ' | '.join(f"{b['avg']:+.3f} x{b['n']} t{b['t']:+.1f} pf{b['pf']:.2f} w{b['win']:.0%}" for b in q)
if __name__=='__main__':
    print('average result per trade in daily ATRs, after 1.5bp spread+slippage and swap. dev 2003-14 | 2015-20 | 2021-26')
    for s in ['SPX500USD','NAS100USD']:
        print(s); 
        for nm,kw in [('BASE 16:00 24h ibs<.2 exit>.8 10d stop3ATR',{}),('cash-session candle',dict(cash=1)),('decide 15:45',dict(D=945)),('decide 15:00',dict(D=900)),('decide 17:00(reopen)',dict(D=1020)),('decide 14:00',dict(D=840)),('decide 11:00',dict(D=660)),('lo .1',dict(lo=.1)),('lo .15',dict(lo=.15)),('lo .3',dict(lo=.3)),('hi .5',dict(hi=.5)),('hi .7',dict(hi=.7)),('hi .9',dict(hi=.9)),('max 5d',dict(maxd=5)),('max 3d',dict(maxd=3)),('max 20d',dict(maxd=20)),('stop 1.5',dict(k=1.5)),('stop 2',dict(k=2)),('stop 2.5',dict(k=2.5)),('stop 4',dict(k=4)),('stop 6',dict(k=6)),('above SMA200',dict(filt=1)),('cost 3bp',dict(sp=3)),('cost 5bp',dict(sp=5))]:
            print(f'  {nm:42}',line(bt(s,**kw)))
