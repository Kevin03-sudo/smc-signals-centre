import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__))); from common import *
T=pd.read_pickle('run/port.pkl'); M={'P':'DIP','M':'MOM','G':'TREND'}
def load(tag=''):
    out=[]
    for o,s in [('US100','NAS100USD'),('US500','SPX500USD'),('XAUUSD','XAUUSD')]:
        d=pd.read_csv(f'run/ea{tag}_{o}.csv'); d['sym']=s; d['mod']=d.rule.map(M); d['r']=(d.profit+d.swap)/d.risk; out.append(d)
    return pd.concat(out)
if __name__=='__main__':
    E=load(sys.argv[1] if len(sys.argv)>1 else '')
    for (m,s),e in E.groupby(['mod','sym']):
        p=T[(T['mod']==m)&(T.sym==s)].sort_values('t0').reset_index(drop=True); e=e.sort_values('t0').reset_index(drop=True)
        tol=dict(MOM=20*60,DIP=70*60,TREND=14*3600)[m]
        j=pd.merge_asof(e.rename(columns={'r':'re'}),p[['t0','t1','r','dir']].rename(columns={'t0':'t0p','t1':'t1p','dir':'dp'}).assign(t0=p.t0),on='t0',direction='nearest',tolerance=tol); j=j.drop_duplicates('t0p') if j.t0p.notna().any() else j; k=j.dropna(subset=['r'])
        same=(k.dir==k.dp)&((k.t1-k.t1p).abs()<=tol); f=stats(e.r); q=stats(p.r)
        print(f"{m:5} {s:9} EA {f['n']:5} avg {f['avg']:+.4f}R | research {q['n']:5} avg {q['avg']:+.4f}R | matched {len(k)} same direction+exit time {same.sum()} mean |dR| {(k.re-k.r).abs().mean():.4f} corr {np.corrcoef(k.re,k.r)[0,1]:.4f}")
