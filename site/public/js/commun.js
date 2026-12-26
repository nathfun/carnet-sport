// Outils partagés par toutes les pages : mascotte, dessins animés, corps, calculs, données d'exemple.
{
const $=(q,e=document)=>e.querySelector(q),$$=(q,e=document)=>[...e.querySelectorAll(q)],still=matchMedia('(prefers-reduced-motion: reduce)');
const esc=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const fr=(v,d=0)=>Number(v).toLocaleString('fr-FR',{maximumFractionDigits:d}),borne=(x,a=0,b=1)=>Math.max(a,Math.min(b,x));
const norm=s=>String(s||'').toLowerCase().replace(/œ/g,'oe').normalize('NFD').replace(/[\u0300-\u036f]/g,'').replace(/[^a-z0-9%]+/g,' ').trim();
// ---- la mascotte (design/mascotte) ----
const{flame,tick}=(()=>{const D={lid:1,arc:0,px:1,py:1,by:0,ba:0,bw:0,mw:8.5,mc:3,mo:7,sq:1,gl:0,glx:-44,gly:34,gr:0,grx:44,gry:34,bar:0,bary:24,lean:0};
const S={
present:{n:'Présente',w:"Au repos : elle regarde autour d'elle et cligne des yeux.",v:{}},
salut:{n:'Salut',w:"Pour accueillir : ouverture de l'app, première discussion.",v:{gr:1,grx:52,gry:-4,by:-2,mw:9,mo:10},wave:1},
pense:{n:'Réfléchit',w:"Pendant que l'IA écrit. Elle remplace les trois points.",v:{px:4,py:-3.5,by:-1,bw:-5,mw:5,mc:0,mo:1,gr:1,grx:24,gry:46,lean:4}},
parle:{n:'Parle',w:"Quand la réponse s'affiche, puis elle redevient calme.",v:{by:-1},talk:1},
focus:{n:'Concentrée',w:"Avant une séance ou pour un objectif de charge.",v:{by:3,ba:14,mw:6,mc:0,mo:1,lid:.8,bar:1,gl:1,gr:1,glx:-47,grx:47,gly:24,gry:24}},
fier:{n:'Fière',w:"Réservée aux vrais moments : un record ou une semaine validée.",v:{lid:0,arc:-6,by:-4,mw:11,mc:3,mo:14,bar:1,bary:-26,gl:1,gr:1,glx:-47,gly:-26,grx:47,gry:-26}},
ecoute:{n:'Attentive',w:"Douleur, fatigue, coup de mou : pas de sourire, pas de geste.",v:{by:-1,ba:-14,mw:5,mc:1.5,mo:1,px:0,py:2}},
repos:{n:'Se repose',w:"Jour de repos ou semaine sans séance. Aucun reproche.",v:{lid:0,arc:4,by:3,mw:4,mc:3,mo:1,sq:.94},slow:1}};
const side=(x,h,w,c)=>`<rect x="${x-w/2}" y="${-h/2}" width="${w}" height="${h}" rx="${w*.36}" fill="${c}"/>`;
const all=[];let uid=0;
const PAL={feu:['#ffa53f','#f0501a','#c8201c','#ff9a3c'],bleu:['#8fe0ff','#2f8ff2','#1b46c4','#7fd0ff'],clair:['#ffe08a','#ffb03c','#f58a1f','#ffe0a8'],nuit:['#c79a86','#9a5a48','#6b332c','#c79a86']};
function flame(box,st='present',o={}){box=typeof box=='string'?$(box):box;const id='g'+uid++,c=PAL[o.pal||'feu'],v=o.view||'-112 -78 224 146';
 box.innerHTML=`<svg class="m" viewBox="${v}" role="img" aria-label="${o.label||'La flamme'}" ${o.w?`width="${o.w}"`:''}><defs><linearGradient id="${id}" x1=".2" y1="0" x2=".8" y2="1"><stop stop-color="${c[0]}"/><stop offset=".5" stop-color="${c[1]}"/><stop offset="1" stop-color="${c[2]}"/></linearGradient></defs>
 <g class="all"><g class="bar"><path d="M-104 0H104" stroke="${o.rod||'#f6e5da'}" stroke-width="7" stroke-linecap="round"/>${[-1,1].map(m=>side(m*66,78,16,'#e34a10')+side(m*83,56,13,'#ff9a3c')).join('')}</g>
 <g class="bd"><path class="fl" fill="url(#${id})"/><path d="M-25 26C-27 6 -14 -8 -10 -13" stroke="#fff" stroke-opacity=".5" stroke-width="4" fill="none" stroke-linecap="round"/>
 ${[-13,13].map(x=>`<g transform="translate(${x} 14)"><g class="eye"><ellipse rx="7.4" ry="8.900" fill="#fff"/><g class="pu"><circle r="4.300" fill="#2a0c10"/><circle cx="1.300" cy="-1.600" r="1.300" fill="#fff"/></g></g><path class="arc" fill="none" stroke="#3a0a0c" stroke-width="3" stroke-linecap="round"/></g>`).join('')}
 <path class="br" d="M-7 1C-3 -3 3 -3 7 1" stroke="#3a0a0c" stroke-width="3.200" fill="none" stroke-linecap="round"/><path class="br" d="M-7 1C-3 -3 3 -3 7 1" stroke="#3a0a0c" stroke-width="3.200" fill="none" stroke-linecap="round"/>
 <path class="mo" fill="#5b0a10" stroke="#3a0a0c" stroke-width="2.200" stroke-linejoin="round"/></g>
 ${[0,1].map(()=>`<g class="gv"><circle r="12.500" fill="${c[3]}"/><path d="M-5 -5C-2 -8 3 -8 6 -5" stroke="#fff" stroke-opacity=".6" stroke-width="2.600" fill="none" stroke-linecap="round"/></g>`).join('')}</g></svg>`;
 const q=k=>[...box.querySelectorAll('.'+k)],m={box,st,t:{...D,...S[st].v},p:{...D,...S[st].v},vel:{},k:0,kv:0,ph:uid*1.7,on:true,e:{all:q('all')[0],bar:q('bar')[0],bd:q('bd')[0],fl:q('fl')[0],eye:q('eye'),pu:q('pu'),arc:q('arc'),br:q('br'),mo:q('mo')[0],gv:q('gv')},
 set(n){if(m.st==n)return;m.st=n;m.t={...D,...S[n].v};m.kv=n=='ecoute'||n=='repos'?1:3.2;if(still.matches){m.p={...m.t};draw(m,0)}},hop(){m.kv=3.6}};
 all.push(m);seen.observe(box);box.__m=m;draw(m,0);return m}
const seen=new IntersectionObserver(l=>l.forEach(e=>{if(e.target.__m)e.target.__m.on=e.isIntersecting}));
function draw(m,t){const p=m.p,s=S[m.st],mv=still.matches?0:1,e=m.e,sp=s.slow?.45:1,u=t*sp+m.ph;
 // le corps : la pointe ondule, la base reste stable
 const P=(x,y)=>{const h=Math.max(0,-y/384),a=mv*(s.slow?16:30);return ((x+Math.sin(u*2.6-h*1.8)*a*h*h+Math.sin(u*4.3)*a*.3*h)*.15).toFixed(2)+' '+((y-mv*Math.sin(u*3.4)*12*h)*.15).toFixed(2)};
 e.fl.setAttribute('d',`M${P(8,-384)}C${P(53,-194)} ${P(258,-104)} ${P(258,126)}A38.700 38.700 0 0 1 ${P(-258,126)}C${P(-258,-14)} ${P(-172,-99)} ${P(-87,-184)}C${P(-80,-84)} ${P(-52,-24)} ${P(8,6)}C${P(-12,-134)} ${P(-22,-254)} ${P(8,-384)}Z`);
 const br=mv*Math.sin(u*2.1)*.014,k=m.k,sy=p.sq*(1+br+k*.16),sx=(1+(1-p.sq)*.6)*(1-br-k*.12);
 e.all.setAttribute('transform',`translate(0 ${(-mv*(2.5-2.5*Math.cos(u*2.1))-Math.max(0,k)*8).toFixed(2)})`);
 e.bd.setAttribute('transform',`rotate(${p.lean.toFixed(2)} 0 58) translate(0 58) scale(${sx.toFixed(4)} ${sy.toFixed(4)}) translate(0 -58)`);
 const c=(t+m.ph)%3.4,bl=mv&&c<.2&&p.lid>.5?Math.abs(c-.1)/.1:1,lid=Math.max(.02,p.lid*bl),shut=p.lid<.25;
 const lk=mv&&(m.st=='present'||m.st=='salut')?Math.sin(t*.9+m.ph)*2:0;
 e.eye.forEach((g,i)=>{g.setAttribute('transform',`scale(1 ${lid.toFixed(3)})`);g.style.display=shut?'none':'';e.pu[i].setAttribute('transform',`translate(${(p.px+lk).toFixed(2)} ${p.py.toFixed(2)})`)});
 e.arc.forEach(a=>{a.style.display=shut?'':'none';a.setAttribute('d',`M-6.500 0Q0 ${(p.arc*2).toFixed(2)} 6.500 0`)});
 e.br.forEach((b,i)=>{const z=i?1:-1;b.setAttribute('transform',`translate(${z*14} ${(p.by+(i?p.bw:0)).toFixed(2)}) rotate(${(-z*p.ba).toFixed(2)})`)});
 const tk=s.talk&&mv?Math.abs(Math.sin(t*9)*Math.sin(t*3.1+1))*9-3:0,mo=Math.max(1,p.mo+tk),w=p.mw,y=30;
 const n=v=>v.toFixed(2);e.mo.setAttribute('d',`M${n(-w)} ${y}C${n(-w*.4)} ${n(y+p.mc)} ${n(w*.4)} ${n(y+p.mc)} ${n(w)} ${y}C${n(w*.9)} ${n(y+p.mc+mo)} ${n(-w*.9)} ${n(y+p.mc+mo)} ${n(-w)} ${y}Z`);
 const G=(g,x,y,a,r)=>g.setAttribute('transform',`translate(${x.toFixed(2)} ${y.toFixed(2)}) rotate(${r}) scale(${Math.max(0,a).toFixed(3)})`),wv=s.wave&&mv?Math.sin(t*8):0;
 G(e.gv[0],p.glx,p.gly,p.gl,0);G(e.gv[1],p.grx+wv*5,p.gry-Math.abs(wv)*2,p.gr,(wv*14).toFixed(1));
 e.bar.setAttribute('transform',`translate(0 ${p.bary.toFixed(2)}) scale(${Math.max(0,p.bar).toFixed(3)})`)}
let last=0;
function tick(now){const t=now/1000,dt=Math.min(.033,t-last);last=t;for(const m of all){if(!m.on)continue;for(const k in D){const v=m.vel[k]||0,a=(m.t[k]-m.p[k])*230-v*21;m.vel[k]=v+a*dt;m.p[k]+=m.vel[k]*dt}m.kv+=(-m.k*170-m.kv*9)*dt;m.k+=m.kv*dt;draw(m,t)}if(!still.matches)requestAnimationFrame(tick)}

return{flame,tick}})();
if(!still.matches)requestAnimationFrame(tick);
// ---- icônes ----
const TR={plus:'<path d="M12 5v14M5 12h14"/>',moins:'<path d="M5 12h14"/>',x:'<path d="m6 6 12 12M18 6 6 18"/>',ok:'<path d="m4 13 5 5L20 6"/>',g:'<path d="m15 5-7 7 7 7"/>',d:'<path d="m9 5 7 7-7 7"/>',haut:'<path d="m5 15 7-7 7 7"/>',bas:'<path d="m5 9 7 7 7-7"/>',loupe:'<circle cx="10.500" cy="10.500" r="6.500"/><path d="m16 16 5 5"/>',lire:'<path d="M8 5v14l11-7z" fill="currentColor"/>',pause:'<path d="M8 5v14M16 5v14"/>',poignee:'<path d="M5 9h14M5 15h14"/>',maison:'<path d="M4 11 12 4l8 7v9H4z"/>',halt:'<path d="M3 9v6M7 6v12M17 6v12M21 9v6M7 12h10"/>',courbe:'<path d="M4 18 10 11l4 3 6-8"/>',regl:'<path d="M4 7h10M18 7h2M4 17h2M10 17h10"/><circle cx="16" cy="7" r="2"/><circle cx="8" cy="17" r="2"/>',moi:'<circle cx="12" cy="8" r="4"/><path d="M4 21c1-5 4-7 8-7s7 2 8 7"/>',repas:'<path d="M7 3v7a3 3 0 0 0 0 0v11M4 3v5a3 3 0 0 0 6 0V3M17 21V3c-3 2-4 5-4 9h4"/>'};
const ico=(n,t=20)=>`<svg width="${t}" height="${t}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${TR[n]}</svg>`;
// ---- dessins animés : seuls ceux qui sont à l'écran bougent ----
const LIB=LIBRARY.filter(e=>EX[e.id]),parId=Object.fromEntries(LIB.map(l=>[l.id,l])),vus=new Set;
for(const e of LIB)e.rech=norm(e.n+' '+e.m+' '+(EQUIP[e.eq]||'')+' '+(EX[e.id].mus||''));
const voit=new IntersectionObserver(l=>l.forEach(e=>e.isIntersecting?vus.add(e.target):vus.delete(e.target)),{rootMargin:'40px'});
const dess=(el,t)=>{if(el.dataset.id)el.innerHTML=drawAt(el.dataset.id,t)};
const exo=(id,x='')=>!EX[id]?`<span class="exo sans">${ico('halt',30)}</span>`:`<svg class="exo" data-id="${id}" viewBox="${EX[id].vb||VB}" role="img" aria-label="${esc(parId[id].n)}, animation" ${x}></svg>`;
// survol = bouge seulement quand la souris passe dessus
const anime=(z,survol)=>$$('svg.exo:not([data-vu])',z).forEach(s=>{s.dataset.vu=1;dess(s,.8);if(survol){const b=s.closest('[data-surv]')||s;b.onmouseenter=()=>vus.add(s);b.onmouseleave=()=>vus.delete(s)}else voit.observe(s)});
const oublie=z=>$$('svg.exo',z).forEach(s=>{voit.unobserve(s);vus.delete(s)});
let av=0;const joue=n=>{if(n-av>36){av=n;for(const e of vus)e.isConnected?e.dataset.stop||dess(e,n/1000):vus.delete(e)}requestAnimationFrame(joue)};if(!still.matches)requestAnimationFrame(joue);
// ---- la barre : une plaque par exercice, remplie selon les séries faites ----
let nb=0;const barre=(el,done,tot,h,txt)=>{const id='pl'+nb++,n=6,w=16,cy=h/2;let s=`<defs><linearGradient id="${id}" x1="0" y1="0" x2="0" y2="1"><stop stop-color="#ffb23d"/><stop offset="1" stop-color="#f04512"/></linearGradient></defs><rect x="0" y="${cy-2.5}" width="328" height="5" rx="2" fill="#b9b3b8"/>`;
 for(let i=0;i<n;i++){const H=h*(.92-i*.075),f=borne((done-i*3)/3);for(const m of[-1,1]){const x=164+m*(52+i*20)-w/2,y=cy-H/2;s+=`<rect x="${x}" y="${y}" width="${w}" height="${H}" rx="5" fill="#2a1512"/>${f?`<svg x="${x}" y="${y}" width="${w}" height="${H}"><rect y="${H*(1-f)}" width="${w}" height="${H}" rx="${f==1?5:0}" fill="url(#${id})"/></svg>`:''}<rect x="${x}" y="${y}" width="${w}" height="${H}" rx="5" fill="none" stroke="${f?'#ff9a54':'#ffffff90'}" stroke-width="1.3"/>`}}
 el.innerHTML=s+(txt?`<rect x="129" y="${cy-15}" width="70" height="30" rx="15" fill="#0f0d11" stroke="#ffffff40"/><text x="164" y="${cy+6}" text-anchor="middle" fill="#fff" font-size="16" font-weight="700" font-family="system-ui">${txt}</text>`:'')};
// ---- le corps : couleurs par muscle, posées sur la photo ----
const G=['Pecs','Dos','Épaules','Biceps','Triceps','Quadriceps','Ischios','Fessiers','Mollets','Abdos','Avant-bras'],PW=520,PH=1209,TW=PW*4;let pix=null;const attente=new Map;
// demos/silhouette.js : pour chaque vue, à gauche (muscle et tissu, force, relief), à droite (contour, ombre des sillons)
const corps=(cv,coul,pas=2)=>{if(!pix){attente.set(cv,[coul,pas]);return}const W=Math.floor(PW*2/pas),H=Math.floor(PH/pas);if(cv.width!=W||cv.height!=H){cv.width=W;cv.height=H}const cx=cv.getContext('2d'),o=cx.createImageData(W,H),D=o.data;
 for(let j=0,q=0;j<H;j++)for(let i=0;i<W;i++,q+=4){const x=i*pas,a=(j*pas*TW+x+(x<PW?0:PW))*4,b=a+PW*4;if(!(D[q+3]=pix[b]))continue;const g=pix[a+2],m=Math.floor(pix[a]/20)-1,c=m>=0&&coul[G[m]];
  if(c){const tis=pix[a]%20>4,t=borne((g-120)/110),k=pix[a+1]/255,om=(tis?.34+borne((g-50)/50)*.36:.4+.66*t)*pix[b+1]/255,hi=tis?0:borne((t-.72)/.28)*.22;for(let n=0;n<3;n++){const l=c[n]*om;D[q+n]=Math.min(255,l+(255-l)*hi)*k+g*(1-k)}}else D[q]=D[q+1]=D[q+2]=g}
 cx.putImageData(o,0,0)};
const touche=(cv,e)=>{if(!pix)return;const r=cv.getBoundingClientRect(),x=Math.floor((e.clientX-r.left)/r.width*PW*2),y=Math.floor((e.clientY-r.top)/r.height*PH);if(x<0||y<0||x>=PW*2||y>=PH)return;return G[Math.floor(pix[(y*TW+x+(x<PW?0:PW))*4]/20)-1]};
const im=new Image;im.src=CORPS;im.decode().then(()=>{const c=document.createElement('canvas');c.width=TW;c.height=PH;const k=c.getContext('2d',{willReadFrequently:true});k.drawImage(im,0,0);pix=k.getImageData(0,0,TW,PH).data;for(const[cv,a]of attente)if(cv.isConnected)corps(cv,...a);attente.clear()}).catch(()=>{});
// ---- repères d'entraînement, les mêmes que dans l'app (gen.js) ----
const SCHEME={muscle:{s:[4,'6-8',150],c:[3,'8-10',120],i:[3,'10-12',75],a:[3,'15',60]},tone:{s:[3,'10-12',90],c:[3,'12',75],i:[3,'12-15',60],a:[3,'20',45]},force:{s:[5,'4-6',180],c:[4,'6-8',150],i:[3,'8-10',90],a:[3,'12',60]},forme:{s:[3,'10',90],c:[3,'10-12',75],i:[2,'12-15',60],a:[2,'15',45]}};
const BUTS={muscle:'Prendre du muscle',force:'Gagner en force',tone:'Se tonifier',forme:'Garder la forme'};
const HARD=new Set('tractlest tractlarge muscleup handstand pistol snatch cleanjerk powerclean hangclean overheadsq zercher dragonflag kbsnatch turkish pompesclap pompesarcher tractneg soulevesumo souledeficit bradford copenhague benchpause squatpause boxsquat milbarreass rowbsupi rowkroc soulevetrap boxjump fentessaut lsit devilpress manmaker cubanpress'.split(' '));
const MOVE=['inclin','déclin','écarté|fly|pec deck','couché|chest press|floor press|pompes','dips','tirage vertical|traction|chin-up','rowing|row\\b','shrug','pull-over|bras tendus poulie','latéral','frontal','oiseau|face pull|pull-apart','épaules|militaire|arnold|push press','rotation externe','marteau','pupitre|spider','tête|front ','extension triceps','kickback|extension de hanche','presse|squat','fente|split|step-up','leg extension|extension de jambe','leg curl|nordic','roumain|good morning|jambes tendues','soulevé de terre','hip thrust|pont fessier','abduct|abduction|marche latérale','adduct','mollets debout','mollets assis','crunch|relevé de buste','planche|gainage|hollow','jambes|genoux','rotation|bûcheron|twist','pallof','lombaire|superman','curl','marche','poignet','rameur|skierg','vélo|bike','tapis|escalier|stepper'].map(x=>new RegExp(x,'i'));
const proches=(id,n=4)=>{const s=parId[id],A=MOVE.map(r=>r.test(s.n));return LIB.filter(e=>e.id!=id&&e.m==s.m&&(e.k=='e')==(s.k=='e')&&!HARD.has(e.id)).map((e,i)=>{let v=-i/1e4;MOVE.forEach((r,j)=>{const b=r.test(e.n);if(A[j]&&b)v+=4;else if(A[j]!=b)v-=.5});if(e.k==s.k)v+=3;if(e.eq==s.eq)v+=1.5;if('CE'.includes(e.eq)&&!'CE'.includes(s.eq))v-=5;return[v,e]}).sort((a,b)=>b[0]-a[0]).slice(0,n).map(x=>x[1])};
const SPLITS={FB:[['Quadriceps','c'],['Pecs','c'],['Dos','c'],['Ischios','i'],['Épaules','c'],['Abdos','a'],['Fessiers','i'],['Biceps','i'],['Triceps','i']],Push:[['Pecs','s'],['Pecs','c'],['Épaules','c'],['Pecs','i'],['Épaules','i'],['Triceps','i'],['Triceps','i'],['Abdos','a']],Pull:[['Dos','s'],['Dos','c'],['Dos','c'],['Épaules','i'],['Biceps','i'],['Dos','i'],['Biceps','i'],['Abdos','a']],Legs:[['Quadriceps','s'],['Ischios','i'],['Fessiers','c'],['Quadriceps','i'],['Mollets','i'],['Fessiers','i'],['Abdos','a'],['Ischios','i']],Haut:[['Pecs','c'],['Dos','c'],['Épaules','c'],['Dos','c'],['Pecs','i'],['Épaules','i'],['Biceps','i'],['Triceps','i']],Bas:[['Quadriceps','s'],['Fessiers','c'],['Ischios','i'],['Quadriceps','i'],['Fessiers','i'],['Mollets','i'],['Abdos','a'],['Abdos','a']]};
const SNOM={FB:'Corps entier',Push:'Poussée',Pull:'Tirage',Legs:'Jambes',Haut:'Haut du corps',Bas:'Bas du corps'};
const PAIN={genoux:/fente|squat|saut|bulgare|step|leg extension|hack/i,dos:/soulevé de terre|good morning|rowing barre|squat barre|extension lombaire|t-bar/i,'épaules':/militaire|dips|nuque|menton|développé couché barre|upright/i};
const rang=(p,t)=>{const i=p.indexOf(t);return i<0?9:i};let num=1;
const programme=o=>{const n=o.days.length,sp=n<=2?Array(n).fill('FB'):n==3?(o.level=='debutant'?['FB','FB','FB']:['Push','Pull','Legs']):n==4?['Haut','Bas','Haut','Bas']:['Push','Pull','Legs','Haut','Bas'].concat(n>5?['FB','FB'].slice(0,n-5):[]);
 const nex={45:5,60:6,75:7,90:8}[o.dur]||6,EQ=o.eq=='machines'?['M','S','P']:o.eq=='maison'?['H','C','E']:['M','S','P','H','B','C','K'],lib=LIB.filter(e=>EQ.includes(e.eq)&&!'de'.includes(e.k)&&!HARD.has(e.id)&&!o.pain.some(p=>PAIN[p].test(e.n))),pris=new Map,let_={};
 return sp.map((s,si)=>{const deja=new Set,ex=[];for(const[m,t]of SPLITS[s].slice(0,nex)){const pr={s:['s','c'],c:['c','s','i'],i:['i','c'],a:['a']}[t],ca=lib.filter(e=>e.m==m&&!deja.has(e.id)).sort((a,b)=>rang(pr,a.k)-rang(pr,b.k)||EQ.indexOf(a.eq)-EQ.indexOf(b.eq)||(pris.get(a.id)||0)-(pris.get(b.id)||0)),po=ca.filter(e=>pr.includes(e.k)),L=po.length?po:ca,pk=L[si%Math.max(1,Math.min(2,L.length))];if(!pk)continue;deja.add(pk.id);pris.set(pk.id,(pris.get(pk.id)||0)+1);let[sets,reps,rest]=SCHEME[o.goal][t=='s'&&o.level=='debutant'?'c':t];if(o.level=='debutant')sets=Math.max(2,sets-1);if(pk.id=='planche')reps='30-45 s';ex.push({id:pk.id,sets,reps,rest})}
  let_[s]=(let_[s]||0)+1;return{id:'s'+(num++)+Math.random().toString(36).slice(2,6),n:SNOM[s]+(sp.filter(x=>x==s).length>1?' '+'ABCDEFG'[let_[s]-1]:''),ex,day:o.days[si]}})};
const bilan=s=>{let sec=0,n=0;const mu={};for(const e of s.ex){n+=e.sets;sec+=e.sets*(45+e.rest);const m=parId[e.id].m;mu[m]=(mu[m]||0)+e.sets}return{n,min:Math.round(sec/60),mu}};
// Allure au seuil (tenue environ une heure), d'après les courses de l'année, comme dans l'app (app.js).
const seuil=L=>{let b=0;for(const l of L){if(l.kind!='run'||!(l.km>=3)||!(l.sec>600)||l.start<Date.now()-365*864e5)continue;const p=l.sec/l.km*(3600/l.sec)**(.06/1.06);if(p>150&&(!b||p<b))b=p}return Math.round(b)};
const repos=s=>s>=60?Math.floor(s/60)+' min'+(s%60?' '+s%60:''):s+' s';
// ---- besoins du jour, mêmes calculs que l'app (tools.js et nutri2.js) ----
const NEAT={assis:[.15,'Assis'],moments:[.3,'Debout par moments'],souvent:[.45,'Souvent debout'],actif:[.6,'Très actif']},MET={leg:[4,'Légère'],moy:[6,'Moyenne'],int:[8,'Intense']};
const besoins=(p,seanceCeJour)=>{const bmr=10*p.w+6.25*p.h-5*p.age+(p.sex=='h'?5:-161),neat=bmr*NEAT[p.neat][0],sport=p.sess*p.min/60*MET[p.int][0]*p.w/7,tdee=bmr+neat+sport,bmi=p.w/(p.h/100)**2,bloc=p.goal=='seche'&&(p.age<18?'mineur':bmi<20?'poids':''),goal=bloc?'stable':p.goal;
 const rate=goal=='stable'?0:goal=='seche'?Math.min(.4,p.w*.007):.25,plancher=Math.max(bmr,p.sex=='h'?1600:1300),kcal=Math.max(plancher,tdee+(goal=='seche'?-1:1)*rate*1100),lim=Math.min(p.w,30*(p.h/100)**2),P=Math.round(lim*(goal=='seche'?2.2:1.8)),l=Math.round(lim*.9),g=Math.max(0,Math.round((kcal-P*4-l*9)/4)),o={kcal:Math.round(kcal/10)*10,p:P,g,l,bmr,neat,sport,tdee,bloc,plus:0};
 const j=Object.values(S.semaine).filter(Boolean).length;if(seanceCeJour!=null&&j>0&&j<7){const up=Math.min(40,Math.round(g*.15));o.plus=seanceCeJour?up:Math.max(-Math.round(up*j/(7-j)),-Math.round(g*.3));o.g+=o.plus;o.kcal+=o.plus*4}return o};
// ---- données d'exemple, gardées dans ce navigateur ----
const KEY='braize-maquette-1';let S;try{S=JSON.parse(localStorage.getItem(KEY))}catch(e){}
const neuf=()=>{const s=programme({goal:'muscle',level:'inter',days:[0,1,3,4],dur:60,eq:'tout',pain:[]});return{co:0,profil:{sex:'h',age:25,h:178,w:75,neat:'moments',sess:4,min:60,int:'moy',goal:'prise'},seances:s,semaine:Object.fromEntries(s.map(x=>[x.day,x.id])),menu:{},ok:{},regl:{perWeek:4,exRest:150,fcmax:190,sports:['muscu','course','velo'],before:1,eve:0,flame:1,idle:1,weigh:0,vis:'amis',sorties:1}}};
if(!S||!S.seances||!S.regl||S.seances.some(s=>s.ex.some(e=>!parId[e.id])))S=neuf();
const garde=()=>{try{localStorage.setItem(KEY,JSON.stringify(S))}catch(e){}};
const JOURS=['Lundi','Mardi','Mercredi','Jeudi','Vendredi','Samedi','Dimanche'],auj=(new Date().getDay()+6)%7;
let tt;const dis=t=>{const e=$('#avis');e.textContent=t;e.classList.add('o');clearTimeout(tt);tt=setTimeout(()=>e.classList.remove('o'),2600)};
const seg=(nom,l,v)=>`<div class="seg" role="group" data-seg="${nom}">${l.map(([k,t])=>`<button data-v="${k}" aria-pressed="${k==v}">${t}</button>`).join('')}</div>`;
const fen=$('#fen');fen.addEventListener('click',e=>{if(e.target==fen||e.target.closest('[data-ferme]'))fen.close()});fen.addEventListener('close',()=>{oublie(fen);setTimeout(()=>{if(!fen.open)fen.className=''},500)});
// Le ressort commun à tout le site, puis la pastille des sélecteurs qui glisse d'un choix à l'autre.
const RES=(()=>{const f=t=>1-(1+8*t)*Math.exp(-8*t),l=`linear(${[...Array(33)].map((_,i)=>(f(i/32)/f(1)).toFixed(4)).join()})`;return CSS.supports('transition-timing-function',l)?l:'cubic-bezier(.3,.6,.1,1)'})();document.documentElement.style.setProperty('--res',RES);
document.addEventListener('click',e=>{const s=e.target.closest('.seg'),a=s&&$('[aria-pressed=true]',s);if(!a||still.matches)return;const r=a.getBoundingClientRect(),n=s.dataset.seg;requestAnimationFrame(()=>{const t=s.isConnected?s:$(`[data-seg="${n}"]`),b=t&&$('[aria-pressed=true]',t);if(!b)return;const q=b.getBoundingClientRect(),x=r.left-q.left,y=q.right-r.right;if(Math.abs(x)+Math.abs(y)<2)return;b.animate([{left:x+'px',right:y+'px'},{left:0,right:0}],{pseudoElement:'::before',duration:460,easing:RES})})},true);
const ouvre=(h,c='')=>{fen.innerHTML=`<button class="rond ferme" data-ferme aria-label="Fermer">${ico('x')}</button>`+h;fen.className=c;if(!fen.open)fen.showModal();fen.scrollTop=0;anime(fen)};
document.addEventListener('submit',e=>e.preventDefault());
window.B={RES,$,$$,still,esc,fr,borne,norm,flame,ico,LIB,parId,exo,anime,oublie,dess,barre,corps,touche,G,SCHEME,BUTS,proches,programme,bilan,repos,seuil,NEAT,MET,besoins,S,garde,neuf,JOURS,auj,dis,seg,ouvre,fen,pages:{},
 REC:[255,122,46],MOI:[74,168,255]};
}
