const W=(await import('../worker/index.js')).default; const store=new Map(); const meta=new Map();
const KV={async get(k,t){const v=store.get(k);if(v==null)return null;return t==='json'?JSON.parse(v):v;},async getWithMetadata(k){return{value:store.get(k)??null,metadata:meta.get(k)}},async put(k,v,o){store.set(k,typeof v==='string'?v:v);if(o?.metadata)meta.set(k,o.metadata)},async delete(k){store.delete(k);},async list({prefix,limit}){return{keys:[...store.keys()].filter(k=>k.startsWith(prefix)).sort().slice(0,limit||1000).map(name=>({name,metadata:meta.get(name)})),list_complete:true};}};
const env={KV,DEV:'1',SYNC_KEY:'k'.repeat(20),STRAVA_CLIENT_ID:'1',STRAVA_CLIENT_SECRET:'x'}; let fetchLog=[],stat=200; globalThis.fetch=async(u)=>{fetchLog.push(String(u));return new Response('{}',{status:stat})};
let ip='1.1.1.1',fails=0; const ok=(n,c)=>{if(!c)fails++;console.log(c?'  ok ':'ÉCHEC',n)};
const call=async(p,m='GET',b,t,h={})=>{const r=await W.fetch(new Request('https://x.dev'+p,{method:m,headers:{'Content-Type':'application/json','CF-Connecting-IP':ip,...(t?{Authorization:'Bearer '+t}:{}),...h},body:b===undefined||b===null?undefined:typeof b==='string'?b:JSON.stringify(b)}),env,{waitUntil(p){wu.push(p)}});let j=null;try{j=await r.clone().json()}catch{};return{s:r.status,j}}; const wu=[];
const A=(await call('/auth/claim','POST',{u:'nathan',name:'Nathan',pass:'secret12'})).j.token;
const T={};for(const u of ['lea','tom','max']) T[u]=(await call('/auth/register','POST',{u,name:u,pass:'secret12',email:u+'@ex.com'})).j.token;
ok('mdp court refusé',(await call('/auth/register','POST',{u:'zoe',name:'z',pass:'1234567',email:'z@ex.com'})).s===400);
ok('pseudo haineux refusé',(await call('/auth/register','POST',{u:'nazi',name:'z',pass:'12345678',email:'z@ex.com'})).s===400);
ok('« dispute » et « PDC » acceptés',(await call('/social/privacy','POST',{bio:'dispute PDC computer',vis:'public',gym:{chain:'On Air',club:'Bdx'}},T.lea)).s===200);
await call('/social/privacy','POST',{gym:{chain:'On Air',club:'Bdx'}},T.tom);
store.set('st:lea',JSON.stringify({rev:1,data:{log:[{id:'s1',kind:'gym',name:'Pecs',start:Date.now(),end:Date.now(),vol:10,ex:[]},{id:'strava_9',kind:'run',name:'r',start:1,end:2,km:3,sec:4,src:'strava'}]}}));
await call('/social/follow','POST',{u:'lea'},T.tom);
{ const pr=async t=>(await call('/social/profile/tom','GET',null,t)).j, gy=async t=>(await call('/social/gym','GET',null,t)).j.people.map(x=>x.u);
  const f0=store.get('f:lea'), f1=store.get('f:tom');
  ok('salle cachée aux non-amis',(await pr(T.lea)).gym===null&&!(await gy(T.lea)).includes('tom'));
  ok('salle visible si profil public',!!(await call('/social/profile/lea','GET',null,T.tom)).j.gym&&(await gy(T.tom)).includes('lea'));
  store.set('f:tom',JSON.stringify({friends:['lea']})); store.set('f:lea',JSON.stringify({friends:['tom']}));
  ok('salle visible entre amis',!!(await pr(T.lea)).gym&&(await gy(T.lea)).includes('tom'));
  for(const [k,v] of [['f:lea',f0],['f:tom',f1]]) v===undefined?store.delete(k):store.set(k,v); }
