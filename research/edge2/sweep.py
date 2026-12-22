import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__))); from common import *; from numba import njit
# buy when a candle trades below an earlier low and closes back above it; out at the first session close in the top 40% of its range, after maxd sessions, or at k daily ATR
MK={'US100':('ny',570,960,1.5),'US500':('ny',570,960,1.5),'US30':('ny',570,960,1.5),'GER40':('eu',540,1050,1.5),'US2000USD':('ny',570,960,3.),'FR40EUR':('eu',540,1050,2.5),'UK100GBP':('uk',480,990,2.),'JP225USD':('jp',540,900,2.5),'AU200AUD':('au',600,960,2.5),'EU50EUR':('eu',540,1050,3.),'XAUUSD':('ny',570,960,2.)}
TZ=dict(ny='America/New_York',eu='Europe/Berlin',uk='Europe/London',jp='Asia/Tokyo',au='Australia/Sydney'); _B={}
def get(m):
    if m in _B: return _B[m]
    z,a,c,cost=MK[m]
    if os.path.exists(P+f'run/m15_{m}.txt'): d=pd.read_csv(P+f'run/m15_{m}.txt',sep=' ',skiprows=1,names=['t','o','h','l','c'])
    else: d=pd.read_parquet(P+f'data/pq/{m}_loc15.parquet').rename(columns=dict(open='o',high='h',low='l',close='c')); d['t']=d.time*1000
    l=pd.to_datetime(d.t,unit='ms',utc=True).dt.tz_convert(TZ[z]).dt.tz_localize(None); d['lm']=(l.dt.hour*60+l.dt.minute).values; d['td']=(l+pd.Timedelta(minutes=1440-c-60)).dt.normalize().values; w=pd.to_datetime(d.td).dt.dayofweek; d=d[w<5].reset_index(drop=True) # the trading day ends an hour after the close
    g=d.groupby('td').agg(h=('h','max'),l=('l','min'),c=('c','last'),n=('c','size')); g=g[g.n>=20]; pc=g.c.shift(1); g['atr']=(np.maximum(g.h,pc)-np.minimum(g.l,pc)).ewm(alpha=1/14,adjust=False).mean(); g['ma']=g.c.rolling(200).mean()
    q=d[(d.lm>=a)&(d.lm<c)]; s=q.reset_index().groupby('td').agg(h=('h','max'),l=('l','min'),c=('c','last'),i=('index','last'),n=('c','size')); s=s[s.n>=.75*(c-a)/15]; s['ibs']=(s.c-s.l)/(s.h-s.l).clip(lower=1e-9)
    _B[m]=(d,g,s); return _B[m]
@njit
def run(O,H,L,C,T,E,K,LV,A,si,ibs,k,hi,maxd,cost,fr,one):
    n=len(C); out=[]; last=-1; ld=-1
    for q in range(len(E)):
        i=E[q]
        if i<=last or i>=n-1 or not (A[q]>0): continue
        if one and K[q]==ld: continue
        e=O[i]; sl=e-k*A[q]; z=np.searchsorted(si,i)
        if z>=len(si): break
        xi=-1; px=0.; held=0; j=i
        while True:
            end=si[z]
            while j<=end:
                if L[j]<=sl: xi=j; px=min(sl,O[j]) if j>i else sl; break
                j+=1
            if xi>=0: break
            held+=1
            if ibs[z]>hi or held>=maxd or z>=len(si)-1: xi=end; px=C[end]; break
            z+=1
        nt=(T[xi]-T[i])/86400000.; r=px/e-1-cost/1e4-fr[q]*nt/365; out.append((q,i,xi,r*1e4,r*e/(e-sl))); last=xi; ld=K[q]
    return out
def events(m,tf=60,lev=1,ses=None):
    d,g,s=get(m); k=d.t//(tf*60000); h=d.assign(k=k,ix=np.arange(len(d))).groupby('k').agg(l=('l','min'),c=('c','last'),td=('td','last'),ie=('ix','last')); lo=g.l.rolling(lev).min().shift(1).reindex(h.td).values
    w=(h.l.values<lo)&(h.c.values>lo); h=h[w]; pv=g.shift(1).reindex(h.td); return h.ie.values+1,h.td.values.astype('datetime64[D]').astype(int),lo[w],pv.atr.values,pv.c.values,pv.ma.values
