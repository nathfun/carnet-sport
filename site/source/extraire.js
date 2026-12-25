const fs=require('fs'),vm=require('vm');const T=__dirname+'/../../';
const st={foods:[],eat:{},log:[],program:[],set:{},tools:{},plans:[]};
const w={addEventListener(){},CARNET:{S:()=>st,save(){},body:()=>({w:75,h:178,age:25}),metaOf:()=>({})},document:{addEventListener(){},querySelector(){return null}},console,Intl,setTimeout,setInterval(){},localStorage:{getItem(){},setItem(){}}};w.window=w;vm.createContext(w);
for(const f of['library','ciqual','nutri','nutri2'])try{vm.runInContext(fs.readFileSync(T+f+'.js','utf8'),w)}catch(e){console.log(f,e.message)}
console.log(Object.keys(w).filter(k=>/nut/i.test(k)),w.NUTRI&&Object.keys(w.NUTRI),w.NUT2&&Object.keys(w.NUT2));
const N=w.NUTRI,cat=Object.fromEntries(N.base().map(f=>[f.n,f]));
const src=fs.readFileSync(T+'nutri2.js','utf8');
vm.runInContext(src.replace(/window\.calSummary = /,'window.__x={REC,HAS,AVOID};window.calSummary = '),w);
const {REC,HAS,AVOID}=w.__x,FD={},r1=x=>Math.round((x||0)*10)/10;
const out=REC.map(r=>{r.it.forEach(x=>{if(!x.f)throw r.n;FD[x.n]=[x.f.e||cat[x.n]?.e||'',r1(x.f.kcal),r1(x.f.p),r1(x.f.g),r1(x.f.l),Object.keys(HAS).filter(h=>HAS[h].has(x.n)).join(' ')]});return[r.n,r.e,r.when.join(' '),r.min,r.tags,r.it.map(x=>[x.n,x.g]),r.steps]});
const K=['kcal','p','g','su','l','ags','fi','sel'];
const base=N.base().map(f=>[f.n,f.e||'',f.cat,f.pg,f.pl,...K.map(k=>f[k]||0),...['ca','fe','mg','k','vc','vd','b12'].map(k=>f[k]||0)]);
fs.writeFileSync(__dirname+'/../public/js/recettes.js','// Créé par source/extraire.js depuis nutri.js et nutri2.js du dépôt.\nwindow.ING='+JSON.stringify(FD)+';\nwindow.RECETTES='+JSON.stringify(out)+';\nwindow.ALIMENTS='+JSON.stringify(base)+';\n');
console.log(out.length,Object.keys(FD).length,base.length,JSON.stringify(out[0]),JSON.stringify(base[0]),FD['Riz blanc cuit']);
const c={};out.forEach(r=>r[2].split(' ').forEach(m=>c[m]=(c[m]||0)+1));console.log(c,[...new Set(out.map(r=>r[1]))].join(''));
console.log(w.CIQUAL.raw.split('\n').length);
