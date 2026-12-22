# the EA's momentum and dip rules, numbers unchanged, on other markets in each market's own session
import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__))); from common import *; import mom,dip,glob
S={ # market: time zone, open, close (local minutes), assumed cost in 1/100 %
'US30USD':('America/New_York',570,960,1.5),'US2000USD':('America/New_York',570,960,3),'DE30EUR':('Europe/Berlin',540,1050,1.5),'EU50EUR':('Europe/Berlin',540,1050,3),'FR40EUR':('Europe/Berlin',540,1050,2.5),'UK100GBP':('Europe/London',480,990,2),
'JP225USD':('Asia/Tokyo',540,900,2.5),'AU200AUD':('Australia/Sydney',600,960,2.5),'HK33HKD':('Asia/Hong_Kong',570,960,4),
'EURUSD':('Europe/London',480,990,1),'GBPUSD':('Europe/London',480,990,1.2),'USDJPY':('Europe/London',480,990,1.2),'GBPJPY':('Europe/London',480,990,2),'XAGUSD':('America/New_York',570,960,8),'WTICOUSD':('America/New_York',540,870,6),'BTCUSD':('America/New_York',570,960,6)}
def load(s):
    tz,a,b,c=S[s]; f=P+f'data/pq/{s}_loc15.parquet'
    if os.path.exists(f): return pd.read_parquet(f)
    fs=glob.glob(P+f'data/oanda/OANDA_{s}_*/5/*.parquet'); d=pd.concat([pd.read_parquet(x,columns=['time','open','high','low','close']) for x in fs]).drop_duplicates('time').sort_values('time')
    g=d.groupby(d.time//900*900).agg(open=('open','first'),high=('high','max'),low=('low','min'),close=('close','last')).reset_index()
    l=pd.to_datetime(g.time,unit='s',utc=True).dt.tz_convert(tz); g['m']=(l.dt.hour*60+l.dt.minute).values; g['wd']=l.dt.dayofweek.values; g['day']=(l.dt.normalize().dt.tz_localize(None)-pd.Timestamp('1970-01-01')).dt.days.values; g['y']=l.dt.year.values
    g=g[g.wd<5].reset_index(drop=True); g.to_parquet(f); return g
def cube(s):
    tz,a,b,c=S[s]; g=load(s); n=(b-a)//15; q=g[(g.m>=a)&(g.m<b)]; cnt=q.groupby('day').size(); ok=cnt[cnt>=n-(8 if s=='JP225USD' or s=='HK33HKD' else 2)].index; q=q[q.day.isin(ok)]
    ix=pd.MultiIndex.from_product([ok,range(a,b,15)]); q=q.set_index(['day','m']).reindex(ix); c=q.close.groupby(level=0).ffill().groupby(level=0).bfill(); f=lambda x:x.fillna(c).values.reshape(-1,n)
    D=np.array(ok); return D,pd.to_datetime(D,unit='D').year.values,f(q.open),f(q.high),f(q.low),c.values.reshape(-1,n)
def mo(s,cost=None,L=30,mult=1.5,k=.5):
    c=S[s][3] if cost is None else cost
    if s not in mom._C: mom._C[s]=cube(s)
    return mom.bm(s,L=L,mult=mult,step=2,k=k,sp=c,last=mom._C[s][2].shape[1]-2)
def di(s,cost=None):
    tz,a,b,c=S[s]; c=c if cost is None else cost; g=load(s); T=g.time.values
    key=(s,b,1); D=dip.bt.__defaults__[-1]
    if key not in D:
        q=g[(g.m>=a)&(g.m<b)]; h=q.groupby('day').agg(h=('high','max'),l=('low','min'),c=('close','last'),tl=('time','last'),n=('time','size')).reset_index(); h=h[h.n>=0.75*(b-a)/15].reset_index(drop=True)
        ix=np.searchsorted(T,h.tl.values)+1; h['ix']=np.minimum(ix,len(T)-1); h['ok']=~((T[h.ix]-h.tl.values)>3600*18); pc=h.c.shift(1).fillna(h.c); h['atr']=(np.maximum(h.h,pc)-np.minimum(h.l,pc)).ewm(alpha=1/14,adjust=False).mean(); h['ibs']=(h.c-h.l)/(h.h-h.l).clip(lower=1e-9); h['sma']=h.c.rolling(200).mean(); D[key]=(g,h)
    return dip.bt(s,D=b,cash=1,lo=.2,hi=.6,maxd=10,k=2.0,sp=c)
def cell(t): return ' | '.join((lambda q:f"{q['avg']:+.3f} x{q['n']:4} t{q['t']:+.1f}" if q['n']>5 else '-'.center(20))(stats(t.r[m])) for m in (t.y<=2014,(t.y>2014)&(t.y<=2020),t.y>2020,t.y>0))
if __name__=='__main__':
    for s in sys.argv[1:]:
        t=mo(s); z=mo(s,0); print(f"MOM {s:9} cost {S[s][3]:3} | {cell(t)} || before costs dev {z.r[z.y<=2014].mean():+.3f} later {z.r[z.y>2014].mean():+.3f} | from {t.y.min()}")
        t=di(s); print(f"DIP {s:9} cost {S[s][3]:3} | {cell(t)}",flush=True)