const com=await call('/social/comment','POST',{owner:'lea',id:'s1',txt:'Bravo'},T.tom); ok('commentaire',com.j.comments.length===1);
await call('/social/like','POST',{owner:'lea',id:'s1'},T.tom);
ok('commentaire haineux refusé',(await call('/social/comment','POST',{owner:'lea',id:'s1',txt:'sale Enculé !'},T.tom)).s===400);
const cid=com.j.comments[0].id;
// Strava / GPS
store.set('act2:lea:9',JSON.stringify({s:{ll:[[1,2]]}})); ok('GPS de Léa illisible par Tom',(await call('/strava/act/9','GET',null,T.tom)).s===404); ok('GPS lisible par Léa',(await call('/strava/act/9','GET',null,T.lea)).s===200);
store.set('sa:5','lea');store.set('strava:lea',JSON.stringify({access_token:'a',expires_at:9e12,athlete_id:5}));
const hook=async e=>{await call('/strava/webhook','POST',e);await Promise.all(wu.splice(0))};
await hook({owner_id:5,object_type:'activity',aspect_type:'delete',object_id:9}); ok('faux « supprimer » Strava ignoré',JSON.parse(store.get('st:lea')).data.log.length===2);
await hook({owner_id:5,object_type:'athlete',updates:{authorized:'false'}}); ok('fausse déconnexion Strava ignorée',store.has('strava:lea'));
stat=404; await hook({owner_id:5,object_type:'activity',aspect_type:'delete',object_id:9}); stat=200; ok('vraie suppression appliquée',JSON.parse(store.get('st:lea')).data.log.length===1);
ok('Strava réservé admin',(await call('/strava/link','POST',{},T.tom)).s===403);
// Serveur de test : l'admin lit ses sorties Strava à travers le serveur solo, personne d'autre
{ const seen=[]; env.SOLO={async fetch(u,o){const p=new URL(u).pathname; seen.push((o.method||'GET')+' '+p+' '+o.headers.Authorization); return Response.json(p==='/state'?{rev:3,data:{log:[{id:'strava_77',kind:'bike',name:'Vélo',start:5,end:9,km:40,sec:5000,src:'strava',pub:{txt:'privé'}},{id:'m1',kind:'gym',start:6}]}}:p==='/strava/status'?{configured:true,connected:true,name:'N'}:{s:{t:[0,1],ll:[[1,2],[1,3]]},splits:[]})}};
  ok('solo : statut relié pour l\'admin',(await call('/strava/status','GET',null,A)).j.solo===true); ok('solo : rien pour les autres',!(await call('/strava/status','GET',null,T.tom)).j.solo&&(await call('/strava/act/77','GET',null,T.tom)).s===404&&(await call('/strava/pull','POST',{},T.tom)).s===400);
  const q=await call('/strava/pull','POST',{},A), L=JSON.parse(store.get('st:nathan')).data.log; ok('solo : sorties Strava ajoutées, muscu laissée, champs privés retirés',q.j.added===1&&L.some(l=>l.id==='strava_77'&&!l.pub)&&!L.some(l=>l.id==='m1'));
  ok('solo : pas de second passage',(await call('/strava/pull','POST',{},A)).j.skipped===true&&(await call('/strava/pull?force=1','POST',{},A)).j.added===0);
  ok('solo : détail complet, gardé',(await call('/strava/act/77','GET',null,A)).j.s.ll.length===2&&store.has('act2:nathan:77')); ok('solo : lecture seule',seen.every(x=>x.startsWith('GET ')&&x.endsWith(env.SYNC_KEY))); 
  { const st=JSON.parse(store.get('st:nathan')); st.data.log=st.data.log.filter(l=>l.id!=='strava_77').concat([{id:'imp_hk_g',kind:'bike',name:'Garmin',start:30005,health:true,src:'health',hide:true,ex:[],vol:0}]); store.set('st:nathan',JSON.stringify(st)); await call('/strava/pull?force=1','POST',{},A); const D=JSON.parse(store.get('st:nathan')).data, b=D.log.filter(l=>l.kind==='bike');
    ok('solo : remplace la sortie Garmin sans carte, reste cachée, pas de doublon',b.length===1&&b[0].id==='strava_77'&&b[0].hide===true&&D._ldel.includes('imp_hk_g'),b); }
  { const st=JSON.parse(store.get('st:nathan')); st.data.log=st.data.log.filter(l=>l.kind!=='bike').concat([{id:'imp_hk_w',kind:'bike',name:'Montre',start:30005,health:true,src:'file',ex:[],vol:0}]); store.set('st:nathan',JSON.stringify(st)); await call('/strava/pull?force=1','POST',{},A); const b=JSON.parse(store.get('st:nathan')).data.log.filter(l=>l.kind==='bike');
    ok('solo : une sortie Santé avec carte reste',b.length===1&&b[0].id==='imp_hk_w',b); } delete env.SOLO; }
