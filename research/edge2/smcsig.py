import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__))); from common import *; import subprocess,concurrent.futures as cf
M={'XAUUSD':('XAUUSD',.30),'US500':('SPX500USD',.5),'US100':('NAS100USD',1.5)}
def one(a):
    m,st,y=a; q=lambda y:int(pd.Timestamp(f'{y}-01-01').timestamp()*1000)
    o=subprocess.run([P+'bin/smc_entries',P+f'run/m15_{m}.txt',st,'0',str(q(y)),str(q(y+1))],capture_output=True,text=True).stdout
    return [(m,st,*l.split()) for l in o.split('\n') if l]
if __name__=='__main__':
    J=[(m,st,y) for y in range(2003,2027) for m in M for st in ('swing','intraday')]
    with cf.ThreadPoolExecutor(4) as ex: L=[x for r in ex.map(one,J) for x in r]
    d=pd.DataFrame(L,columns='m st kind dir market bosT fillT entry sl tp exitT exitPx r res ptype ptf'.split())
    for c in d.columns[3:]: d[c]=pd.to_numeric(d[c])
    d.to_pickle(P+'smc/sig0.pkl'); d['y']=pd.to_datetime(d.fillT,unit='ms').dt.year
    print(d.groupby(['m','st']).apply(lambda g:pd.Series({'n':len(g),'R<=14':g.r[(g.y<=2014)&(g.exitT>0)].mean(),'R>14':g.r[(g.y>2014)&(g.exitT>0)].mean()})).round(3))
