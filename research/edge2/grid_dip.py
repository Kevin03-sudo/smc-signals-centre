import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__))); from dip import *; import itertools
def tt(x): return x.mean()/x.std(ddof=1)*np.sqrt(len(x)) if len(x)>5 else 0
rows=[]
for cash,lo,hi,mx,k in itertools.product([0,1],[.1,.15,.2,.25,.3],[.6,.7,.8,.9],[5,10],[2,3,4]):
    A=[bt(s,cash=cash,lo=lo,hi=hi,maxd=mx,k=k) for s in ('SPX500USD','NAS100USD')]; t=pd.concat(A)
    d=t[t.y<=2014]; v=t[t.y>2014]; rows.append((cash,lo,hi,mx,k,len(d),d.r.mean(),tt(d.r),len(v),v.r.mean(),tt(v.r),v.r[v.r>0].sum()/-v.r[v.r<0].sum()))
g=pd.DataFrame(rows,columns='cash lo hi maxd k nd rd td nv rv tv pfv'.split())
print('settings tried',len(g),'| dev>0:',(g.rd>0).mean(),'| unseen>0:',(g.rv>0).mean(),'| unseen median R',round(g.rv.median(),3),'median pf',round(g.pfv.median(),2),'worst',round(g.rv.min(),3))
print('dev choice by average over neighbours (marginals of dev t):'); 
for c in ['cash','lo','hi','maxd','k']: print('  ',c,g.groupby(c).td.mean().round(2).to_dict(),'  (unseen:',g.groupby(c).tv.mean().round(2).to_dict(),')')
print(g.sort_values('td',ascending=False).head(8).round(3).to_string())