// signaler
ok('signaler commentaire',(await call('/social/report','POST',{u:'tom',type:'comment',owner:'lea',id:'s1',cid,reason:'Spam'},T.lea)).s===200);
ok('signalements interdits aux autres',(await call('/social/reports','GET',null,T.lea)).s===403&&(await call('/social/moderate','POST',{rid:'rep:1',act:'ban'},T.lea)).s===403);
let R=(await call('/social/reports','GET',null,A)).j; ok('admin voit le signalement',R.length===1&&R[0].txt==='Bravo');
ok('compteur admin seulement',(await call('/social/me','GET',null,A)).j.reports===1&&(await call('/social/me','GET',null,T.lea)).j.reports===0);
// bloquer
ok('bloquer',(await call('/social/block','POST',{u:'tom'},T.lea)).j.rel==='blocked');
ok('Tom ne voit plus Léa',(await call('/social/profile/lea','GET',null,T.tom)).s===404&&(await call('/social/act/lea/s1','GET',null,T.tom)).s===403&&!(await call('/social/feed','GET',null,T.tom)).j.some(a=>a.owner==='lea'));
ok('recherche, salle, demande coupées',(await call('/social/search?q=lea','GET',null,T.tom)).j.length===0&&(await call('/social/gym','GET',null,T.tom)).j.people.length===0&&(await call('/social/request','POST',{u:'lea'},T.tom)).s===404&&(await call('/social/follow','POST',{u:'lea'},T.tom)).s===404);
ok('commentaires de Tom cachés à Léa',(await call('/social/act/lea/s1','GET',null,T.lea)).j.comments.length===0);
ok('débloquer',(await call('/social/unblock','POST',{u:'tom'},T.lea)).j.rel==='none'&&(await call('/social/profile/lea','GET',null,T.tom)).s===200);
// suspendre
await call('/social/moderate','POST',{rid:R[0].rid,act:'ban'},A); ok('Tom suspendu du social',(await call('/social/me','GET',null,T.tom)).s===403&&(await call('/social/profile/tom','GET',null,T.lea)).s===404&&(await call('/state','GET',null,T.tom)).s===200);
// profil privé
await call('/social/privacy','POST',{vis:'private',bio:'secret',gym:{chain:'On Air',club:'Bdx'}},T.max); let q=(await call('/social/profile/max','GET',null,T.lea)).j; ok('profil privé : rien ne fuit',!q.bio&&!q.gym&&q.friends===undefined&&(await call('/social/search?q=max','GET',null,T.lea)).j.length===0);
// mots de passe / sessions
await new Promise(r=>setTimeout(r,5));const T2=(await call('/auth/login','POST',{u:'max',pass:'secret12'})).j.token; await new Promise(r=>setTimeout(r,5));
ok('changement mdp',(await call('/me','POST',{old:'secret12',pass:'nouveau12'},T2)).s===200); ok('autres appareils déconnectés, celui-ci gardé',(await call('/me','GET',null,T.max)).s===401&&(await call('/me','GET',null,T2)).s===200);
for(let i=0;i<9;i++) await call('/auth/login','POST',{u:'lea',pass:'x'}); ok('essais bloqués',(await call('/auth/login','POST',{u:'lea@ex.com',pass:'secret12'})).s===429); ip='2.2.2.2'; ok('mais Léa se connecte de chez elle',(await call('/auth/login','POST',{u:'lea',pass:'secret12'})).s===200);
// médias
ok('HTML refusé en photo',(await call('/media/abcdef1','PUT','<script>',T.lea,{'Content-Type':'text/html'})).s===415); ok('photo acceptée',(await call('/media/abcdef1','PUT','xx',T.lea,{'Content-Type':'image/jpeg','X-Ex':'body'})).s===200&&(await call('/media/abcdef1','GET',null,T.max)).s!==200);
ok('push SSRF refusé',(await call('/push/sub','POST',{sub:{endpoint:'https://evil.com/x'}},T.lea)).s===400&&(await call('/push/sub','POST',{sub:{endpoint:'https://web.push.apple.com/x'}},T.lea)).s===200);
// Premium
const jws=(o)=>'h.'+Buffer.from(JSON.stringify(o)).toString('base64url')+'.s', okp={environment:'Xcode',productId:'com.nathfun.premium.annuel',expiresDate:Date.now()+1e6};
ok('achat simulé accepté en test',(await call('/me/premium','POST',{jws:jws(okp)},T.lea)).j.pro===true&&(await call('/social/avatar/lea','GET',null,T2)).j.pro===true);
ok('achat périmé ou inconnu refusé',(await call('/me/premium','POST',{jws:jws({...okp,expiresDate:1})},T.lea)).s===400&&(await call('/me/premium','POST',{jws:jws({...okp,productId:'x'})},T.lea)).s===400&&(await call('/me/premium','POST',{jws:'zzz'},T.lea)).s===400);
env.DEV='0'; ok('faux achat refusé sur le vrai serveur',(await call('/me/premium','POST',{jws:jws(okp)},T2)).s===400&&(await call('/social/avatar/max','GET',null,T.lea)).j.pro!==true); env.DEV='1';
ok('fin d\'abonnement',(await call('/me/premium','POST',{jws:''},T.lea)).j.pro===false);
// photos du fil et plats partagés
const JP='/9j/'+'A'.repeat(200), D={n:'Bol de riz au saumon',items:[{n:'Riz',g:200},{n:'Saumon',g:120}],steps:['Cuire le riz.'],kcal:620,p:35,g:70,l:20,w:350,por:1,min:20,when:['midi'],vis:'public',rights:true};
for(const u of ['ana','bob','cyd','eve']){ip='9.9.9.'+u.length+u.charCodeAt(0);T[u]=(await call('/auth/register','POST',{u,name:u,pass:'secret12',email:u+'@ex.com'})).j.token;} ip='3.3.3.3';
ok('fausse photo refusée',(await call('/social/photo','POST',{img:'<svg>'},T.ana)).s===400&&(await call('/social/photo','POST',{img:btoa('<html>'.repeat(60))},T.ana)).s===400);
const pid=(await call('/social/photo','POST',{img:JP},T.ana)).j.id, pid2=(await call('/social/photo','POST',{img:JP},T.ana)).j.id;
ok('photo jamais publiée : invisible aux autres',(await call('/social/photo/ana/'+pid,'GET',null,T.bob)).j.img===null&&(await call('/social/photo/ana/'+pid,'GET',null,T.ana)).j.img===JP);
await call('/social/privacy','POST',{vis:'public'},T.ana); store.set('st:ana',JSON.stringify({rev:1,data:{log:[{id:'a1',kind:'gym',name:'Dos',start:Date.now(),end:Date.now(),ex:[],note:'NOTE PRIVEE',pub:{txt:'Super séance',ph:[pid,'../x']}},{id:'a2',kind:'gym',name:'Bras',start:1,end:2,ex:[],pub:{txt:'sale enculé'}}]}}));
let act=(await call('/social/act/ana/a1','GET',null,T.bob)).j.act; ok('texte et photo dans le fil, note privée absente',act.txt==='Super séance'&&act.ph.length===1&&!JSON.stringify(act).includes('PRIVEE')&&(await call('/social/photo/ana/'+pid,'GET',null,T.bob)).j.img===JP); ok('texte haineux retiré du fil',!(await call('/social/act/ana/a2','GET',null,T.bob)).j.act.txt);
await call('/social/privacy','POST',{vis:'private'},T.ana); ok('compte privé : photo de séance coupée',(await call('/social/photo/ana/'+pid,'GET',null,T.bob)).j.img===null); await call('/social/privacy','POST',{vis:'public'},T.ana);
ok('droits sur la photo exigés',(await call('/social/dish','POST',{...D,ph:pid2,rights:false},T.ana)).s===400); ok('photo d\'un autre refusée',(await call('/social/dish','POST',{...D,ph:pid2},T.bob)).s===400);
ok('plat vide, lien ou insulte refusés',(await call('/social/dish','POST',{...D,items:[]},T.ana)).s===400&&(await call('/social/dish','POST',{...D,steps:['va sur www.pub.com']},T.ana)).s===400&&(await call('/social/dish','POST',{...D,n:'plat de fdp'},T.ana)).s===400);
const d1=(await call('/social/dish','POST',{...D,ph:pid2,u:'bob',hidden:true,kcal:99999},T.ana)).j; ok('plat publié, valeurs bornées, auteur imposé',d1.u==='ana'&&!d1.hidden&&d1.kcal===4000);
await call('/social/dish','POST',{...D,id:d1.id,ph:pid2},T.ana); let LL=(await call('/social/dishes?q=SAUMON&when=midi','GET',null,T.bob)).j.list; ok('trouvé par la recherche',LL.length===1&&LL[0].by==='ana'&&LL[0].kcal===620&&(await call('/social/dishes?when=matin','GET',null,T.bob)).j.list.length===0);
ok('photo du plat visible',(await call('/social/photo/ana/'+pid2+'?d='+d1.id,'GET',null,T.bob)).j.img===JP&&(await call('/social/photo/ana/'+pid+'?d='+d1.id,'GET',null,T.bob)).j.img===null);
ok('modifier ou supprimer le plat d\'un autre : refusé',(await call('/social/dish','POST',{...D,id:d1.id},T.bob)).s===404&&(await call('/social/dishdel','POST',{id:d1.id},T.bob)).s===404);
ok('j\'aime',(await call('/social/dishlike','POST',{id:d1.id},T.bob)).j.likes===1&&(await call('/social/dish/'+d1.id,'GET',null,T.bob)).j.liked);
const d2=(await call('/social/dish','POST',{...D,vis:'friends'},T.ana)).j; ok('plat entre amis invisible aux autres',(await call('/social/dish/'+d2.id,'GET',null,T.bob)).s===404); await call('/social/request','POST',{u:'ana'},T.bob);await call('/social/accept','POST',{u:'bob'},T.ana); ok('visible par un ami',(await call('/social/dishes?scope=friends','GET',null,T.bob)).j.list.length===2);
const rep=(u,o={})=>call('/social/report','POST',{u:'ana',type:'dish',id:d1.id,reason:'Spam',...o},T[u]);
await rep('bob');await rep('bob');await rep('bob'); ok('un seul mécontent ne masque rien',(await call('/social/dish/'+d1.id,'GET',null,T.cyd)).s===200); await rep('cyd');await rep('eve');
ok('3 personnes : masqué tout seul',(await call('/social/dish/'+d1.id,'GET',null,T.cyd)).s===404&&(await call('/social/dishes','GET',null,T.cyd)).j.list.length===0&&(await call('/social/dish/'+d1.id,'GET',null,T.ana)).s===200);
await call('/social/dish','POST',{...D,id:d1.id,ph:pid2},T.ana); ok('modifier ne démasque pas',(await call('/social/dish/'+d1.id,'GET',null,T.cyd)).s===404);
R=(await call('/social/reports','GET',null,A)).j.filter(r=>r.type==='dish'); await call('/social/moderate','POST',{rid:R[0].rid,act:'dismiss'},A); ok('jugé correct : il revient, tous les signalements classés',(await call('/social/dish/'+d1.id,'GET',null,T.cyd)).s===200&&(await call('/social/reports','GET',null,A)).j.filter(r=>r.type==='dish').length===0);
for(const u of ['bob','cyd','eve']) await rep(u); ok('ne se remasque pas tout seul',(await call('/social/dish/'+d1.id,'GET',null,T.cyd)).s===200);
R=(await call('/social/reports','GET',null,A)).j.filter(r=>r.type==='dish'); await call('/social/moderate','POST',{rid:R[0].rid,act:'delete'},A); ok('retiré avec sa photo, auteur prévenu',(await call('/social/dish/'+d1.id,'GET',null,T.ana)).s===404&&!store.has('ph:ana:'+pid2)&&(await call('/notifs','GET',null,T.ana)).j.some(n=>n.type==='removed'));
for(const u of ['bob','cyd','eve']) await call('/social/report','POST',{u:'ana',type:'act',owner:'ana',id:'a1',reason:'Spam'},T[u]); act=(await call('/social/act/ana/a1','GET',null,T.bob)).j.act; ok('séance signalée 3 fois : texte et photos masqués, séance gardée',act.name==='Dos'&&!act.txt&&!act.ph&&(await call('/social/photo/ana/'+pid,'GET',null,T.bob)).j.img===null);
await call('/social/privacy','POST',{vis:'public',bio:'x'},T.ana); ok('changer ses réglages ne démasque pas',!(await call('/social/act/ana/a1','GET',null,T.bob)).j.act.txt);
{const x=JSON.parse(store.get('p:ana'));store.set('p:ana',JSON.stringify({...x,strikes:3}));} ok('3 retraits : publication coupée',(await call('/social/dish','POST',D,T.ana)).s===403);
ok('compte supprimé : plats, photos et j\'aime effacés',(await call('/me/delete','POST',{confirm:'SUPPRIMER'},T.ana)).s===200&&![...store.keys()].some(k=>/^(d|dp|du|ph|rc):/.test(k)&&!k.startsWith('rc:x')),[...store.keys()]);
// export et suppression
ok('export avec commentaires',(await call('/me/export','GET',null,T.tom)).j.comments.length===1);
ok('suppression',(await call('/me/delete','POST',{confirm:'SUPPRIMER'},T.tom)).s===200); const rr=JSON.parse(store.get('r:lea:s1')); ok('commentaires et réactions effacés chez les autres',rr.comments.length===0&&rr.likes.length===0&&![...store.entries()].some(([k,v])=>/tom/.test(k)&&!k.startsWith('lim:')&&!k.startsWith('s:')));
await new Promise(r=>setTimeout(r,5)); await call('/auth/register','POST',{u:'tom',name:'Autre',pass:'secret12',email:'t2@ex.com'}); ok('ancienne session refusée si pseudo repris',(await call('/me','GET',null,T.tom)).s===401);
{ const k='s:'+T.max, day=864e5, u=JSON.parse(store.get('u:max')); store.set('u:max',JSON.stringify({...u,created:Date.now()-200*day,pwAt:0})); const old={u:'max',t:Date.now()-40*day}; store.set(k,JSON.stringify(old));
ok('session prolongée quand on se sert de l\'app',(await call('/me','GET',null,T.max)).s===200&&JSON.parse(store.get(k)).r>Date.now()-5000&&JSON.parse(store.get(k)).t===old.t);
store.set('u:max',JSON.stringify({...u,created:Date.now()-200*day,pwAt:Date.now()-day})); ok('session prolongée refusée après un changement de mot de passe',(await call('/me','GET',null,T.max)).s===401); store.set('u:max',JSON.stringify(u)); }
ok('pages légales',(await call('/conditions')).s===200&&(await call('/confidentialite')).s===200);
console.log(fails?fails+' échec(s)':'tout passe');
