import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__))); from more_markets import *; import port,match
E=match.load()[['t0','t1','r','mod','sym','dir']]
def momt(s):
    tz,a,b,c=S[s]; m=mo(s); d=pd.to_datetime(m.day,unit='D')
    f=lambda k:((d+pd.to_timedelta(a+15*(k+1),unit='m')).dt.tz_localize(tz).dt.tz_convert('UTC')-pd.Timestamp('1970-01-01',tz='UTC')).dt.total_seconds().astype('int64')
    return pd.DataFrame(dict(t0=f(m.k0),t1=f(m.k1),r=m.r,mod='DEMOM',sym=s,dir=m.dir))
DE=momt('DE30EUR'); U=di('US30USD')[['t0','t1','r']].assign(mod='DIP',sym='US30USD',dir=1); DE.to_pickle('run/de.pkl'); U.to_pickle('run/us30.pkl')
W=lambda t:t.assign(w=pd.to_datetime(t.t1,unit='s').dt.to_period('W')).groupby('w').r.sum()
x=pd.concat([W(DE),W(U),W(E[(E['mod']=='MOM')]),W(E[E['mod']=='DIP'])],axis=1).fillna(0); x.columns=['DE mom','US30 dip','US mom','US dip']; print(x.corr().round(2).to_string())
def go(nm,T,R,lim):
    T=T.sort_values('t0').reset_index(drop=True); o=[]
    for a in ('2004-01-01','2015-01-01'):
        h,n=port.equity(T,R,lim,a); q=port.rep(h); yrs=(h.index[-1]-h.index[0]).days/365.25; o.append(f"{n/yrs:4.0f}/yr {q['cagr']:5.1f}% fall {q['dd']:4.1f}% Sh {q['sharpe']:.2f}")
    print(f"{nm:52}",' | '.join(o),'| 2024 %+.1f 2025 %+.1f 2026 %+.1f'%tuple(q['years'].values[-3:]))
L=(5,3,3,5); L8=(8,4,3,5)
print('trades a year, average a year, deepest fall: 2004-26 | 2015-26')
R=lambda d,m,g,x=0:dict(DIP=d,MOM=m,TREND=g,DEMOM=x)
go('version 2 now',E,R(.5,.5,1),L)
go('+ Germany 40 at 0.25%',pd.concat([E,DE]),R(.5,.5,1,.25),L); go('+ Germany 40 at 0.5%',pd.concat([E,DE]),R(.5,.5,1,.5),L)
go('+ US 30 dips, dips at 0.35%',pd.concat([E,U]),R(.35,.5,1),L)
go('+ both (dips 0.35, Germany 0.25)',pd.concat([E,U,DE]),R(.35,.5,1,.25),L); go('+ both (dips 0.35, Germany 0.5)',pd.concat([E,U,DE]),R(.35,.5,1,.5),L); go('  same, limits 8 trades, 4 losses',pd.concat([E,U,DE]),R(.35,.5,1,.25),L8)
T=pd.concat([E,U,DE]); T=T[T.t0>=pd.Timestamp('2021-01-01').timestamp()]; d=(T.t0+7200)//86400; c=T.groupby(d).size(); bd=len(pd.bdate_range('2021-01-01','2026-12-11')); print('days with a trade since 2021:',f'{len(c)/bd:.0%}','now:',f"{len(set((E.t0[E.t0>=1609459200]+7200)//86400))/bd:.0%}",'average on those days',round(c.mean(),1))
