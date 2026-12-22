import pyarrow.parquet as pq,pandas as pd,glob,os,numpy as np
os.makedirs('data/pq',exist_ok=True)
rows=[]
for d in sorted(glob.glob('data/oanda/*')):
    n=os.path.basename(d).split('_')[1]
    for tf in ['60','D']:
        g=sorted(glob.glob(f'{d}/{tf}/*.parquet'))
        if not g: continue
        t=pd.concat([pq.read_table(x).to_pandas() for x in g]).drop_duplicates('time').sort_values('time').reset_index(drop=True)
        t.to_parquet(f'data/pq/{n}_{tf}.parquet')
        dt=pd.to_datetime(t.time,unit='s'); bad=((t.high<t[['open','close']].max(axis=1)-1e-9)|(t.low>t[['open','close']].min(axis=1)+1e-9)).sum()
        lr=np.log(t.close).diff().abs(); 
        rows.append((n,tf,len(t),dt.iloc[0].date(),dt.iloc[-1].date(),bad,round(lr.max(),3),dt[lr.idxmax()].date(),t.groupby(dt.dt.year).size().to_dict() if tf=='60' else round(len(t)/((t.time.iloc[-1]-t.time.iloc[0])/31557600))))
for r in rows: print(*r)
