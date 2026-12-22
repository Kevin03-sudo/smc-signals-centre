from smcsim import *; import subprocess; m=sys.argv[1]; print('==',m)
b=bars(m); g=daily(m); O,H_,L_,C=(b[x].values for x in 'ohlc')
# 1. weekly / daily / 4H stack
o=subprocess.run([P+'bin/smc_entries_wd4h',P+f'run/m15_{m}.txt','x','0','0','1900000000000'],capture_output=True,text=True).stdout
d=pd.DataFrame([(m,'swing',*l.split()) for l in o.split('\n') if l],columns='m st kind dir market bosT fillT entry sl tp exitT exitPx r res ptype ptf'.split())
for c in d.columns[3:]: d[c]=pd.to_numeric(d[c])
keep=pd.read_pickle(P+'smc/sig0.pkl')
import smcfeat; rp=pd.read_pickle
pd.read_pickle=lambda f:d if str(f).endswith('sig0.pkl') else rp(f)
s,_,_=feat(m); pd.read_pickle=rp
for nm,q in (('buys',s.dir>0),('sells',s.dir<0)):
    for ex,k in (('orig',0),('trail',3.),('smctrail',3.)): print(f' W/D/4H {nm:6}{ex:9}',line(sim(m,s[q].copy(),b,g,ex,k)))
# 2. intraday entries only in the direction of an intraday breakout (price beyond 1.5 x the normal move from the open; last half-hour check)
if m!='XAUUSD':
    s,b,g=feat(m); ses=b[(b.nm>=570)&(b.nm<960)]; piv=ses.assign(sl=(ses.nm-570)//15).pivot_table(index='td',columns='sl',values='c').ffill(axis=1); op=ses.groupby('td').o.first(); n=ses.groupby('td').size(); ok=n[n>=24].index; piv=piv.loc[ok]; op=op.loc[ok]
    mv=(piv.div(op,axis=0)-1).abs(); sg=mv.shift(1).rolling(30).mean(); pc=piv[25].shift(1)
    U=pd.concat([op,pc],axis=1).max(axis=1); D=pd.concat([op,pc],axis=1).min(axis=1); up=sg.mul(1.5).add(1).mul(U,axis=0); dn=(1-sg.mul(1.5)).mul(D,axis=0); st=(piv>up).astype(int)-(piv<dn).astype(int)
    q=s[(s.nm>=600)&(s.nm<945)&s.td.isin(ok)].copy(); q['slot']=((q.nm-570)//30)*2-1; q['brk']=[st.at[a,c] for a,c in zip(q.td,q.slot)]
    for sn in ('swing','intraday'):
        z=q[q.st==sn]
        for nm,w in (('with the breakout',z.brk==z.dir),('no breakout',z.brk==0),('against it',z.brk==-z.dir)):
            for ex,k in (('orig',0),('day',.5)): print(f' {sn:9}{nm:18}{ex:5}',line(sim(m,z[w].copy(),b,g,ex,k)))
# 3. the previous day's low (high) swept: a 1H candle goes below it and closes back above it
h=b.assign(k=b.t//3600000).groupby('k').agg(t=('t','first'),o=('o','first'),h=('h','max'),l=('l','min'),c=('c','last'),td=('td','last'),i=('t','size')); e=np.searchsorted(b.t.values,h.t.values+3600000)
pv=g.shift(1).reindex(h.td).reset_index(drop=True); pre=h.groupby('td').l.cummin().groupby(h.td).shift(1); prh=h.groupby('td').h.cummax().groupby(h.td).shift(1)
pl,ph=pv.l.values,pv.h.values; bu=(h.l.values<pl)&(h.c.values>pl)&~(pre.values<pl-1e9); se=(h.h.values>ph)&(h.c.values<ph)
R=[]
for w,dd in ((bu,1),(se,-1)):
    I=np.flatnonzero(w&(e<len(b))); R.append(pd.DataFrame(dict(m=m,st='swing',kind='pd',dir=dd,market=1,i=e[I],px=O[e[I]],sl=np.where(dd>0,h.l.values[I],h.h.values[I]),td=b.td.values[e[I]])))
r=pd.concat(R).sort_values('i'); q=g.shift(1).reindex(r.td).reset_index(drop=True); r=r.reset_index(drop=True)
for c in ('atr','c','ma200','ibs'): r['d_'+c]=q[c].values
r['sl']=r.sl-r.dir*.1*r.d_atr; r['tp']=r.px+r.dir*2*(r.px-r.sl)*r.dir; r['entry']=r.px; r['y']=pd.to_datetime(r.td).dt.year; r=r.dropna().query('dir*(px-sl)>0').reset_index(drop=True)
for nm,w in (('prev-day low swept: buy',r.dir>0),('  and above 200d avg',(r.dir>0)&(r.d_c>r.d_ma200)),('prev-day high swept: sell',r.dir<0),('  and below 200d avg',(r.dir<0)&(r.d_c<r.d_ma200))):
    for ex,k in (('orig',0),('day',.5),('dip',2.),('trail',3.)): print(f' {nm:27}{ex:6}',line(sim(m,r[w].copy(),b,g,ex,k)))
