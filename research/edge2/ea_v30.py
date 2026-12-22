from ea_v30_match import *; import port,glob
def allt():
    o=[]
    for m in ('US100','US500','US30'): o.append(ea(f'v30/{m}.csv').assign(sym=m))
    o.append(ea('v21/GER40.csv').assign(sym='GER40',rule='N'))
    for f in ('g_2006','g_2011','g_2016','g_2021'): o.append(ea(f'v30/{f}.csv').assign(sym='XAUUSD'))
    d=pd.concat(o); d=d[d.rule!='rule']; d['mod']=d.rule.map({'L':'SW','M':'MOM','N':'DEMOM','T':'SG'}); d['r']=d.R; return d
if __name__=='__main__':
    X=allt(); print('R per trade: 2003-14 | 2015-20 | 2021-26')
    for (m,s),e in X.groupby(['mod','sym']): print(f'  {m:6}{s:7}',ln(e))
    V=dict(SW=.5,SG=1.,MOM=.5,DEMOM=.25)
    def go(nm,T,R):
        T=T.sort_values('t0').reset_index(drop=True); o=[]
        for a in ('2004-01-01','2015-01-01'):
            h,n=port.equity(T[['t0','t1','r','mod','sym','dir']],R,(5,3,3,5),a); p=port.rep(h); y=p['years']; o.append(f"{n/((h.index[-1]-h.index[0]).days/365.25):4.0f}/yr {p['cagr']:5.1f}% fall {p['dd']:4.1f}% Sh {p['sharpe']:.2f} losing {sum(v<0 for v in y)}/{len(y)}")
        print(f'{nm:44}',' | '.join(o),'|',' '.join(f'{k}:{v:+.1f}' for k,v in list(y.items())[-6:]))
    print('plan limits: 2004-26 | 2015-26'); smc=X['mod'].isin(['SW','SG'])
    go('version 3 as delivered',X,V); go('SMC only',X[smc],V); go('SMC only, no gold',X[X['mod']=='SW'],V); go('version 3, no gold',X[X['mod']!='SG'],V); go('SMC only, sweeps at 1%',X[smc],dict(V,SW=1.)); go('version 3 without Germany 40',X[X['mod']!='DEMOM'],V)
    b=X[X.y>2014].copy(); b=b[b.r<b.r.quantile(.99)]; go('version 3, best 1% of trades removed',pd.concat([X[X.y<=2014],b]),V)
    z=X[X.y>=2021]; bd=len(pd.bdate_range('2021-01-01','2026-12-11')); print('before limits since 2021: trades a week %.1f, SMC trades a week %.1f'%(len(z)/bd*5,z['mod'].isin(['SW','SG']).sum()/bd*5))
