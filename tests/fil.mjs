/* Le fil d'actu : pages de 15, sans doublon ni oubli, avec une vraie fin. */
const W=(await import('../worker/index.js')).default, store=new Map(); let now=0,max=0;
const KV={async get(k,t){now++;max=Math.max(max,now);await new Promise(r=>setTimeout(r,0));now--;const v=store.get(k);return v==null?null:t==='json'?JSON.parse(v):v},async getWithMetadata(k){return{value:store.get(k)??null,metadata:null}},async put(k,v){store.set(k,v)},async delete(k){store.delete(k)},async list({prefix=''}={}){return{keys:[...store.keys()].filter(k=>k.startsWith(prefix)).map(name=>({name})),list_complete:true}}};
const env={KV,DEV:'1',SYNC_KEY:'k'.repeat(20)};let fails=0,ip=0;const ok=(n,c)=>{if(!c)fails++;console.log(c?'  ok ':'ÉCHEC',n)};
const call=async(p,m='GET',b,t)=>{const r=await W.fetch(new Request('https://x.dev'+p,{method:m,headers:{'Content-Type':'application/json','CF-Connecting-IP':'1.1.1.'+(ip++%250),...(t?{Authorization:'Bearer '+t}:{})},body:b?JSON.stringify(b):undefined}),env,{waitUntil(){}});return{s:r.status,j:await r.json().catch(()=>null)}};
await call('/auth/claim','POST',{u:'nathan',name:'Nathan',pass:'secret12'});
const T={},DAY=864e5,t0=Date.now();for(const u of ['lea','tom','max','ana'])T[u]=(await call('/auth/register','POST',{u,name:u,pass:'secret12',email:u+'@ex.com'})).j.token;
const log=(u,n,step,first=0)=>store.set('st:'+u,JSON.stringify({rev:1,data:{log:Array.from({length:n},(_,i)=>({id:u[0]+i,kind:'gym',name:'S',start:t0-first-i*step,end:t0,ex:[]}))}}));
log('lea',50,DAY/2);log('tom',40,DAY/2);log('max',5,DAY);
for(const u of ['tom','max'])await call('/social/privacy','POST',{vis:'public'},T[u]);
for(const u of ['tom','max'])await call('/social/follow','POST',{u},T.lea);
const seen=[];let last=null,pages=0;for(;;){const r=(await call('/social/feed?n=15'+(last?`&at=${last.start}&k=${encodeURIComponent(last.owner+'/'+last.id)}`:''),'GET',null,T.lea)).j;pages++;seen.push(...r);if(r.length<15||pages>20)break;last=r.at(-1)}
const keys=seen.map(a=>a.owner+'/'+a.id);
ok('aucun doublon',new Set(keys).size===keys.length);ok('aucun oubli, même à la même minute ('+keys.length+')',keys.length===95);ok('du plus récent au plus ancien',seen.every((a,i)=>!i||seen[i-1].start>=a.start));ok('la fin arrive ('+pages+' pages)',pages===7);
ok('ancienne app : 40 séances, 15 par personne',(r=>r.length<=40&&r.filter(a=>a.owner==='lea').length<=15)((await call('/social/feed','GET',null,T.lea)).j));
log('ana',60,DAY,40*DAY);const p1=(await call('/social/feed?n=15','GET',null,T.ana)).j,l=p1.at(-1);ok('première page même si tout est ancien',p1.length===15);ok('puis arrêt à 30 jours',(await call(`/social/feed?n=15&at=${l.start}&k=ana/${l.id}`,'GET',null,T.ana)).j.length===0);
await call('/social/privacy','POST',{vis:'private'},T.tom);ok('un profil devenu privé disparaît aussi des pages suivantes',!(await call(`/social/feed?n=15&at=${t0}&k=z`,'GET',null,T.lea)).j.some(a=>a.owner==='tom'));
ok('valeurs bizarres sans erreur',(await call('/social/feed?n=-5&at=abc','GET',null,T.lea)).s===200&&(await call('/social/feed?n=99999','GET',null,T.lea)).j.length<=60);
console.log(fails?fails+' échec(s)':'tout passe');process.exit(fails?1:0);
