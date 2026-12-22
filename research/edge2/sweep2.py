from sweep import *; w=sys.argv[1]
def dtrend(m,day='utc'): # the strategy's own Daily direction: a close beyond the last confirmed 3-bar swing (UTC days), known when the day ends
    d,_,_=get(m); g=d.assign(k=d.t//86400000).groupby('k').agg(h=('h','max'),l=('l','min'),c=('c','last')); g=g[(g.index.values+4)%7%6!=0]; h,l,c=g.h.values,g.l.values,g.c.values; n=len(g); tr=0; hi=lo=np.nan; o=np.zeros(n,int)
    for i in range(n):
        j=i-3
        if j>=3:
            if h[j]>max(np.delete(h[j-3:j+4],3)): hi=h[j]
            if l[j]<min(np.delete(l[j-3:j+4],3)): lo=l[j]
        if c[i]>hi: tr=1
        if c[i]<lo: tr=-1
        o[i]=tr
    return g.index.values,o
if w=='trend':
    for m in ('US100','US500','US30'):
        k,o=dtrend(m); ev=events(m); d=get(m)[0]; day=d.t.values[np.minimum(ev[0],len(d)-1)]//86400000; T=o[np.maximum(np.searchsorted(k,day)-1,0)]
        for nm,q in (('Daily direction up',T>0),('Daily direction down',T<0)): print(f'  {m:7}{nm:22}',ln(bt(m,ev=tuple(x[q] for x in ev))))
if w=='gold':
    from smcsim import feat,sim,line,daily,bars; m='XAUUSD'; rng=np.random.default_rng(4)
    s,b,g=feat(m); up=s.d_c>s.d_ma200; s=s[s.bp>=12]; up=up[s.index]
    for nm,q in (('swing buys',s.st=='swing'),('intraday buys',s.st=='intraday'),('both stacks',s.st!='')):
        for k in (2.,3.,4.): print(f'  gold, uptrend, {nm:14} trail {k} ATR',line(sim(m,s[q&up&(s.dir>0)].copy(),b,g,'trail',k)))
    hh=(s.d_c>=s.d_hh20-1.0*s.d_atr); print('  both stacks, within 1 ATR of the 20-day high     ',line(sim(m,s[up&hh&(s.dir>0)].copy(),b,g,'trail',3.)))
    x=s[up&(s.dir>0)]; A=[];pv=g.shift(1).reindex(b.td); ok=np.flatnonzero((pv.c>pv.ma200).values&(b.nm.values>0)); ok=ok[ok<len(b)-200]
    for _ in range(60):
        e=np.sort(rng.choice(ok,len(x)//4,replace=False)); r=pd.DataFrame(dict(m=m,st='swing',kind='r',dir=1,market=1,i=e,px=b.o.values[e],sl=0.,tp=0.,d_atr=pv.atr.values[e],y=pd.to_datetime(b.td.values[e]).year)); z=sim(m,r,b,g,'trail',3.); A.append((z.R[z.y<=2014].mean(),z.R[z.y>2014].mean()))
    print('  random buys in the same uptrends, 3 ATR trail: average',np.round(np.mean(A,0),3),'10%-90%',np.round(np.percentile(A,[10,90],axis=0),3).tolist())
if w=='port':
    import port; from v21 import load21; E=load21(); B=pd.concat([bt(m).assign(sym=m,mod='SW',dir=1) for m in ('US100','US500','US30')]); from smcsim import feat,sim
    s,b,g=feat('XAUUSD'); z=sim('XAUUSD',s[(s.bp>=12)&(s.d_c>s.d_ma200)&(s.dir>0)].copy(),b,g,'trail',3.); G=pd.DataFrame(dict(t0=b.t.values[z.i]//1000,t1=b.t.values[z.i1]//1000+900,r=z.R.values,sym='XAUUSD',mod='SG',dir=1)); B=B.rename(columns={'R':'r'}); C=['t0','t1','r','mod','sym','dir']; S=pd.concat([B[C],G[C]]); S.to_pickle('smc/S.pkl')
    W=lambda t:t.assign(w=pd.to_datetime(t.t1,unit='s').dt.to_period('W')).groupby('w').r.sum(); q=pd.concat([W(B),W(E[E['mod']=='DIP']),W(E[E['mod']=='MOM']),W(G),W(E[E['mod']=='TREND'])],axis=1).fillna(0); q.columns=['sweep','dip','mom','smcgold','trend']; print(q.corr().round(2).to_string())
    def go(nm,T,R):
        T=T.sort_values('t0').reset_index(drop=True); o=[]
        for a in ('2004-01-01','2015-01-01'):
            h,n=port.equity(T,R,(5,3,3,5),a); p=port.rep(h); y=p['years']; o.append(f"{n/((h.index[-1]-h.index[0]).days/365.25):4.0f}/yr {p['cagr']:5.1f}% fall {p['dd']:4.1f}% Sh {p['sharpe']:.2f} losing {sum(v<0 for v in y)}/{len(y)}")
        print(f'{nm:52}',' | '.join(o),'| 2022 %+.1f 2023 %+.1f 2024 %+.1f 2025 %+.1f 2026 %+.1f'%tuple(y.values[-5:]))
    V=dict(DIP=.35,MOM=.5,TREND=1,DEMOM=.25); X=E[C]
    go('version 2.1 (no SMC trades)',X,V)
    for r in (.5,.75,1.): go(f'SMC only: sweeps {r}%, gold 1%',S,dict(SW=r,SG=1))
    go('SMC .5 + momentum only',pd.concat([S,X[X['mod'].isin(['MOM','DEMOM'])]]),dict(SW=.5,SG=1,**V)); go('SMC .35 + all of 2.1 (one gold rule)',pd.concat([S,X[X['mod']!='TREND']]),dict(SW=.35,SG=1,**V))
