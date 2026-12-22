import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__))); from common import *; import glob,mom,dip,m15
from feed2src import SRC
for n,(r,k,ref) in SRC.items():
    t=pd.concat([pd.read_parquet(x) for x in glob.glob(f'data/mt5/{r}/{k}/*.parquet')]).drop_duplicates('time').sort_values('time'); t=t[(t.high-t.low)/t.close<0.03]
    nyo=pd.to_datetime(t.time,unit='s',utc=True).dt.tz_convert('America/New_York'); dst=(nyo.map(lambda x:x.dst().total_seconds())>0).values if len(t)<300000 else (pd.Series(nyo.values).dt.tz_localize('UTC').dt.tz_convert('America/New_York').dt.tz_localize(None)-pd.Series(nyo.values)).dt.total_seconds().values>-5*3600+1
    g=t.assign(time=t.time-np.where(dst,3600,0)); K=g.time//900*900; g=g.groupby(K).agg(open=('open','first'),high=('high','max'),low=('low','min'),close=('close','last')).reset_index()
    b=m15.m15(ref).set_index('time').close; a=g.set_index('time').close; j=a.index.intersection(b.index); la,lb=np.log(a[j]).diff().fillna(0),np.log(b[j]).diff().fillna(0); mth=pd.to_datetime(j,unit='s').month
    cs=np.corrcoef(la[(mth>=4)&(mth<=10)],lb[(mth>=4)&(mth<=10)])[0,1]; cw=np.corrcoef(la[(mth<=2)|(mth==12)],lb[(mth<=2)|(mth==12)])[0,1]
    ny=pd.to_datetime(g.time,unit='s',utc=True).dt.tz_convert('America/New_York'); g['m']=(ny.dt.hour*60+ny.dt.minute).values; g['wd']=ny.dt.dayofweek.values; g['day']=(ny.dt.normalize().dt.tz_localize(None)-pd.Timestamp('1970-01-01')).dt.days.values; g['y']=ny.dt.year.values
    g.to_parquet(P+f'data/pq/{n}_15.parquet'); print(n,f'15M return correlation with OANDA: summer {cs:.3f}, winter {cw:.3f}')
    A=dict(cash=1,lo=.2,hi=.6,maxd=10,k=2.0); d=dip.bt(n,**A); m=mom.bm(n,L=30,mult=1.5,step=2,k=.5); d0=dip.bt(ref,**A); m0=mom.bm(ref,L=30,mult=1.5,step=2,k=.5)
    d0=d0[(d0.t0>=d.t0.min())&(d0.t0<=d.t1.max())]; m0=m0[(m0.day>=m.day.min())&(m0.day<=m.day.max())]
    f=lambda t:'{avg:+.3f}R x{n} t{t:+.1f} pf{pf:.2f}'.format(**stats(t.r)); print('   DIP this feed',f(d),'| OANDA same dates',f(d0)); print('   MOM this feed',f(m),'| OANDA same dates',f(m0))
