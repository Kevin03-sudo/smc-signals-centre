import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__))); from mom import *; import itertools
tt=lambda x: x.mean()/x.std(ddof=1)*np.sqrt(len(x))
rows=[]
for L,mu,st,k,last in itertools.product([10,14,20,30],[.75,1,1.25,1.5,2],[2,4],[.5,1],[22,24]):
    t=pd.concat([bm(s,L=L,mult=mu,step=st,k=k,last=last) for s in ('SPX500USD','NAS100USD')]); d=t[t.y<=2014].r; v=t[t.y>2014].r
    rows.append((L,mu,st,k,last,len(d),d.mean(),tt(d),len(v),v.mean(),tt(v),v[v>0].sum()/-v[v<0].sum()))
g=pd.DataFrame(rows,columns='L mult step k last nd rd td nv rv tv pfv'.split())
print('MOM settings',len(g),'| dev>0',(g.rd>0).mean(),'| unseen>0',(g.rv>0).mean(),'| unseen median pf',round(g.pfv.median(),2))
for c in ['L','mult','step','k','last']: print('  ',c,g.groupby(c).td.mean().round(2).to_dict(),'(unseen',g.groupby(c).tv.mean().round(2).to_dict(),')')
print(g.sort_values('td',ascending=False).head(6).round(3).to_string()); print(g[(g.L==14)&(g.mult==1.5)&(g.step==2)].round(3).to_string())
