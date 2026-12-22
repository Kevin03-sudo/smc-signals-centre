import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__))); from more_markets import *; rng=np.random.default_rng(3)
w=sys.argv[1]
Y=lambda t,a,b:t[(t.y>=a)&(t.y<=b)]
if w=='de':
    print('Germany 40 momentum, R per trade: 2003-14 | 2015-20 | 2021-26 | all')
    for nm,kw in [('as the EA',{}),('cost 0.8',dict(cost=.8)),('cost 1',dict(cost=1.)),('cost 2',dict(cost=2.)),('cost 3',dict(cost=3.)),('band 1',dict(mult=1.)),('band 1.25',dict(mult=1.25)),('band 2',dict(mult=2.)),('14 days',dict(L=14)),('20 days',dict(L=20)),('stop .75',dict(k=.75)),('stop 1',dict(k=1.))]: print(f'  {nm:10}',cell(mo('DE30EUR',**kw)))
    t=mo('DE30EUR'); g=(t.g+1.5e-4*t.e)/t.risk; c=1.5e-4*t.e/t.risk
    for a,b in ((2003,2014),(2015,2026)):
        k=(t.y>=a)&(t.y<=b); q=(rng.choice([-1,1],(2000,k.sum()))*g[k].values).mean(1)-c[k].mean(); print(f'  {a}-{b}: beats {(q<t.r[k].mean()).mean():.1%} of coin-flip directions')
    print('  by year',{int(y):round(v,1) for y,v in t.groupby('y').r.sum().items()})
if w=='us30':
    print('US 30 dip: 2003-14 | 2015-20 | 2021-26 | all'); 
    for c in (1.,1.5,3.,4.): print(f'  cost {c}',cell(di('US30USD',cost=c)))
    g,h=dip.bt.__defaults__[-1][('US30USD',960,1)]
    for nm,kw in [('buy under 10%',dict(lo=.1)),('buy under 30%',dict(lo=.3)),('sell over 80%',dict(hi=.8)),('stop 3',dict(k=3.)),('max 5',dict(maxd=5))]: print(f'  {nm:14}',cell(dip.bt('US30USD',**{**dict(D=960,cash=1,lo=.2,hi=.6,maxd=10,k=2.0,sp=1.5),**kw})))
    p=(h.ibs<.2).mean(); A=[];V=[]
    for _ in range(100):
        ib=np.where(rng.random(len(h))<p,0.,np.where(h.ibs>.6,1.,.5)); dip.bt.__defaults__[-1][('X',960,1)]=(g,h.assign(ibs=ib)); q=dip.bt('X',D=960,cash=1,lo=.2,hi=.6,maxd=10,k=2.,sp=1.5); A.append(q.r[q.y<=2014].mean()); V.append(q.r[q.y>2014].mean())
    r=di('US30USD'); print(f"  beats random entry days: {np.mean(np.array(A)<r.r[r.y<=2014].mean()):.0%} / {np.mean(np.array(V)<r.r[r.y>2014].mean()):.0%}; by year",{int(y):round(v,1) for y,v in r.groupby('y').r.sum().items()})
if w=='loose':
    print('US 500 + NASDAQ 100 momentum with looser settings: trades a year, R per trade, total R a year (2003-14 | 2015-20 | 2021-26)')
    for nm,kw in [('band 1.5, every 30m (now)',dict(mult=1.5)),('band 1.25',dict(mult=1.25)),('band 1.0',dict(mult=1.)),('band 0.75',dict(mult=.75)),('band 1.5, every 15m',dict(mult=1.5,step=1)),('band 1.0, every 15m',dict(mult=1.,step=1))]:
        T=pd.concat([mom.bm(s,**{**dict(L=30,step=2,k=.5,last=24,sp=1.5),**kw}) for s in ('SPX500USD','NAS100USD')]); print(f'  {nm:28}',' | '.join(f"{len(q)/n:4.0f}/yr {q.r.mean():+.3f}R {q.r.sum()/n:+6.1f}R/yr" for q,n in ((Y(T,2003,2014),11.8),(Y(T,2015,2020),6),(Y(T,2021,2026),5.95))))
    print('US 500 + NASDAQ 100 dip')
    for nm,kw in [('buy under 20% (now)',{}),('buy under 25%',dict(lo=.25)),('buy under 30%',dict(lo=.3)),('buy under 40%',dict(lo=.4))]:
        T=pd.concat([dip.bt(s,**{**dict(cash=1,lo=.2,hi=.6,maxd=10,k=2.),**kw}) for s in ('SPX500USD','NAS100USD')]); print(f'  {nm:28}',' | '.join(f"{len(q)/n:4.0f}/yr {q.r.mean():+.3f}R {q.r.sum()/n:+6.1f}R/yr" for q,n in ((Y(T,2003,2014),11.8),(Y(T,2015,2020),6),(Y(T,2021,2026),5.95))))
