from smcfeat import *
def close_marks(b): # last 15M bar of each New York session day (16:00) and the session's own high/low/close so far
    ses=b[(b.nm>=570)&(b.nm<960)].groupby('td').agg(h=('h','max'),l=('l','min'),c=('c','last'),n=('c','size')); ses=ses[ses.n>=24]
    last=b[(b.nm>=570)&(b.nm<960)].reset_index().groupby('td')['index'].last().reindex(ses.index); ses['i']=last.astype(int); ses['ibs']=(ses.c-ses.l)/(ses.h-ses.l).clip(lower=1e-9); return ses
def sim(m,s,b,g,ex,k=2.0,maxd=10,cost=None):
    """ex: orig (SMC stop+target) | dip (k daily ATR stop, out when a session closes above 60% of its range or after maxd) | day (k ATR stop, out at 16:00) | trail (k ATR trailing the daily close) | smctrail (SMC stop first, then k ATR trail)"""
    O,H,L,C,T=(b[x].values for x in 'ohlct'); ses=close_marks(b); si=ses.i.values; ibs=ses.ibs.values; cost=(BP[m] if cost is None else cost)/1e4; n=len(C); out=[]
    dd=g.reset_index(); de=np.searchsorted(b.td.values,dd.td.values,side='right')-1; dh=dd.c.values; da=dd.atr.values
    for x in s.itertuples():
        d=x.dir; e=x.px; i=x.i; A=x.d_atr
        if ex=='orig': sl=x.sl; tp=x.tp; end=min(i+(960 if x.st=='swing' else 240),n-1); 
        elif ex=='smctrail': sl=x.sl; tp=None; end=min(i+96*60,n-1)
        else: sl=e-d*k*A; tp=None; end=min(i+96*(maxd+20 if ex!='day' else 2),n-1)
        rk=abs(e-sl)
        if rk<=0 or d*(e-sl)<=0: continue
        marks=None
        if ex in('dip','day'):
            q=np.searchsorted(si,i); # a mark at or after the entry bar
            if q>=len(si): continue
            if ex=='day': end=si[q]; 
            else:
                z=q
                while z<len(si)-1 and z<q+maxd-1 and not (ibs[z]>.6 if d>0 else ibs[z]<.4): z+=1
                end=si[z]
        if ex in('trail','smctrail'):
            q=np.searchsorted(de,i); st=sl; j0=i; xi=None
            while True:
                if q>=len(de): break
                j1=de[q]; seg=(L[j0:j1+1]<=st) if d>0 else (H[j0:j1+1]>=st)
                if seg.any(): xi=j0+seg.argmax(); px=min(st,O[xi]) if d>0 else max(st,O[xi]); px=st if xi==i else px; break
                st=max(st,dh[q]-k*da[q]) if d>0 else min(st,dh[q]+k*da[q]); j0=j1+1; q+=1
                if j0>=n: break
            if xi is None: continue
        else:
            a=slice(i,end+1); hs=(L[a]<=sl) if d>0 else (H[a]>=sl); ks=hs.argmax() if hs.any() else 10**9
            kt=10**9
            if tp is not None: ht=(H[a]>=tp) if d>0 else (L[a]<=tp); ht[0]=False if x.market==0 else ht[0]; kt=ht.argmax() if ht.any() else 10**9
            if ks<=kt and ks<10**9: xi=i+ks; px=(min(sl,O[xi]) if d>0 else max(sl,O[xi])) if ks>0 else sl
            elif kt<10**9: xi=i+kt; px=tp
            else: xi=end; px=C[end]
        nt=max(0,(T[xi]-T[i])/86400000); fin=fin_rate(T[i]/1000,d)*(nt if ex!='day' else 0)/365 if True else 0
        ret=d*(px/e-1)-cost-fin; out.append((x.Index,i,xi,ret*1e4,ret*e/rk))
    r=pd.DataFrame(out,columns='k i0 i1 bpr R'.split()).set_index('k'); z=s.join(r.drop(columns='i0'),how='inner')
    z=z.sort_values(['i']).reset_index(drop=True); keep=[]; last=-1 # one trade at a time
    for a,c in zip(z.i.values,z.i1.values): ok=a>last; keep.append(ok); last=c if ok else last
    return z[keep]
def line(z): 
    o=[]
    for a,c in ((2003,2014),(2015,2020),(2021,2026)):
        q=z[(z.y>=a)&(z.y<=c)]; o.append(f"{q.R.mean():+.3f}R {q.bpr.mean():+6.1f}bp x{len(q):4} t{q.R.mean()/q.R.std()*len(q)**.5 if len(q)>5 else 0:+.1f}")
    return ' | '.join(o)
