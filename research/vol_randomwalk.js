// Random-walk check for research/vol_indices.js: the same rules on simulated random walks with each index's own volatility.
// Deriv says these indices come from a random number generator, so this is what 'no edge' looks like. node research/vol_randomwalk.js
const T=require('../tgk'),fs=require('fs');
const D=__dirname+'/data/vol/';
const load=(s,g)=>JSON.parse(fs.readFileSync(D+`${s}_${g}.json`)).map(([e,o,h,l,c])=>({t:e*1000,o,h,l,c}));
const IDX=[['R_10',0.188],['1HZ10V',0.38],['1HZ15V',0.919]];
const ST={swing:{bar:36e5,mid:4*36e5,top:864e5,g:3600},intraday:{bar:9e5,mid:36e5,top:4*36e5,g:900}};
let s0=12345;const U=()=>(s0=(s0*48271)%2147483647)/2147483647;const N=()=>Math.sqrt(-2*Math.log(U()))*Math.cos(2*Math.PI*U());
// random walk with the same per-minute volatility, minute steps aggregated into candles
function sim(h,g,sig1m){const out=[];let p=h[0].o,t=h[0].t;const m=g/60;for(let i=0;i<h.length;i++){const o=p;let hi=p,lo=p;for(let k=0;k<m;k++){p*=Math.exp(sig1m*N());hi=Math.max(hi,p);lo=Math.min(lo,p);}out.push({t:t+i*g*1000,o,h:hi,l:lo,c:p});}return out;}
const st=a=>{const m=a.reduce((x,y)=>x+y,0)/a.length,sd=Math.sqrt(a.reduce((x,y)=>x+(y-m)**2,0)/(a.length-1));return{m,sd,t:m/(sd/Math.sqrt(a.length))};};
for(const[s,sp]of IDX)for(const hz of['swing','intraday']){const S=ST[hz],h=load(s,S.g);
 const lr=h.slice(1).map((b,i)=>Math.log(b.c/h[i].c));const sig=Math.sqrt(lr.reduce((x,y)=>x+y*y,0)/lr.length);const sig1m=sig/Math.sqrt(S.g/60);
 const r=T.tgk(h,{bar:S.bar,mid:S.mid,top:S.top,spread:sp}).signals.filter(x=>x.status==='closed').map(x=>x.r);const a=st(r);
 const sims=[];for(let k=0;k<(hz==='swing'?12:4);k++){const sh=sim(h,S.g,sig1m);const rr=T.tgk(sh,{bar:S.bar,mid:S.mid,top:S.top,spread:sp}).signals.filter(x=>x.status==='closed').map(x=>x.r);sims.push(st(rr).m);}
 sims.sort((x,y)=>x-y);
 console.log(`${s} ${hz}: price ${h[0].c.toFixed(1)}->${h.at(-1).c.toFixed(1)} vol/yr ${(sig*Math.sqrt(365.25*864e2/S.g)*100).toFixed(1)}% | real avg ${a.m.toFixed(3)} sd ${a.sd.toFixed(2)} t=${a.t.toFixed(2)} | random-walk years avg ${(sims.reduce((x,y)=>x+y,0)/sims.length).toFixed(3)} range ${sims[0].toFixed(3)}..${sims.at(-1).toFixed(3)} (${sims.map(x=>x.toFixed(2)).join(' ')})`);}
