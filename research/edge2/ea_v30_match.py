import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__))); from sweep import *
def ea(f): d=pd.read_csv(f); d['R']=(d.profit+d.swap)/d.risk; d['bp']=(d.profit+d.swap)/(d.risk/abs(d.entry-d.sl)*d.entry)*1e4; d['y']=pd.to_datetime(d.t0,unit='s').dt.year; return d
if __name__=='__main__':
    for m in ('US100','US500','US30'):
        a=ea(f'v30/{m}.csv'); e=a[a.rule=='L'].sort_values('t0'); p=bt(m).sort_values('t0'); j=pd.merge_asof(e[['t0','t1','R']],p[['t0','t1','R']].rename(columns={'t0':'tp','t1':'t1p','R':'Rp'}).assign(t0=p.t0),on='t0',direction='nearest',tolerance=1800).dropna()
        print(f'{m:6} EA     ',ln(e)); print(f'{m:6} research',ln(p)); print(f'       matched {len(j)} of {len(p)}, same exit time {((j.t1-j.t1p).abs()<1800).sum()}, corr {np.corrcoef(j.R,j.Rp)[0,1]:.4f}; stops {(e.why=="stop").mean():.0%}, win {(e.R>0).mean():.0%}, average hold {((e.t1-e.t0)/3600).mean():.0f}h')
        if m!='US30': x=a[a.rule=='M']; o=pd.read_csv(f'v21/{m}.csv'); o=o[o.rule=='M']; print('       momentum trades same as before:',len(x)==len(o) and (x.t0.values==o.t0.values).all() and (x.t1.values==o.t1.values).all())
    h=((pd.concat([ea(f'v30/{m}.csv').query("rule=='L'") for m in ('US100','US500','US30')]).query('y>=2021').t0+7200)%86400)//3600; print('sweep entries by South African hour since 2021',h.value_counts().sort_index().to_dict())
