# what a late entry costs: MOM entered 15 minutes after the check, DIP 30 minutes after the close
import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__))); import mom,dip,inspect; from common import *; from numba import njit
src=inspect.getsource(mom.mom.py_func).replace("e=px; st=e-pos*k*a","e=c[d,b+1] if b+1<n else px; st=e-pos*k*a").replace('def mom(','def moml('); ns={'np':np,'njit':njit}; exec(src,ns); moml=ns['moml']
for s in ('SPX500USD','NAS100USD'):
    b=mom.bm(s,L=30,mult=1.5,step=2,k=.5,last=24); keep=mom.mom; mom.mom=moml; l=mom.bm(s,L=30,mult=1.5,step=2,k=.5,last=24); mom.mom=keep
    for nm,t in (('on time',b),('15 min late',l)): print('MOM',s,nm,' | '.join(f"{q['avg']:+.3f}R x{q['n']} pf{q['pf']:.2f}" for q in (stats(t.r[t.y<=2014]),stats(t.r[t.y>2014]))))
    g,a=dip.days(s,960,1); a2=a.copy(); a2['ix']=np.minimum(a.ix+2,len(g)-1)
    for nm,A in (('on time',a),('30 min late',a2)):
        dip.bt.__defaults__[-1][(s,960,1)]=(g,A); t=dip.bt(s,cash=1,lo=.2,hi=.6,maxd=10,k=2.0); print('DIP',s,nm,' | '.join(f"{q['avg']:+.3f}R x{q['n']} pf{q['pf']:.2f}" for q in (stats(t.r[t.y<=2014]),stats(t.r[t.y>2014]))))
