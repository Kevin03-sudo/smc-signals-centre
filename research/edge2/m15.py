import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__))); from common import *; from numba import njit
def m15(s):
    f=P+f'data/pq/{s}_15.parquet'
    if os.path.exists(f): return pd.read_parquet(f)
    d=pd.read_parquet(P+f'data/pq/{s}_5.parquet'); k=d.time//900*900
    g=d.groupby(k).agg(open=('open','first'),high=('high','max'),low=('low','min'),close=('close','last')).reset_index().rename(columns={'index':'time'})
    ny=pd.to_datetime(g.time,unit='s',utc=True).dt.tz_convert('America/New_York'); g['m']=(ny.dt.hour*60+ny.dt.minute).values; g['wd']=ny.dt.dayofweek.values; g['day']=(ny.dt.normalize().dt.tz_localize(None)-pd.Timestamp('1970-01-01')).dt.days.values; g['y']=ny.dt.year.values
    g.to_parquet(f); return g
