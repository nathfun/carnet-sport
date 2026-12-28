// Le vrai compte, seulement sur le site en ligne (data-site="1"). Dans la maquette, ce fichier ne fait rien.
// Le serveur garde les données de l'app telles quelles. Ici on en montre une partie, et on ne renvoie que ce qui a changé :
// séances (program), semaine (plans) et réglages (set). Tout le reste repart sans être touché.
B.ligne=document.documentElement.dataset.site=='1';B.google=document.documentElement.dataset.google=='1';B.apple=document.documentElement.dataset.apple=='1';
if(B.ligne){
const {$,parId,LIB,S,dis}=B,exemple=B.garde,DRAP='braize-co',copie=x=>JSON.parse(JSON.stringify(x)),pareil=(a,b)=>JSON.stringify(a)==JSON.stringify(b),num=v=>parseFloat(String(v??'').replace(',','.'))||0;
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
 dep={seances:copie(S.seances),semaine:copie(S.semaine),regl:copie(S.regl)};prise()};
// Ce que Braizy (coach.js, coachia.js) a changé : on compare avec la dernière prise, puis on envoie seulement ces rubriques.
let avant={};const COACH_=['program','plans','set','coach','coachIA','deload'],prise=()=>{for(const k of COACH_)avant[k]=JSON.stringify(R[k])};
const sauve=()=>{const L=COACH_.filter(k=>JSON.stringify(R[k])!=avant[k]);if(!L.length)return;L.forEach(marque);lire();etat('Enregistrement…');clearTimeout(t);t=setTimeout(envoyer,300);if(L.some(k=>k!='coachIA'))B.encore?.()};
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
 reglages();dep={seances:copie(S.seances),semaine:copie(S.semaine),regl:copie(S.regl)};prise();
 if(sale.size){etat('Enregistrement…');clearTimeout(t);t=setTimeout(envoyer,1200)}};
const etat=x=>{B.etat=x;const e=$('#esy');if(e)e.textContent=x};
// Une rubrique vide ajoutée ici pour les calculs ne part pas : elle pourrait remplacer celle de l'app.
const vides=new Set,propre=()=>{const d={...R};for(const k of vides)if(!R._mt[k]&&!Object.keys(R[k]||{}).length)delete d[k];return d};
const envoyer=()=>!sale.size?Promise.resolve(envoi):envoi??=(async()=>{clearTimeout(t);try{for(let i=0;i<4&&sale.size;i++){const k=[...sale];sale.clear();const r=await api('/state',{method:'PUT',body:JSON.stringify({base:rev,data:propre()})});
   if(r.ok){rev=r.j.rev;continue}k.forEach(x=>sale.add(x));if(r.s==401)return;if(r.s!=409)throw 0;
   // L'iPhone a écrit entre-temps : on repart de sa version, et on y remet seulement ce qui a changé ici.
   const n=await api('/state');if(!n.ok)throw 0;const N=n.j.data||{};N._mt={...N._mt};for(const x of sale){N[x]=R[x];N._mt[x]=R._mt[x]}R=N;rev=n.j.rev;prise();B.relire=1}
  if(sale.size)throw 0;etat('Enregistré')}catch(e){etat('Pas encore enregistré, nouvel essai dans un instant');t=setTimeout(envoyer,8000)}finally{envoi=null}})();
// ---- entrer, sortir ----
const ouvre=async()=>{const[m,s,o]=await Promise.all([api('/me'),api('/state'),api('/social/me')]);if(!m.ok||!s.ok)return m.s==401||s.s==401?'non':'panne';
 R=s.j.data||{log:[]};R._mt??={};rev=s.j.rev||0;priv=o.ok?o.j.privacy:null;B.vrai=B.moi=m.j;S.co=2;let r={};try{r=JSON.parse(localStorage.getItem('braize-repas'))||{}}catch(e){}S.menu=r.menu||{};S.ok=r.ok||{};lire();
 window.CARNET={S:()=>{for(const[k,v]of[['log',[]],['program',[]],['plans',[]],['lib',[]],['set',{}]])if(R[k]==null){R[k]=v;vides.add(k)}return R},metaOf:id=>parId[id]||liste(R.lib).find(x=>x.id==id)||{},save:sauve,render(){},toast(){},allEx:()=>new Map([...LIB,...liste(R.lib),...liste(R.program).flatMap(p=>liste(p.ex))].map(e=>[e.id,e])),lastSets:id=>{for(const l of [...liste(R.log)].reverse()){const e=liste(l.ex).find(x=>x.id==id&&x.sets?.length);if(e)return e.sets}return null},body:()=>({h:R.body?.h,age:age(),w:S.profil.w})};window.PROFILE={sports:()=>R.set?.sports||Object.keys(SP),has:k=>(R.set?.sports||Object.keys(SP)).includes(k),fcmax,goal:()=>+R.set?.goalPace||0,ftp:()=>+R.set?.ftp||0,zones:()=>{const z=R.set?.zones||{},T=z.pace?0:B.seuil(liste(R.log));return{hr:z.hr||[.65,.81,.89,.97].map(f=>Math.round(f*fcmax())),pace:z.pace||(T?[1.29,1.14,1.06,.99,.9].map(f=>Math.round(f*T)):null),paceT:T,src:z.hr?'compte':'fcmax'}}};
 if(!window.FORME)await new Promise(f=>{const e=document.createElement('script');e.src='js/forme.js';e.onload=e.onerror=f;document.head.append(e)});
 try{localStorage.setItem(DRAP,1)}catch(e){}etat('À jour');
 api('/social/avatar/'+B.moi.u).then(r=>{if(!B.vrai||!/^[A-Za-z0-9+/=]{100,}$/.test(r.j.img||''))return;B.moi.photo='data:image/jpeg;base64,'+r.j.img;B.quiest?.();if(location.hash=='#espace/compte')B.encore?.()}).catch(()=>{});return'ok'};
