import json,os,sys,time,concurrent.futures as cf,requests
base='https://huggingface.co'; out=sys.argv[1]; mode=sys.argv[2]; repos=sys.argv[3:]
s=requests.Session(); s.mount('https://',requests.adapters.HTTPAdapter(pool_maxsize=16))
def get(u):
    for k in range(8):
        try:
            r=s.get(u,timeout=60)
            if r.status_code==200: return r
            if r.status_code==429: time.sleep(5*(k+1)); continue
            if r.status_code==404: return None
        except Exception as e: pass
        time.sleep(1.5*(k+1))
    return None
jobs=[]
for rp in repos:
    r=get(f'{base}/api/datasets/bunqi/{rp}/tree/main/{mode}?limit=1000')
    if r is None: print('no listing',rp); continue
    for x in r.json():
        if x['path'].endswith('.parquet'): jobs.append((rp,x['path'],x['size']))
print(len(jobs),'files',sum(j[2] for j in jobs)/1e6,'MB',flush=True)
def one(j):
    rp,p,sz=j; f=os.path.join(out,rp,p); 
    if os.path.exists(f) and os.path.getsize(f)==sz: return 1
    r=get(f'{base}/datasets/bunqi/{rp}/resolve/main/{p}')
    if r is None: print('FAIL',p,flush=True); return 0
    os.makedirs(os.path.dirname(f),exist_ok=True); open(f,'wb').write(r.content); return 1
with cf.ThreadPoolExecutor(8) as ex: print('ok',sum(ex.map(one,jobs)),'of',len(jobs))
