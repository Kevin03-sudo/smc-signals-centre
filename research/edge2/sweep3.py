from sweep import *; import sweep as S
print('2003-14 | 2015-20 | 2021-26'); I=('US100','US500','US30')
for c in (1.5,3.,5.,8.): 
    for m in I: print(f'  cost {c} {m:6}',ln(bt(m,cost=c)))
for dl in (1,2,4):
    for m in I: ev=events(m); print(f'  entered {15*dl} min late {m:6}',ln(bt(m,ev=(ev[0]+dl,)+ev[1:])))
for m in I: r=bt(m); q=r[r.R<r.R.quantile(.99)]; print(f'  best 1% of trades removed {m:6}',ln(q)); print('     by year',{int(y):round(v,1) for y,v in r.groupby('y').R.sum().items()})
print('other brokers\' prices, same dates, R per trade')
for f,m in (('FNNDX','US100'),('FPNAS','US100'),('FNSPX','US500')):
    x=pd.read_parquet(P+f'data/pq/{f}_15.parquet'); x=x.rename(columns=dict(open='o',high='h',low='l',close='c')); x=x[['time','o','h','l','c']]; x.to_parquet(P+f'data/pq/{f}_loc15.parquet')
    S.MK[f]=('ny',570,960,1.5); a=bt(f); b=bt(m); lo,hi=a.t0.min(),a.t0.max(); b=b[(b.t0>=lo)&(b.t0<=hi)]
    for y0,y1 in ((2003,2020),(2021,2023),(2024,2026)):
        u=a[(a.y>=y0)&(a.y<=y1)]; v=b[(b.y>=y0)&(b.y<=y1)]
        if len(u)>9: print(f'  {f} {y0}-{y1}: {u.R.mean():+.3f}R x{len(u)} | OANDA {v.R.mean():+.3f}R x{len(v)}')
