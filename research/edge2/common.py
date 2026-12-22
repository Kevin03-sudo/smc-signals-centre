import pandas as pd,numpy as np,os
P=os.environ.get('EDGE2','./').rstrip('/')+'/'   # working folder with data/ and run/
SP={'XAUUSD':0.30,'SPX500USD':0.5,'NAS100USD':1.5}
# average effective fed funds rate per year, % (2025-26 approximate)
FF={2002:1.67,2003:1.13,2004:1.35,2005:3.21,2006:4.96,2007:5.02,2008:1.93,2009:.16,2010:.18,2011:.10,2012:.14,2013:.11,2014:.09,2015:.13,2016:.40,2017:1.0,2018:1.83,2019:2.16,2020:.37,2021:.08,2022:1.68,2023:5.02,2024:5.14,2025:4.2,2026:3.6}
MARK=3.0 # broker financing markup, % a year
def fin_rate(t_sec,dir_):
    y=pd.Timestamp(int(t_sec),unit='s').year; r=FF[y]
    return (r+MARK)/100 if dir_>0 else max(0.0,MARK-r)/100   # shorts get no credit when rates are high (conservative)
def nights(t0,t1):
    """calendar nights charged between two UTC second stamps; rollover at 22:00 UTC (17:00 NY, winter)"""
    return max(0,int((t1-22*3600)//86400)-int((t0-22*3600)//86400))
def h1(sym,wk=True):
    d=pd.read_parquet(P+f'data/pq/{sym}_60.parquet')
    if wk:
        w=pd.to_datetime(d.time,unit='s').dt.dayofweek; d=d[w<5].reset_index(drop=True)
    return d
def stats(r,t0=None,t1=None):
    r=np.asarray(r,float); n=len(r)
    if n<2: return dict(n=n)
    eq=np.cumsum(r); dd=(np.maximum.accumulate(np.r_[0,eq])[1:]-eq).max()
    pf=r[r>0].sum()/max(1e-12,-r[r<0].sum())
    return dict(n=n,avg=r.mean(),win=(r>0).mean(),pf=pf,tot=eq[-1],dd=dd,t=r.mean()/r.std(ddof=1)*np.sqrt(n))
