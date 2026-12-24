/* Sorties d'Apple Santé : même analyse que Strava, et « masquée aux amis » ne masque rien à soi-même. */
import fs from 'fs'; import vm from 'vm';
let bad=0; const ok=(n,c,x)=>{if(!c)bad++;console.log((c?'  ok  ':'  NON ')+n+(c?'':' → '+JSON.stringify(x)));};
const src=fs.readFileSync('native.js','utf8'), a=src.indexOf('let healthTurn='), b=src.indexOf('/* meilleure série de la dernière fois, rappelée',a);
const S={_owner:'lea',log:[],body:{weights:[],comp:[]}}, blobs=[], posts=[], w={document:{addEventListener(){}},Blob:class{constructor(p){this.t=p[0]} async text(){return this.t}},console,setTimeout};
w.window=w; w.C=()=>w.CARNET; w.post=(t,d)=>posts.push({t,...d}); w.CARNET={S:()=>S,save:()=>true,render(){},media:{ready:async()=>{},list:async k=>blobs.filter(b=>b.ex===k),tx:async f=>{f({add:o=>blobs.push(o)});return true}}};
vm.createContext(w); vm.runInContext(fs.readFileSync('fileimport.js','utf8'),w); vm.runInContext(src.slice(a,b)+'\nwindow.H=health;',w);
const t0=Date.now()-3*864e5, N=1800, ser=(f,e=1)=>Array.from({length:N/e},(_,i)=>[t0+(i+1)*1000*e,f(i)]);
const run=(id,o={})=>({id,kind:'run',start:t0,end:t0+N*1e3,sec:N,dist:6000,cal:400,elev:30,beats:ser(()=>150,5),cad:ser(()=>172,3),watts:ser(()=>250),steps:[],coords:Array.from({length:N},(_,i)=>[t0+i*1000,44.8+i*3.333/111195,-.57,20]),...o});
await w.H({owner:'lea',entries:[run('imp_hk_1')],share:false}); let e=S.log[0], d=JSON.parse(blobs[0].blob.t);
ok('sortie ajoutée, masquée aux amis par défaut',e.hide===true&&e.src==='file',e);
ok('carte, 6 temps au km, meilleurs efforts',d.s.ll.length>100&&d.splits.length>=5&&d.efforts.some(x=>x.name==='5K'),[d.s.ll.length,d.splits.length,d.efforts.length]);
ok('cardio, cadence et puissance',d.hrAvg===150&&d.cad===172&&d.watts===250&&d.s.w.length===d.s.t.length,[d.hrAvg,d.cad,d.watts]); ok('allure',Math.abs(e.pace-300)<2,e.pace); ok('app prévenue',posts.at(-1).done[0]==='imp_hk_1');
await w.H({owner:'lea',entries:[run('imp_hk_1')]}); ok('pas de doublon',S.log.length===1&&blobs.length===1);
S.log.length=0; await w.H({owner:'lea',share:true,entries:[run('imp_hk_2',{coords:[],cad:[],watts:[],steps:Array.from({length:30},(_,i)=>[t0+(i+1)*6e4,200])})]}); e=S.log[0]; d=JSON.parse(blobs.at(-1).blob.t);
ok('montrée aux amis si accepté',!e.hide); ok('tapis sans GPS : temps au km justes',d.splits.length===6&&d.splits.every(x=>Math.abs(x.sec-300)<8)&&!d.s.ll.length&&d.hrAvg===150,d.splits);
const now=Date.now(), late={start:now-36e5,end:now-18e5}; S.log.length=0; await w.H({owner:'lea',entries:[run('imp_hk_3',{coords:[],beats:[],cad:[],watts:[],...late})]}); ok('tracé pas encore arrivé : on repassera',S.log[0].src==='health'&&!posts.at(-1).done.length);
await w.H({owner:'lea',entries:[run('imp_hk_3')]}); ok('tracé arrivé après coup : complétée sans doublon',S.log.length===1&&S.log[0].src==='file'&&posts.at(-1).done.length===1);
S.log.length=0; S.log.push({id:'987654321',kind:'run',start:t0+30000,name:'Footing',sec:1790,km:6.02,src:'strava'}); const nb=blobs.length; await w.H({owner:'lea',entries:[run('imp_hk_9')]}); d=await w.FILEIMP.detailOf('987654321');
ok('sortie reprise du solo : carte et courbes ajoutées, résumé intact',S.log.length===1&&S.log[0].km===6.02&&S.log[0].src==='strava'&&d?.s.ll.length>100&&d.name==='Footing'&&posts.at(-1).done[0]==='imp_hk_9',d);
await w.H({owner:'lea',entries:[run('imp_hk_9')]}); ok('relue : pas de second détail',blobs.length===nb+1); 
S.log[0].id='strava_77'; w.command=m=>posts.push({t:'cmd',...m}); await w.H({owner:'lea',entries:[{...run('imp_hk_9',{start:t0-3e5}),target:'strava_77'}]}); ok('demandée pour une sortie : complétée malgré 5 min d\'écart, puis réaffichée',S.log.length===1&&blobs.at(-1).ex==='act:strava_77'&&posts.some(p=>p.t==='cmd'&&p.value==='strava_77'));
const nb2=blobs.length; await w.H({owner:'lea',entries:[{...run('imp_hk_8',{coords:[],steps:[],start:t0-3e5}),target:'strava_77'}]}); ok('demandée sans tracé : aucune sortie en plus',S.log.length===1&&blobs.length===nb2); S.log[0].id='imp_hk_3';
await w.H({owner:'tom',entries:[run('imp_hk_4')]}); ok('autre compte : rien',S.log.length===1);
/* La forme, avec uniquement des sorties d'Apple Santé : la vraie chaîne, de l'import aux prévisions. */
{ const DAY=864e5, S2={_owner:'lea',set:{goal:3},log:[],program:[],lib:[],plans:[],deload:{every:7,on:false,until:0},body:{weights:[],comp:[]}}, store=[], z={document:{addEventListener(){},getElementById:()=>null},addEventListener(){},navigator:{onLine:false},location:{origin:'x'},caches:{open:async()=>({match:async()=>null,put:async()=>{}})},Blob:w.Blob,console,setTimeout,VIEWS:{plannedToday:()=>[],plansAll:()=>[]},AFTER:{},PROFILE:{has:()=>true,goal:()=>0,goalTxt:()=>'',zones:()=>({hr:[125,156,172,187]})}};
  z.window=z; z.C=()=>z.CARNET; z.post=()=>{}; z.CARNET={S:()=>S2,save:()=>true,render(){},toast(){},metaOf:id=>z.LIBRARY.find(e=>e.id===id)||{},allEx:()=>new Map(),media:{ready:async()=>{},list:async k=>store.filter(x=>x.ex===k),tx:async f=>{f({add:o=>store.push(o)});return true}}}; vm.createContext(z);
  for(const f of ['library.js','salle.js','extras.js','coach.js','forme.js','fileimport.js','act.js']) vm.runInContext(fs.readFileSync(f,'utf8'),z); vm.runInContext(src.slice(a,b)+'\nwindow.H=health;',z);
  // une sortie par semaine : 6 km de course, puis 45 km de vélo, de plus en plus vite
  const out=(i,kind)=>{ const run=kind==='run', st=Date.now()-(25-i)*7*DAY-(run?2:3)*DAY, n=run?1900-i*8:6000-i*20, m=run?6000:45000; return {id:`imp_hk_${kind}${i}`,kind,start:st,end:st+n*1e3,sec:n,dist:m,cal:400,elev:30,beats:Array.from({length:n/5|0},(_,k)=>[st+k*5e3,run?160:145]),cad:[],watts:[],steps:[],coords:Array.from({length:(n/5|0)+1},(_,k)=>[st+k*5e3,44.8+k*5*m/n/111195,-.57,20])}; };
  const E=Array.from({length:26},(_,i)=>[out(i,'run'),out(i,'bike')]).flat(), tw=E.at(-2); S2.log.push({id:'strava_42',kind:'run',start:tw.start,end:tw.end,sec:tw.sec,km:6,hr:160,name:'Footing',src:'strava'});
  await z.H({owner:'lea',entries:E}); const D2=await z.ACT.detail(S2.log.find(l=>l.id==='strava_42')); ok('sortie reprise du solo : carte et courbes retrouvées à l\'écran',D2?.s.ll.length>100&&D2.efforts.some(x=>x.name==='5K'),D2);
  const F=z.FORME, r=await F.call('formepred',{k:'run',curve:true}), v=await F.call('formepred',{k:'bike',curve:true}), c=F.call('formecond'), h=F.call('formecharge'), q=F.call('formerec'); console.log('      ',r.rows.slice(0,2).map(x=>`${x.n} ${x.v} → ${x.pv}`).join(' | '),'|',v.rows.slice(0,2).map(x=>`${x.n} ${x.v} → ${x.pv}`).join(' | '),'| condition',c.v);
  ok('Santé seule : prévisions, courbe et projection en course',r.rows.length===4&&r.rows[0].curve.length>=25&&r.rows[0].proj&&Math.abs(r.rows[0].sec-1700*(5/6)**1.06)<5,r.rows[0]); ok('Santé seule : pareil à vélo',v.rows.length===3&&v.rows[0].curve.length>=25&&v.rows[0].proj&&Math.abs(v.rows[0].sec-5500*(20/45)**1.06)<5,v.rows[0]);
  ok('Santé seule : condition physique, effort et récupération',c.ok&&c.v>10&&h.weeks.every(x=>x.run>0||x.t>Date.now()-7*DAY)&&q.list.some(x=>x.m==='Quadriceps'),[c.v,h.weeks]); }
ok('« masquée aux amis » ne sert plus à filtrer ses propres chiffres',!['native.js','coach.js','nutri2.js'].some(f=>/!\s*l\.hide\s*(\|\||&&)/.test(fs.readFileSync(f,'utf8'))));
ok('plus de Strava dans les textes des proches',!/Strava/.test(['Connections','V3Progress','V3Legal'].map(f=>fs.readFileSync('ios/CarnetSport/'+f+'.swift','utf8')).join('')));
console.log(bad?bad+' échec(s)':'tout passe'); process.exit(bad?1:0);