const sortir=()=>{try{localStorage.removeItem(DRAP);localStorage.removeItem('braize-repas')}catch(e){}B.vrai=null;S.co=0;R=null;B.braizy?.oublie();B.oublie_?.();sale.clear();vides.clear();clearTimeout(t);const n=B.neuf();for(const k in n)if(k!='co')S[k]=n[k];B.nav?.()};
B.garde=()=>B.vrai?garde():exemple();
B.compte={api,post,ouvre,envoyer,
 entre:async(u,pass)=>{const r=await post('/auth/login',{u,pass});if(!r.ok)return r.j.error||'Serveur injoignable. Réessaie dans un instant.';return await ouvre()=='ok'?'':'Connecté, mais tes données ne répondent pas. Recharge la page.'},
 quitte:async()=>{await envoyer();if(sale.size&&!confirme())return;await post('/auth/logout');sortir();location.hash='#accueil'},
 // relit le compte quand on revient sur la page, sauf pendant qu'on modifie une séance
 frais:async force=>{if(!B.vrai||sale.size||envoi||!force&&location.hash.startsWith('#espace/seances/'))return;const r=await api('/state');if(r.ok&&!sale.size&&(r.j.rev!=rev||B.relire)){R=r.j.data||R;R._mt??={};rev=r.j.rev;B.relire=0;lire();B.encore?.()}},
 autres:j=>{const d=new Date(lundi(Date.now()));d.setDate(d.getDate()+j);const s=iso(d);return liste(R.plans).filter(p=>p.repeat=='week'?p.kind!='muscu'&&liste(p.days).includes(jour(j))&&!liste(p.skip).includes(s):p.date==s).map(p=>p.name||liste(R.program).find(x=>x.id==p.sid)?.name||{run:'Course',bike:'Vélo'}[p.kind]||'Séance')},
 brut:()=>R,
 log:()=>liste(R.log).filter(l=>l&&+l.start>0).sort((a,b)=>a.start-b.start),
 flamme:()=>{const m=new Map,g=(R.set?.sports||['gym']).includes('gym'),but=+R.set?.goal||1;for(const l of liste(R.log)){if(l.kind&&g)continue;const k=lundi(l.start);m.set(k,(m.get(k)||0)+1)}let w=lundi(Date.now()),n=0;const ici=m.get(w)||0,av=x=>lundi(x-864e5);if(ici<but)w=av(w);while((m.get(w)||0)>=but){n++;w=av(w)}return{n,ici,but}}};
const confirme=()=>{const a=confirme.vu;confirme.vu=1;if(!a)dis('Un changement n’est pas encore enregistré. Touche encore pour quitter quand même.');return a};
document.addEventListener('visibilitychange',()=>{if(document.hidden){if(sale.size)envoyer()}else B.compte.frais()});
setInterval(()=>{if(!document.hidden&&document.body.dataset.p=='espace')B.compte.frais()},60000);
addEventListener('beforeunload',e=>{if(sale.size||envoi)e.preventDefault()});
// ---- au chargement ----
const u=new URLSearchParams(location.search);B.souci={google:'Google n’a pas abouti. Réessaie.',apple:'Apple n’a pas abouti. Réessaie.',pass:'Cette adresse e-mail a déjà un compte Braize avec un mot de passe. Connecte-toi avec lui.',pseudo:'Aucun compte Braize n’est relié à cette connexion. Crée-le d’abord dans l’app.'}[u.get('e')]||'';
let drap=u.get('co');try{drap=drap||localStorage.getItem(DRAP)}catch(e){}if(location.search)history.replaceState(null,'','/'+location.hash);
if(S.co==2)S.co=0;
B.arrive=drap?ouvre().catch(()=>'panne').then(r=>{B.arrive=null;if(r=='non')sortir();else if(r=='panne')B.souci='Le serveur ne répond pas. Réessaie dans un instant.';B.nav?.();B.encore?.();return r}):null;
}
