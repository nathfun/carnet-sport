// Le vrai compte, seulement sur le site en ligne (data-site="1"). Dans la maquette, ce fichier ne fait rien.
// Le serveur garde les données de l'app telles quelles. Ici on en montre une partie, et on ne renvoie que ce qui a changé :
// séances (program), semaine (plans) et réglages (set). Tout le reste repart sans être touché.
B.ligne=document.documentElement.dataset.site=='1';B.google=document.documentElement.dataset.google=='1';
if(B.ligne){
const {$,parId,S,dis}=B,exemple=B.garde,DRAP='braize-co',copie=x=>JSON.parse(JSON.stringify(x)),pareil=(a,b)=>JSON.stringify(a)==JSON.stringify(b),num=v=>parseFloat(String(v??'').replace(',','.'))||0;
let R=null,rev=0,dep={},sale=new Set,t=0,envoi=null,priv=null;
const api=async(p,o={})=>{const r=await fetch('/api'+p,{cache:'no-store',...o,headers:o.body?{'Content-Type':'application/json'}:{}});let j={};try{j=await r.json()}catch(e){}
 if(r.status==401&&B.vrai){sortir();location.hash='#connexion';dis('Ta session a expiré, reconnecte-toi')}return{ok:r.ok,s:r.status,j}},post=(p,b)=>api(p,{method:'POST',body:JSON.stringify(b||{})});
// ---- les données de l'app, vues par le site ----
const liste=x=>Array.isArray(x)?x:[],jour=j=>(j+1)%7,iso=d=>d.getFullYear()+'-'+String(d.getMonth()+1).padStart(2,'0')+'-'+String(d.getDate()).padStart(2,'0');
const lundi=t=>{const d=new Date(t);d.setHours(0,0,0,0);d.setDate(d.getDate()-(d.getDay()+6)%7);return +d};
const connu=e=>parId[e.id]??={id:e.id,n:e.n||'Exercice',m:liste(R.lib).find(x=>x.id==e.id)?.m||'Autre',eq:'M',k:'c',sets:3,reps:'10',rest:90,rech:'',perso:1};
const planDu=(P,j)=>P.find(p=>p.kind=='muscu'&&p.repeat=='week'&&liste(p.days).includes(jour(j))&&S.seances.some(s=>s.id==p.sid));
const age=()=>new Date().getFullYear()-(+R.body?.birth||2001),fcmax=()=>+R.set?.fcmax||Math.round(208-.7*age());
const VIS={public:'tous',friends:'amis',private:'moi'},SP={gym:'muscu',run:'course',bike:'velo'};
const lire=()=>{S.seances=liste(R.program).map(p=>({id:p.id,n:p.name||'Séance',ex:liste(p.ex).map(e=>{connu(e);return{id:e.id,sets:+e.sets||3,reps:String(e.reps??'10'),rest:+e.rest||60,_:e}}),_:p}));
 S.semaine={};for(let j=0;j<7;j++){const p=planDu(liste(R.plans),j);if(p)S.semaine[j]=p.sid}
 const s=R.set||{},m={before:true,eve:false,flame:true,idle:true,weigh:false,...s.rem};
 S.regl={perWeek:+s.goal||1,exRest:+s.exRest||180,fcmax:fcmax(),sports:(s.sports||Object.keys(SP)).map(k=>SP[k]),vis:VIS[priv?.vis]||'amis',sorties:priv?.share?.run||priv?.share?.bike?1:0};for(const k of['before','eve','flame','idle','weigh'])S.regl[k]=m[k]?1:0;
 const w=liste(R.body?.weights).at(-1)?.kg;S.profil={...B.neuf().profil,...(w?{w:+w}:{}),...(R.body?.h?{h:+R.body.h}:{}),...(R.body?.birth?{age:age()}:{})};
 dep={seances:copie(S.seances),semaine:copie(S.semaine),regl:copie(S.regl)}};
// On garde l'ancienne valeur quand elle dit la même chose, pour ne rien réécrire pour rien.
const gar=(a,b)=>a!=null&&String(a)==String(b)?a:b;
const programme=()=>S.seances.map(s=>{const o=s._||{sub:''};return{...o,id:s.id,name:s.n,ex:s.ex.map(e=>{const a=e._||{n:parId[e.id].n,q:parId[e.id].n+' technique'};return{...a,id:e.id,sets:gar(a.sets,e.sets),reps:gar(a.reps,e.reps),rest:gar(a.rest,e.rest)}})}});
const marque=k=>{(R._mt??={})[k]=Date.now();sale.add(k)};
const semaine=()=>{let P=liste(R.plans).map(copie);for(let j=0;j<7;j++){const av=dep.semaine[j]||'',ap=S.semaine[j]||'';if(av==ap)continue;let moment='apm';
  if(av){const p=P.find(p=>p.kind=='muscu'&&p.repeat=='week'&&p.sid==av&&liste(p.days).includes(jour(j)));if(p){moment=p.moment||moment;p.days=p.days.filter(d=>d!=jour(j))}}
  if(ap)P.push({id:'p_'+crypto.randomUUID().slice(0,12),kind:'muscu',sid:ap,name:'',days:[jour(j)],repeat:'week',moment,from:new Date().setHours(0,0,0,0)})}
 const ids=new Set(S.seances.map(s=>s.id)),vues=new Set(dep.seances.map(s=>s.id));R.plans=P.filter(p=>(p.repeat!='week'||liste(p.days).length)&&!(p.kind=='muscu'&&vues.has(p.sid)&&!ids.has(p.sid)))};
const reglages=()=>{const a=dep.regl,b=S.regl,s={spotify:'',goal:1,exRest:180,...R.set};let n=0;const met=(k,f)=>{if(!pareil(a[k],b[k])){f(b[k]);n=1}};met('perWeek',v=>s.goal=v);met('exRest',v=>s.exRest=v);met('fcmax',v=>{s.fcmax=v;if(s.zones){s.zones={...s.zones};delete s.zones.hr}});met('sports',v=>s.sports=Object.keys(SP).filter(k=>v.includes(SP[k])));
 for(const k of['before','eve','flame','idle','weigh'])met(k,v=>s.rem={...s.rem,[k]:!!v});if(n){R.set=s;marque('set')}
 if(a.vis!=b.vis||a.sorties!=b.sorties)post('/social/privacy',{vis:Object.keys(VIS).find(k=>VIS[k]==b.vis),...(a.sorties!=b.sorties?{share:{run:!!b.sorties,bike:!!b.sorties}}:{})}).then(r=>{if(r.ok)priv=r.j;else dis('Réglage non enregistré, réessaie')})};
const garde=()=>{try{localStorage.setItem('braize-repas',JSON.stringify({menu:S.menu,ok:S.ok}))}catch(e){}
 const chg=!pareil(S.seances,dep.seances),sem=!pareil(S.semaine,dep.semaine);
 if(chg){if(dep.seances.some(s=>s.id=='prday')&&!S.seances.some(s=>s.id=='prday')){R.set={...R.set,prSession:false};marque('set')}R.program=programme();marque('program')}
 if(sem||S.seances.length!=dep.seances.length){const av=JSON.stringify(liste(R.plans));semaine();if(JSON.stringify(R.plans)!=av)marque('plans')}
 reglages();dep={seances:copie(S.seances),semaine:copie(S.semaine),regl:copie(S.regl)};
 if(sale.size){etat('Enregistrement…');clearTimeout(t);t=setTimeout(envoyer,1200)}};
const etat=x=>{B.etat=x;const e=$('#esy');if(e)e.textContent=x};
const envoyer=()=>envoi??=(async()=>{clearTimeout(t);try{for(let i=0;i<4&&sale.size;i++){const k=[...sale];sale.clear();const r=await api('/state',{method:'PUT',body:JSON.stringify({base:rev,data:R})});
   if(r.ok){rev=r.j.rev;continue}k.forEach(x=>sale.add(x));if(r.s==401)return;if(r.s!=409)throw 0;
   // L'iPhone a écrit entre-temps : on repart de sa version, et on y remet seulement ce qui a changé ici.
   const n=await api('/state');if(!n.ok)throw 0;const N=n.j.data||{};N._mt={...N._mt};for(const x of sale){N[x]=R[x];N._mt[x]=R._mt[x]}R=N;rev=n.j.rev;B.relire=1}
  if(sale.size)throw 0;etat('Enregistré sur ton compte')}catch(e){etat('Pas encore enregistré, nouvel essai dans un instant');t=setTimeout(envoyer,8000)}finally{envoi=null}})();
// ---- entrer, sortir ----
const ouvre=async()=>{const[m,s,o]=await Promise.all([api('/me'),api('/state'),api('/social/me')]);if(!m.ok||!s.ok)return m.s==401||s.s==401?'non':'panne';
 R=s.j.data||{log:[]};R._mt??={};rev=s.j.rev||0;priv=o.ok?o.j.privacy:null;B.vrai=B.moi=m.j;S.co=2;let r={};try{r=JSON.parse(localStorage.getItem('braize-repas'))||{}}catch(e){}S.menu=r.menu||{};S.ok=r.ok||{};lire();
 window.CARNET={S:()=>({log:[],program:[],plans:[],set:{},...R}),metaOf:id=>parId[id]||{},save(){},body:()=>({h:R.body?.h,age:age(),w:S.profil.w})};window.PROFILE={sports:()=>R.set?.sports||Object.keys(SP),has:k=>(R.set?.sports||Object.keys(SP)).includes(k),fcmax,zones:()=>({hr:R.set?.zones?.hr||[.65,.81,.89,.97].map(f=>Math.round(f*fcmax()))})};
 if(!window.FORME)await new Promise(f=>{const e=document.createElement('script');e.src='js/forme.js';e.onload=e.onerror=f;document.head.append(e)});
 try{localStorage.setItem(DRAP,1)}catch(e){}etat('À jour');return'ok'};
const sortir=()=>{try{localStorage.removeItem(DRAP);localStorage.removeItem('braize-repas')}catch(e){}B.vrai=null;S.co=0;R=null;sale.clear();clearTimeout(t);const n=B.neuf();for(const k in n)if(k!='co')S[k]=n[k];B.nav?.()};
B.garde=()=>B.vrai?garde():exemple();
B.compte={api,post,ouvre,envoyer,
 entre:async(u,pass)=>{const r=await post('/auth/login',{u,pass});if(!r.ok)return r.j.error||'Serveur injoignable. Réessaie dans un instant.';return await ouvre()=='ok'?'':'Connecté, mais tes données ne répondent pas. Recharge la page.'},
 quitte:async()=>{await envoyer();if(sale.size&&!confirme())return;await post('/auth/logout');sortir();location.hash='#accueil'},
 // relit le compte quand on revient sur la page, sauf pendant qu'on modifie une séance
 frais:async()=>{if(!B.vrai||sale.size||envoi||location.hash.startsWith('#espace/seances/'))return;const r=await api('/state');if(r.ok&&!sale.size&&(r.j.rev!=rev||B.relire)){R=r.j.data||R;R._mt??={};rev=r.j.rev;B.relire=0;lire();B.encore?.()}},
 autres:j=>{const d=new Date(lundi(Date.now()));d.setDate(d.getDate()+j);const s=iso(d);return liste(R.plans).filter(p=>p.repeat=='week'?p.kind!='muscu'&&liste(p.days).includes(jour(j))&&!liste(p.skip).includes(s):p.date==s).map(p=>p.name||liste(R.program).find(x=>x.id==p.sid)?.name||{run:'Course',bike:'Vélo'}[p.kind]||'Séance')},
 log:()=>liste(R.log).filter(l=>l&&+l.start>0).sort((a,b)=>a.start-b.start),
 flamme:()=>{const m=new Map,g=(R.set?.sports||['gym']).includes('gym'),but=+R.set?.goal||1;for(const l of liste(R.log)){if(l.kind&&g)continue;const k=lundi(l.start);m.set(k,(m.get(k)||0)+1)}let w=lundi(Date.now()),n=0;const ici=m.get(w)||0,av=x=>lundi(x-864e5);if(ici<but)w=av(w);while((m.get(w)||0)>=but){n++;w=av(w)}return{n,ici,but}},
 records:()=>{const m=new Map;for(const l of B.compte.log())for(const e of liste(l.ex))for(const x of liste(e.sets)){const kg=num(x.kg),r=parseInt(x.r)||0;if(x.t=='e'||kg<=0)continue;let q=m.get(e.id);if(!q)m.set(e.id,q={id:e.id,n:e.n,kg:0,r:0,e1:0,t:0,sem:new Map});q.e1=Math.max(q.e1,r<=1?kg:kg*(1+Math.min(r,12)/30));if(kg>q.kg||kg==q.kg&&r>q.r){q.kg=kg;q.r=r;q.t=l.start}const w=lundi(l.start),p=q.sem.get(w);if(!p||kg>p[0]||kg==p[0]&&r>p[1])q.sem.set(w,[kg,r])}return[...m.values()]}};
const confirme=()=>{const a=confirme.vu;confirme.vu=1;if(!a)dis('Un changement n’est pas encore enregistré. Touche encore pour quitter quand même.');return a};
document.addEventListener('visibilitychange',()=>{if(document.hidden){if(sale.size)envoyer()}else B.compte.frais()});
setInterval(()=>{if(!document.hidden&&document.body.dataset.p=='espace')B.compte.frais()},60000);
addEventListener('beforeunload',e=>{if(sale.size||envoi)e.preventDefault()});
// ---- au chargement ----
const u=new URLSearchParams(location.search);B.souci={google:'Google n’a pas abouti. Réessaie.',pass:'Cette adresse Google a déjà un compte Braize avec un mot de passe. Connecte-toi avec lui.',pseudo:'Aucun compte Braize ne correspond à cette adresse Google. Crée-le d’abord dans l’app.'}[u.get('e')]||'';
let drap=u.get('co');try{drap=drap||localStorage.getItem(DRAP)}catch(e){}if(location.search)history.replaceState(null,'','/'+location.hash);
if(S.co==2)S.co=0;
B.arrive=drap?ouvre().catch(()=>'panne').then(r=>{B.arrive=null;if(r=='non')sortir();else if(r=='panne')B.souci='Le serveur ne répond pas. Réessaie dans un instant.';B.nav?.();B.encore?.();return r}):null;
}