FIN={y:fin_rate(pd.Timestamp(f'{y}-06-01').timestamp(),1) for y in range(2003,2027)}
def bt(m,tf=60,lev=1,k=2.,hi=.6,maxd=10,cost=None,ses=None,one=False,ev=None,trend=False):
    d,g,s=get(m); e,kd,lv,a,pc,ma=ev or events(m,tf,lev); w=e<len(d); w&=~(np.isnan(a))
    if ses: lm=d.lm.values[np.minimum(e,len(d)-1)]; w&=(lm>=ses[0])&(lm<ses[1])
    if trend: w&=pc>ma
    e,kd,lv,a=e[w],kd[w],lv[w],a[w]; y=1970+(d.t.values[e]/86400000/365.2425).astype(int); fr=np.array([FIN[min(2026,max(2003,v))] for v in y])
    r=pd.DataFrame(run(*(d[x].values.astype(float) for x in 'ohlc'),d.t.values.astype(float),e,kd,lv,a,s.i.values,s.ibs.values,k,hi,maxd,MK[m][3] if cost is None else cost,fr,one),columns='q i0 i1 bp R'.split()); r['t0']=d.t.values[r.i0]//1000; r['t1']=d.t.values[r.i1]//1000+900; r['y']=pd.to_datetime(r.t0,unit='s').dt.year; return r
def ln(z): return ' | '.join((lambda q:f"{q.R.mean():+.3f}R {q.bp.mean():+5.1f}bp x{len(q):4} t{q.R.mean()/q.R.std()*len(q)**.5:+.1f}" if len(q)>9 else '      -      ')(z[(z.y>=a)&(z.y<=c)]) for a,c in ((2003,2014),(2015,2020),(2021,2026)))
if __name__=='__main__':
    print('2003-14 | 2015-20 | 2021-26, after costs and overnight interest'); I=('US100','US500')
    print('-- one change at a time')
    for nm,kw in [('base: 1H candle, previous day low',{}),('15M candle',dict(tf=15)),('4H candle',dict(tf=240)),('low of last 2 days',dict(lev=2)),('low of last 5 days',dict(lev=5)),('low of last 10 days',dict(lev=10)),('low of last 20 days',dict(lev=20)),('stop 1 ATR',dict(k=1.)),('stop 3 ATR',dict(k=3.)),('exit any close over 50%',dict(hi=.5)),('exit over 80%',dict(hi=.8)),('at most 5 sessions',dict(maxd=5)),('one a day',dict(one=True)),('entry 09:30-16:00 New York',dict(ses=(570,960))),('entry outside that',dict(ses=(0,570))),('last hour only',dict(ses=(900,975))),('above the 200-day average',dict(trend=True))]:
        for m in I: print(f'  {nm:36}{m:7}',ln(bt(m,**kw)))
    print('-- markets it was not found on')
    for m in MK:
        if m not in I: print(f'  {m:10}',ln(bt(m)))
    print('-- against random entry times (same number a day state-blind, same exits): share of 300 beaten, 2003-14 / 2015-26')
    rng=np.random.default_rng(5)
    for m in I+('US30',):
        d,g,s=get(m); ev=events(m); b=bt(m); D=[];V=[]; pv=g.shift(1).reindex(d.td); at=pv.atr.values; dy=d.td.values.astype('datetime64[D]').astype(int); lm=d.lm.values[np.minimum(ev[0],len(d)-1)]
        by={x:np.flatnonzero(d.lm.values==x) for x in np.unique(lm)}; cnt=pd.Series(lm).value_counts()
        for _ in range(300):
            e=np.sort(np.concatenate([rng.choice(by[x],min(c,len(by[x])),replace=False) for x,c in cnt.items()])); z=bt(m,ev=(e,dy[e],e*0.,at[e],e*0.,e*0.)); D.append(z.R[z.y<=2014].mean()); V.append(z.R[z.y>2014].mean())
        print(f'  {m}: random average {np.mean(D):+.3f} / {np.mean(V):+.3f}R; beaten {np.mean(np.array(D)<b.R[b.y<=2014].mean()):.0%} / {np.mean(np.array(V)<b.R[b.y>2014].mean()):.0%}')
