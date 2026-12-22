import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__))); from common import *; import dip,mom,gold,warnings; warnings.filterwarnings('ignore')
SPX,NAS,XAU='SPX500USD','NAS100USD','XAUUSD'
def trades(costbp=1.5,goldsp=0.30):
    out=[]
    for s in (SPX,NAS):
        t=dip.bt(s,cash=1,lo=.2,hi=.6,maxd=10,k=2.0,sp=costbp); t['mod']='DIP'; t['sym']=s; t['dir']=1; out.append(t[['t0','t1','r','mod','sym','dir']])
        m=mom.bm(s,L=30,mult=1.5,step=2,k=.5,sp=costbp,last=24); 
        base=pd.to_datetime(m.day,unit='D'); 
        f=lambda k:(base+pd.to_timedelta(570+15*(k+1),unit='m')).dt.tz_localize('America/New_York').dt.tz_convert('UTC').dt.tz_localize(None).astype('int64')//10**(9 if str(base.dtype)=='datetime64[ns]' else 0)
        q=(base+pd.to_timedelta(570+15*(m.k0+1),unit='m')).dt.tz_localize('America/New_York').dt.tz_convert('UTC'); w=(base+pd.to_timedelta(570+15*(m.k1+1),unit='m')).dt.tz_localize('America/New_York').dt.tz_convert('UTC')
        e=pd.Timestamp('1970-01-01',tz='UTC'); m['t0']=((q-e).dt.total_seconds()).astype('int64'); m['t1']=((w-e).dt.total_seconds()).astype('int64'); m['mod']='MOM'; m['sym']=s; out.append(m[['t0','t1','r','mod','sym','dir']])
    g=gold.bg(XAU,ent='donch20',ex='none',k=3.0,trail=1,filt='sma200',sp=goldsp); g['mod']='TREND'; g['sym']=XAU; out.append(g[['t0','t1','r','mod','sym','dir']])
    return pd.concat(out).sort_values('t0').reset_index(drop=True)
def equity(T,risk,lim=None,start='2004-01-01',compound=True,cost=None):
    """risk: {mod: % of balance per trade}; P/L booked at exit; lim = plan limits on UTC+2 days"""
    T=T[T.t0>=pd.Timestamp(start).timestamp()]; ev=sorted([(t,1,i) for i,t in enumerate(T.t0)]+[(t,0,i) for i,t in enumerate(T.t1)]); bal=1.0; rk={}; R=T.r.values; M=T['mod'].values; hist=[]; day=wk=None; nd=0; ls=0; dp=wp=0.; taken=0
    for t,k,i in ev:
        d=(t+7200)//86400; w=(d+3)//7
        if d!=day: day=d; nd=0; ls=0; dp=0.
        if w!=wk: wk=w; wp=0.
        if k==1:
            if lim and (nd>=lim[0] or ls>=lim[1] or dp<=-lim[2] or wp<=-lim[3]): continue
            rk[i]=(bal if compound else 1.0)*risk[M[i]]/100; nd+=1; taken+=1
        elif i in rk:
            p=rk.pop(i)*R[i]; dp+=p/bal*100 if compound else p*100; wp+=p/bal*100 if compound else p*100; ls=ls+1 if p<0 else 0; bal+=p; hist.append((t,bal))
    h=pd.Series([x[1] for x in hist],index=pd.to_datetime([x[0] for x in hist],unit='s')); return h,taken
def rep(h):
    e=h.values; dd=(1-e/np.maximum.accumulate(np.r_[1.0,e])[1:]).max(); yrs=(h.index[-1]-h.index[0]).days/365.25; d=h.resample('W').last().ffill(); r=d.pct_change().dropna()
    y=h.resample('YE').last(); yr=(y/y.shift(1).fillna(1)-1)*100; return dict(cagr=(e[-1]**(1/yrs)-1)*100,dd=dd*100,sharpe=r.mean()/r.std()*52**.5,years=yr)
if __name__=='__main__':
    print('trend rule on the indices (R after swap):'); 
    for s in (SPX,NAS,'US30USD','US2000USD'): print('  ',s,gold.line(gold.bg(s,ent='donch20',ex='none',k=3.0,filt='sma200',sp={'SPX500USD':.5,'NAS100USD':1.5}.get(s,2.))))
    T=trades(); T.to_pickle(P+'run/port.pkl'); T['y']=pd.to_datetime(T.t0,unit='s').dt.year
    for (m,s),t in T.groupby(['mod','sym']):
        q=[stats(t.r[k]) for k in (t.y<=2014,t.y>2014)]; print(f'{m:6}{s:10}',' | '.join(f"{b['avg']:+.3f}R x{b['n']} t{b['t']:+.1f} pf{b['pf']:.2f} w{b['win']:.0%} dd{b['dd']:.0f}R" for b in q))
    # weekly correlations
    W=T.assign(w=pd.to_datetime(T.t1,unit='s').dt.to_period('W')).pivot_table(index='w',columns=['mod','sym'],values='r',aggfunc='sum').fillna(0); print(W.corr().round(2).to_string())
    for nm,rk,l in [('1% each',dict(DIP=1,MOM=1,TREND=1),None),('1% each + plan limits',dict(DIP=1,MOM=1,TREND=1),(5,3,3,5)),('dip.75 mom.5 trend1',dict(DIP=.75,MOM=.5,TREND=1),(5,3,3,5)),('dip.5 mom.5 trend1',dict(DIP=.5,MOM=.5,TREND=1),(5,3,3,5))]:
        for a in ('2004-01-01','2015-01-01'):
            h,n=equity(T,rk,l,a); q=rep(h); print(f"{nm:24} from {a[:4]} trades {n} CAGR {q['cagr']:.1f}% maxDD {q['dd']:.1f}% Sharpe {q['sharpe']:.2f} losing years {(q['years']<0).sum()}/{len(q['years'])}")
        print('   ',' '.join(f"{i.year}:{v:+.0f}" for i,v in rep(equity(T,rk,l)[0])['years'].items()))
