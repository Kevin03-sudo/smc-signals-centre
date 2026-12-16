const fs=require('fs'),E=require('../engine');
const load=f=>JSON.parse(fs.readFileSync(f)).values.reverse().map(v=>({t:Date.parse(v.datetime.replace(' ','T')+'Z'),o:+v.open,h:+v.high,l:+v.low,c:+v.close}));
const m15=load(process.argv[2]),h1=load(process.argv[3]);
const opt=JSON.parse(process.argv[4]||'{}');
console.log(E.run(m15,opt,h1).funnel);
