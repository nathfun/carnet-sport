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
// export et suppression
ok('export avec commentaires',(await call('/me/export','GET',null,T.tom)).j.comments.length===1);
ok('suppression',(await call('/me/delete','POST',{confirm:'SUPPRIMER'},T.tom)).s===200); const rr=JSON.parse(store.get('r:lea:s1')); ok('commentaires et réactions effacés chez les autres',rr.comments.length===0&&rr.likes.length===0&&![...store.entries()].some(([k,v])=>/tom/.test(k)&&!k.startsWith('lim:')&&!k.startsWith('s:')));
await new Promise(r=>setTimeout(r,5)); await call('/auth/register','POST',{u:'tom',name:'Autre',pass:'secret12',email:'t2@ex.com'}); ok('ancienne session refusée si pseudo repris',(await call('/me','GET',null,T.tom)).s===401);
ok('pages légales',(await call('/conditions')).s===200&&(await call('/confidentialite')).s===200);
console.log(fails?fails+' échec(s)':'tout passe');
