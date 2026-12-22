from smcfeat import *; rng=np.random.default_rng(1)
H=[4,16,48,96,288,480,960]; print('mean move after entry in the trade direction, bp, before costs (minus the same from random entry times in the same direction and year) | horizons',['1h','4h','12h','1d','3d','5d','10d'])
for m in BP:
    for st in ('swing','intraday'):
        s,b,g=feat(m,st); C=b.c.values; n=len(C)
        for lab,q in (('<=14',s[s.y<=2014]),('>14',s[s.y>2014])):
            for nm,z in (('buy',q[q.dir>0]),('sell',q[q.dir<0])):
                yb=pd.to_datetime(b.td).dt.year.values; out=[]
                idx={y:np.flatnonzero(yb==y) for y in z.y.unique()}
                for h in H:
                    e=z.i.values; ok=e+h<n; r=z.dir.values[ok]*(C[e[ok]+h-1]/z.px.values[ok]-1)*1e4
                    base=np.concatenate([(lambda I:(C[np.minimum(I+h,n-1)]/C[I]-1)*1e4)(rng.choice(idx[y],3000)).mean()*np.ones((z.y.values[ok]==y).sum()) for y in z.y.unique()]); base=z.dir.iloc[0]*base.mean()
                    ex=r.mean()-base; out.append(f"{r.mean():+6.1f}({ex:+5.1f} t{ex/(r.std()/len(r)**.5):+.1f})")
                print(f'{m:7}{st:9}{lab:5}{nm:5}{len(z):5}',' '.join(out))
