const D={lid:1,arc:0,px:1,py:1,by:0,ba:0,bw:0,mw:8.5,mc:3,mo:7,sq:1,gl:0,glx:-44,gly:34,gr:0,grx:44,gry:34,bar:0,bary:24,lean:0};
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
