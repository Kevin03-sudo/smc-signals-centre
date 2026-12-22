# the portfolio from the EA's own trades (code run in the simulated broker), with the plan's limits across all three markets
import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__))); import port,match; from common import *
E=match.load(); 
def show(D,rk,nm,lim=(5,3,3,5)):
    D=D.sort_values('t0').reset_index(drop=True)
    for a in ('2004-01-01','2015-01-01'):
        h,n=port.equity(D,rk,lim,a); q=port.rep(h); print(f"{nm:26} from {a[:4]} n {n} CAGR {q['cagr']:.1f}% DD {q['dd']:.1f}% Sh {q['sharpe']:.2f} losing {(q['years']<0).sum()}/{len(q['years'])}",' '.join(f"{i.year%100:02d}:{v:+.1f}" for i,v in q['years'].items()) if a[:4]=='2004' else '')
if __name__=='__main__':
    R=dict(DIP=.5,MOM=.5,TREND=1); show(E,R,'defaults, 3 markets'); show(E[E['mod']!='TREND'],R,'defaults, indices only'); show(E,dict(DIP=1,MOM=1,TREND=1),'1% each'); show(E,dict(DIP=.25,MOM=.25,TREND=.5),'half risk')
    E['y']=pd.to_datetime(E.t0,unit='s').dt.year
    for (m,s),t in E.groupby(['mod','sym']): print(m,s,' | '.join(f"{nm} {q['avg']:+.3f}R x{q['n']} pf{q['pf']:.2f} w{q['win']:.0%} t{q['t']:+.1f}" for nm,q in (('03-14',stats(t.r[t.y<=2014])),('15-26',stats(t.r[t.y>2014])),('24-26',stats(t.r[t.y>=2024])))))
