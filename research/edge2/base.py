import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__)))
from common import *; import subprocess,concurrent.futures as cf
def run(a):
    sym,mode=a; d=h1(sym); f=P+f'run/{sym}_{mode}.txt'
    with open(f,'w') as o:
        o.write(f'{len(d)}\n'); o.write('\n'.join(f'{t*1000} {a} {b} {c} {e}' for t,a,b,c,e in zip(d.time,d.open,d.high,d.low,d.close))+'\n')
        if mode=='ts':
            g=d.assign(k=d.time//86400).groupby('k').agg(o=('open','first'),h=('high','max'),l=('low','min'),c=('close','last'))
            o.write(f'{len(g)}\n'+'\n'.join(f'{k*86400000} {x.o} {x.h} {x.l} {x.c}' for k,x in g.iterrows())+'\n')
    args=[P+'bin/harness',f,'swing',str(SP[sym])]+(['ts'] if mode=='ts' else ['nas'] if mode=='nas' else [])
    out=subprocess.run(args,capture_output=True,text=True).stdout.split('\n'); T=[]
    for l in out:
        x=l.split()
        if mode=='ts':
            if len(x)<8 or x[0]=='open': continue
            dr,t0,e,sl,tp,t1,px,r=int(x[0]),int(x[1]),float(x[2]),float(x[3]),float(x[4]),int(x[5]),float(x[6]),float(x[7]); kind='ts'
        else:
            if len(x)<4 or 'closed' not in x: continue
            k=x.index('closed'); dr=int(x[1]); kind=x[0]; q=x[-9:]  # bosT ... from the end: entry sl tp fillT exitT exitPx r kill
            e,sl,tp,t0,t1,px,r=float(q[1]),float(q[2]),float(q[3]),int(q[4]),int(q[5]),float(q[6]),float(q[7])
        fin=fin_rate(t0/1000,dr)*nights(t0/1000,t1/1000)/365*e/abs(e-sl)
        T.append((sym,kind,dr,t0//1000,t1//1000,e,sl,r,fin))
    return (sym,mode),pd.DataFrame(T,columns='sym kind dir t0 t1 entry sl r fin'.split())
if __name__=='__main__':
    jobs=[(s,m) for s in SP for m in ('def','ts')]+[('NAS100USD','nas')]
    with cf.ThreadPoolExecutor(4) as ex: res=list(ex.map(run,jobs))
    print(f"{'market':10} {'part':5} {'period':10} {'trades':>6} {'avgR':>7} {'win':>5} {'PF':>5} {'t':>5} | after swap: {'avgR':>6} {'PF':>5} {'totR':>7} {'maxDD':>6}")
    for (s,m),t in res:
        t.to_pickle(P+f'run/base_{s}_{m}.pkl'); y=pd.to_datetime(t.t0,unit='s').dt.year
        for lab,mask in [('2003-14',y<=2014),('2015-20',(y>2014)&(y<=2020)),('2021-26',y>2020),('all',y>0)]:
            a=stats(t.r[mask]); b=stats((t.r-t.fin)[mask])
            print(f"{s:10} {m:5} {lab:10} {a['n']:6d} {a['avg']:+7.3f} {a['win']:5.0%} {a['pf']:5.2f} {a['t']:+5.1f} |             {b['avg']:+6.3f} {b['pf']:5.2f} {b['tot']:+7.1f} {b['dd']:6.1f}")
