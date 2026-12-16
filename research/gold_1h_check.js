const fs=require('fs'),E=require('../engine');
const nthSunday=(y,m,n)=>{const d=new Date(Date.UTC(y,m,1));return Date.UTC(y,m,1+(7-d.getUTCDay())%7+7*(n-1));};
const nyOff=ms=>{const y=new Date(ms).getUTCFullYear();return ms>=nthSunday(y,2,2)+72e5&&ms<nthSunday(y,10,1)+72e5?4:5;};
const load=f=>fs.readFileSync(f,'utf8').trim().split('\n').map(l=>JSON.parse(l)).map(d=>{const[a,b]=d.Date.split(' ');const[Y,M,D]=a.split('.').map(Number);const[h,m]=b.split(':').map(Number);const w=Date.UTC(Y,M-1,D,h,m)-7*36e5;return{t:w+nyOff(w)*36e5,o:d.Open,h:d.High,l:d.Low,c:d.Close};});
const h1all=load(process.argv[2]);
const fmt=s=>s.n?`${String(s.n).padStart(4)} tr | win ${(s.winRate*100).toFixed(0).padStart(3)}% | net ${s.netR.toFixed(1).padStart(6)}R | avg ${s.avgR.toFixed(2).padStart(5)}R | PF ${s.pf.toFixed(2).padStart(5)} | DD ${s.maxDDR.toFixed(1)}R`:'   0 tr';
for(const [from,label] of [[2012,'2012-2019 (out of sample, never looked at)'],[2020,'2020-2025']]){
  const data=h1all.filter(c=>c.t>=Date.UTC(from,0,1)&&c.t<Date.UTC(from===2012?2020:2026,0,1));
  console.log('\n== GOLD 1H',label);
  for(const [n,v] of Object.entries({'Plan default':{},'No session filter':{sessions:[[0,24]]},'Major liquidity only':{sweepInducement:false},'Major liquidity, no session filter':{sweepInducement:false,sessions:[[0,24]]}})){
    const {trades}=E.run(data,{spread:0.3,orderValidBars:8,sweepToBosBars:12,...v},h1all);
    console.log(n.padEnd(36),fmt(E.stats(trades)));
  }
}
