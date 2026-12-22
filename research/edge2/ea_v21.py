import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__))); from more_markets import *; import port
M={'P':'DIP','M':'MOM','G':'TREND'}; N={'US100':'NAS100USD','US500':'SPX500USD','US30':'US30USD','GER40':'DE30EUR'}
def load21():
    o=[]
    for f,s in N.items():
        d=pd.read_csv(f'v21/{f}.csv'); d['sym']=s; d['mod']=d.rule.map(M); o.append(d)
    d=pd.read_csv('run/ea_XAUUSD.csv'); d['sym']='XAUUSD'; d['mod']='TREND'; o.append(d); d=pd.concat(o); d['r']=(d.profit+d.swap)/d.risk; d.loc[(d.sym=='DE30EUR'),'mod']='DEMOM'; d['y']=pd.to_datetime(d.t0,unit='s').dt.year; return d
if __name__=='__main__':
    E=load21()
    for s,f in (('DE30EUR','run/de.pkl'),('US30USD','run/us30.pkl')):
        p=pd.read_pickle(f).sort_values('t0').reset_index(drop=True); e=E[E.sym==s].sort_values('t0'); tol=1200 if s=='DE30EUR' else 4200
        j=pd.merge_asof(e[['t0','t1','dir','r']].rename(columns={'r':'re'}),p[['t0','t1','r','dir']].rename(columns={'t0':'t0p','t1':'t1p','dir':'dp'}).assign(t0=p.t0),on='t0',direction='nearest',tolerance=tol).drop_duplicates('t0p'); k=j.dropna(subset=['r']); same=(k.dir==k.dp)&((k.t1-k.t1p).abs()<=tol)
        print(f"{s}: EA {len(e)} avg {e.r.mean():+.4f} | research {len(p)} avg {p.r.mean():+.4f} | matched {len(k)}, same direction and exit {same.sum()}, corr {np.corrcoef(k.re,k.r)[0,1]:.4f}")
    print('EA trades, R per trade: 2003-14 | 2015-26 | 2024-26')
    for (m,s),e in E.groupby(['mod','sym']): print(f'  {m:5} {s:9}',' | '.join(f"{q.r.mean():+.3f} x{len(q)} t{q.r.mean()/q.r.std()*len(q)**.5:+.1f}" for q in (e[e.y<=2014],e[e.y>2014],e[e.y>=2024])))
    G=('2004-01-01','2015-01-01')
    def go(nm,T,R,lim=(5,3,3,5)):
        T=T.sort_values('t0').reset_index(drop=True); o=[]
        for a in G:
            h,n=port.equity(T,R,lim,a); q=port.rep(h); o.append(f"{n/((h.index[-1]-h.index[0]).days/365.25):4.0f}/yr {q['cagr']:5.1f}% fall {q['dd']:4.1f}% losing {sum(v<0 for v in q['years'])}/{len(q['years'])}"); y=q['years']
        print(f"{nm:44}",' | '.join(o),'| 2024 %+.1f 2025 %+.1f 2026 %+.1f'%tuple(y.values[-3:]))
    V2=dict(DIP=.5,MOM=.5,TREND=1); V21=dict(DIP=.35,MOM=.5,TREND=1,DEMOM=.25); old=E[~E.sym.isin(['DE30EUR','US30USD'])]; ng=E['mod']!='TREND'
    print('2004-26 | 2015-26, plan limits'); go('version 2.0, all',old,V2); go('version 2.1, all',E,V21); go('version 2.0, no gold',old[old['mod']!='TREND'],V2); go('version 2.1, no gold',E[ng],V21)
    X=E[(E.y>=2021)]; d=(X.t0+7200)//86400; bd=len(pd.bdate_range('2021-01-01','2026-12-11')); print('2021-26 before limits: trades a week %.1f, weekdays with a new trade %.0f%%'%(len(X)/bd*5,100*d.nunique()/bd))
    h=(((X.t0+7200)%86400)//3600); print('entries by South African hour',h.value_counts().sort_index().to_dict())
