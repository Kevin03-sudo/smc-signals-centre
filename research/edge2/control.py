# Is it the rule, or just being in the market? Same trades count, holding time, stop; random entry days (DIP), random directions (MOM). And stress tests.
import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__))); from port import *; from dip import run,days; rng=np.random.default_rng(7)
for s in (SPX,NAS):
    g,a=days(s,960,1); real=dip.bt(s,cash=1,lo=.2,hi=.6,maxd=10,k=2.0); p=(a.ibs<.2).mean(); A=[];V=[]
    for _ in range(300):
        fake=a.ibs.values.copy(); pick=rng.random(len(a))<p; ib=np.where(pick,0.0,0.5); hold=real_h=None
        # random entry; leaves by the real exit rule (IBS>.6) or 10 days: ibs array for entries is random, for exits the real one
        ib2=np.where(pick,0.0,np.where(a.ibs>.6,1.0,.5)); t=pd.DataFrame(run(g.open.values,g.high.values,g.low.values,g.time.values,a.ix.values,a.ok.values,ib2,a.atr.values,a.c.values,a.sma.values,.2,.6,10,2.0,0,1.5),columns=['t0','t1','e','x','risk','why'])
        n=np.maximum(0,(t.t1-79200)//86400-(t.t0-79200)//86400); y=pd.to_datetime(t.t0,unit='s').dt.year; fr=y.map(lambda q:(FF[q]+3)/100); r=(t.x-t.e-fr*n/365*t.e)/t.risk; A.append(r[y<=2014].mean()); V.append(r[y>2014].mean())
    rd,rv=real.r[real.y<=2014].mean(),real.r[real.y>2014].mean(); print(f'DIP {s}: real {rd:+.3f}/{rv:+.3f}R (dev/unseen) | random entry days mean {np.mean(A):+.3f}/{np.mean(V):+.3f}R, real beats {np.mean(np.array(A)<rd):.0%}/{np.mean(np.array(V)<rv):.0%} of 300')
for s in (SPX,NAS):
    m=mom.bm(s,L=30,mult=1.5,step=2,k=.5); gross=(m.g+1.5e-4*m.e)/m.risk; c=1.5e-4*m.e/m.risk
    for lab,k in (('dev',m.y<=2014),('unseen',m.y>2014)):
        sg=rng.choice([-1,1],(2000,k.sum())); q=(sg*gross[k].values).mean(1)-c[k].mean(); print(f'MOM {s} {lab}: real {m.r[k].mean():+.3f}R, coin-flip direction mean {q.mean():+.3f}R, real beats {(q<m.r[k].mean()).mean():.1%}')
print('\nSTRESS (all three parts, dip .75% mom .5% trend 1%, plan limits):')
def go(nm,T): 
    q=[rep(equity(T,dict(DIP=.75,MOM=.5,TREND=1),(5,3,3,5),a)[0]) for a in ('2004-01-01','2015-01-01')]; print(f"  {nm:44} 2004-26 CAGR {q[0]['cagr']:5.1f}% DD {q[0]['dd']:4.1f}% Sh {q[0]['sharpe']:.2f} | 2015-26 CAGR {q[1]['cagr']:5.1f}% DD {q[1]['dd']:4.1f}% Sh {q[1]['sharpe']:.2f}")
T=trades(); go('base: 1.5bp',T)
for c,gs in ((1.0,.3),(2.0,.4),(2.5,.6),(3.0,.6),(4,1.0)): go(f'index cost {c}bp, gold {gs}',trades(c,gs))
for m in ('DIP','MOM','TREND'): go('without '+m,T[T['mod']!=m].reset_index(drop=True)); 
for m in ('DIP','MOM','TREND'): go('only '+m,T[T['mod']==m].reset_index(drop=True))
q=T.r.quantile(.99); go('best 1% of trades removed',T[T.r<q].reset_index(drop=True))
