from smcsim import *; m=sys.argv[1]; EX=[('orig',0),('dip',2.),('day',.5),('trail',3.),('smctrail',3.)]
for st in ('swing','intraday'):
    s,b,g=feat(m,st); ses=close_marks(b); s=s[s.bp>=6*BP[m]]
    up=(s.d_c>s.d_ma200); F={'all buys':s.dir>0,'all sells':s.dir<0,'buys, above 200d':(s.dir>0)&up,'sells, below 200d':(s.dir<0)&~up,'buys at discount (yesterday closed in lowest 25%)':(s.dir>0)&(s.d_ibs<.25),'sells at premium (highest 25%)':(s.dir<0)&(s.d_ibs>.75),'buys, above 200d + discount':(s.dir>0)&up&(s.d_ibs<.25)}
    for f,q in F.items():
        for ex,k in EX: print(f'{m:6} {st:8} {f:50} {ex:8}',line(sim(m,s[q].copy(),b,g,ex,k)))
