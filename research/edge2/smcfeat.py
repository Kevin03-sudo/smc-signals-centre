import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__))); from common import *
BP={'XAUUSD':2.0,'US500':1.5,'US100':1.5}
def bars(m):
    f=P+f'smc/b_{m}.pkl'
    if os.path.exists(f): return pd.read_pickle(f)
    d=pd.read_csv(P+f'run/m15_{m}.txt',sep=' ',skiprows=1,names=['t','o','h','l','c']); ny=pd.to_datetime(d.t,unit='ms',utc=True).dt.tz_convert('America/New_York')
    d['nm']=(ny.dt.hour*60+ny.dt.minute).values; d['td']=((ny.dt.tz_localize(None)+pd.Timedelta(hours=7)).dt.normalize()).values  # trading day ends 17:00 New York
    d.to_pickle(f); return d
def daily(m):
    d=bars(m); g=d.groupby('td').agg(o=('o','first'),h=('h','max'),l=('l','min'),c=('c','last'),n=('c','size'),i1=('t','size')); g=g[g.n>20]; pc=g.c.shift(1)
    g['atr']=(np.maximum(g.h,pc)-np.minimum(g.l,pc)).ewm(alpha=1/14,adjust=False).mean(); g['ibs']=(g.c-g.l)/(g.h-g.l).clip(lower=1e-9)
    for k in (20,50,100,200): g[f'ma{k}']=g.c.rolling(k).mean()
    g['r20']=(g.c/g.c.shift(20)-1); g['r120']=(g.c/g.c.shift(120)-1); g['r250']=(g.c/g.c.shift(250)-1); g['hh20']=g.h.rolling(20).max(); g['ll20']=g.l.rolling(20).min(); return g
def feat(m,st=None):
    s=pd.read_pickle(P+'smc/sig0.pkl'); s=s[s.m==m]; s=s[s.st==st] if st else s; s=s.reset_index(drop=True); b=bars(m); g=daily(m); T=b.t.values
    # entry on the clock: a market entry at the candle's close = first 15M bar from then; a limit fills inside its candle
    dur=np.where(s.st=='swing',3600000,900000); s['i']=np.searchsorted(T,s.fillT.values); s['i']=s.i.clip(upper=len(T)-1); L=s.market.values==0; O,H,Lo,C=(b[x].values for x in 'ohlc')
    for k in np.flatnonzero(L): # the 15M candle that touches the limit
        i=s.i.iat[k]; e=s.entry.iat[k]; d=s.dir.iat[k]
        for j in range(i,min(i+5,len(T))):
            if (Lo[j]<=e) if d>0 else (H[j]>=e): s.iat[k,s.columns.get_loc('i')]=j; break
    s['px']=np.where(L,s.entry,O[s.i]); prev=g.shift(1); td=b.td.values[s.i]; q=prev.reindex(td).reset_index(drop=True)
    for c in ('c','atr','ibs','ma20','ma50','ma100','ma200','r20','r120','r250','hh20','ll20','h','l'): s['d_'+c]=q[c].values
    s['nm']=b.nm.values[s.i]; s['td']=td; do=b.groupby('td').o.first(); s['dopen']=do.reindex(td).values; s['bp']=abs(s.entry-s.sl)/s.entry*1e4; s['rk']=abs(s.entry-s.sl)/s.d_atr
    s['y']=pd.to_datetime(td).year; return s.dropna(subset=['d_ma200']).reset_index(drop=True),b,g
