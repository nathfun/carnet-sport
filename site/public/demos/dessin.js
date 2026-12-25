// Démos d'exercices de Braize, dessinées par code. Vue de profil, personnage tourné vers la droite.
// Repère : -200 -190 400 375, sol à y = 153. Chaque exercice = une fonction (k, v) : k = avancée du mouvement (0 à 1), v = vitesse.
// ---- géométrie ----
const V=(x,y)=>({x,y}),add=(a,b,k=1)=>V(a.x+b.x*k,a.y+b.y*k),mix=(a,b,t)=>a+(b-a)*t,mv=(a,b,t)=>V(mix(a.x,b.x,t),mix(a.y,b.y,t)),f=n=>n.toFixed(1),q=p=>f(p.x)+' '+f(p.y),rad=Math.PI/180;
const dir=a=>V(Math.sin(a*rad),-Math.cos(a*rad)); // 0 = vers le haut, positif = vers l'avant
const P=(d,c,x='')=>`<path d="${d}" fill="${c}" ${x}/>`,L=(d,s,w,x='')=>`<path d="${d}" fill="none" stroke="${s}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round" ${x}/>`,Li=(a,b,s,w,x)=>L(`M${q(a)}L${q(b)}`,s,w,x);
const C=(p,r,c,x='')=>`<circle cx="${f(p.x)}" cy="${f(p.y)}" r="${r}" fill="${c}" ${x}/>`,R=(x,y,w,h,r,c,o='')=>`<rect x="${f(x)}" y="${f(y)}" width="${f(w)}" height="${f(h)}" rx="${r}" fill="${c}" ${o}/>`;
const frame=(a,b)=>{const l=Math.hypot(b.x-a.x,b.y-a.y)||.01,u=V((b.x-a.x)/l,(b.y-a.y)/l);return{l,u,n:V(u.y,-u.x),at(t,s){return add(add(a,u,l*t),this.n,s)}}};
// fl : 1 = bout plat à l'arrivée, 2 = plat au départ
const limb=(a,b,ra,rb,bf=0,bb=0,fl=0)=>{const k=frame(a,b);return `M${q(k.at(0,ra))}C${q(k.at(.3,ra+bf))} ${q(k.at(.62,rb+bf))} ${q(k.at(1,rb))}${fl==1?'L':`A${f(rb)} ${f(rb)} 0 0 1 `}${q(k.at(1,-rb))}C${q(k.at(.62,-rb-bb))} ${q(k.at(.3,-ra-bb))} ${q(k.at(0,-ra))}${fl==2?'':`A${f(ra)} ${f(ra)} 0 0 1 ${q(k.at(0,ra))}`}Z`};
// ombre en croissant le long d'un bord (g = 1 ou -1)
const moon=(k,g,ra,rb,b,t0=.02,t1=.98)=>`M${q(k.at(t0,g*ra))}C${q(k.at(.3,g*(ra+b)))} ${q(k.at(.62,g*(rb+b)))} ${q(k.at(t1,g*rb))}C${q(k.at(.62,g*(rb+b)*.42))} ${q(k.at(.3,g*(ra+b)*.42))} ${q(k.at(t0,g*ra))}Z`;
const ik=(a,b,l1,l2,s)=>{const dx=b.x-a.x,dy=b.y-a.y,d=Math.max(Math.abs(l1-l2)+.01,Math.min(Math.hypot(dx,dy),l1+l2-.01)),h=Math.atan2(dy,dx),c=Math.acos((l1*l1+d*d-l2*l2)/(2*l1*d));return V(a.x+l1*Math.cos(h+s*c),a.y+l1*Math.sin(h+s*c))};
// courbe fermée et lisse passant par des points
const loop=p=>{const n=p.length,g=i=>p[(i+n)%n];return 'M'+q(p[0])+p.map((_,i)=>{const a=g(i-1),b=g(i),c=g(i+1),d=g(i+2);return `C${q(add(b,V(c.x-a.x,c.y-a.y),1/6))} ${q(add(c,V(d.x-b.x,d.y-b.y),-1/6))} ${q(c)}`}).join('')+'Z'};
// ---- personnages ----
const LOOK={
homme:{sk:'#f9ae74',sh:'#e5824a',far:'#dd8750',fs:'#c06a38',top:'#4d3c5a',top2:'#3a2c45',low:'#6b5a76',low2:'#4f4159',hair:'#241a22',coif:'court',g:1},
femme:{sk:'#b96a41',sh:'#934c2b',far:'#9d5835',fs:'#7f4427',top:'#565c94',top2:'#41467a',low:'#454a78',low2:'#33375c',hair:'#241a22',coif:'chignon',g:.86,f:1},
femme2:{sk:'#fcc49c',sh:'#e8996a',far:'#e0a076',fs:'#c57f55',top:'#4f6470',top2:'#3b4d58',low:'#40535e',low2:'#2f3f48',hair:'#7d3a1d',coif:'queue',g:.86,f:1}};
let H=LOOK.homme; // tenue en cours, avec ef = effort (0 à 1), cl = paupières fermées, v = vitesse
const trim='#ff9a3c',INK='#1b1318',M1='var(--metal)',M2='var(--metal2)',HI='#ffffff2e';
const defs='<defs><linearGradient id="mu" x1="0" y1="0" x2="1" y2="1"><stop stop-color="#f4553c"/><stop offset="1" stop-color="#d42c26"/></linearGradient></defs>';
// tête
const HAIRF=c=>P('M-35 8C-48 -30 -28 -58 2 -56C26 -55 38 -38 34 -16C24 -20 12 -28 6 -38C0 -24 -14 -14 -24 -12C-24 -2 -28 6 -35 8Z',c)+L('M-30 -34C-22 -46 -10 -51 2 -50','#ffffff2e',2.4)+L('M-36 -20C-22 -35 -8 -42 5 -45',trim,5);
const coifD=()=>H.coif=='chignon'?`<circle cx="-18" cy="-64" r="17" fill="${H.hair}"/>`+L('M-27 -70C-23 -77 -14 -78 -10 -73','#ffffff2e',2.4):H.coif=='queue'?`<g transform="rotate(${f(-(H.v||0)*9)} -30 -38)">${P('M-24 -52C-52 -58 -70 -34 -66 -4C-65 14 -58 26 -52 30C-52 18 -48 8 -46 -4C-44 -18 -38 -26 -26 -28Z',H.hair)}${L('M-36 -46C-54 -40 -60 -20 -57 4','#ffffff2e',2.4)}</g>`+L('M-34 -46L-28 -30',trim,6):'';
const coifF=()=>H.coif=='court'?P('M-35 5C-44 -10 -46 -34 -33 -49C-22 -63 2 -69 20 -65C37 -61 45 -48 40 -34C39 -28 36 -22 34 -17C32 -26 27 -31 19 -31C6 -30 -7 -32 -16 -40C-16 -29 -20 -21 -25 -15L-26 1C-28 4 -32 6 -35 5Z',H.hair)+L('M-20 -50C-8 -58 10 -60 24 -54M-10 -42C2 -47 16 -47 28 -42M-35 -34C-32 -42 -28 -47 -24 -50','#ffffff30',2.6):HAIRF(H.hair);
const eye=(x,r)=>H.cl?L(`M${x-r} 2C${x-1} 5 ${x+1} 5 ${x+r} 2`,INK,2.6):`<ellipse cx="${x}" cy="1" rx="${r}" ry="${f(5.6-1.2*(H.ef||0))}" fill="${INK}"/><circle cx="${x+1.5}" cy="-1" r="1.4" fill="#fff"/>`;
const face=()=>{const e=H.ef||0,w=f(-1*0+2.6*e),m=(a,b)=>f(mix(a,b,e));return coifD()+P('M-33 -20C-34 -50 28 -56 33 -18C34 -10 38 0 37 5C36 9 33 9 32 12C31 30 22 47 6 47C-12 47 -26 34 -31 12Z',H.sk)
+P('M-31 12C-26 34 -12 47 6 47C13 47 19 43 23 37C8 42 -14 36 -22 8Z',H.sh,'opacity=".38"')+`<ellipse cx="15" cy="16" rx="0" ry="0"/><ellipse cx="-13" cy="17" rx="7" ry="4.500" fill="#ff6a3c" opacity="${f(.16+.2*e)}"/><ellipse cx="-32" cy="4" rx="9" ry="12" fill="${H.sk}"/>`+L('M-35 0C-31 -2 -29 4 -32 8',H.sh,2.4)+eye(-1,4)+eye(22,3.6)
+(H.f?L('M-6 -3L-10 -6M26 -3L30 -6',INK,2):'')
+`<g transform="translate(0 ${w})">${L(H.f?`M-10 ${m(-13,-14)}C-5 -18 3 -18 8 ${m(-14,-11)}M17 ${m(-14,-11)}C21 -18 27 -17 29 ${m(-13,-14)}`:`M-11 ${m(-11,-13)}C-6 -16 2 -15 8 ${m(-11,-8)}M17 ${m(-11,-8)}C21 -15 27 -14 30 ${m(-11,-13)}`,H.f?H.hair:INK,H.f?3.2:4.2)}</g>`
+L('M14 0C16 6 20 11 18 14C16 16 13 16 11 15',H.sh,2.8)+P(`M1 ${m(28,28)}C7 ${m(31,27)} 15 ${m(30,27)} 21 ${m(25,27)}C19 ${m(33,33)} 13 ${m(37,34)} 9 ${m(36,34)}C5 ${m(35,34)} 2 ${m(32,33)} 1 28Z`,'#6b1a18')+P(`M3 ${m(29,28.5)}C8 ${m(31.5,28)} 15 ${m(30.5,28)} 19.500 ${m(27,28)}C18 ${m(31,31)} 14 ${m(33,32)} 9 ${m(33,32)}C6 ${m(32.5,32)} 4 ${m(31,31)} 3 29Z`,'#fff')
+coifF()+(H.f?`<circle cx="-34" cy="19" r="3.400" fill="${trim}"/>`:'')};
const headAt=(S,a,r,fx=5)=>add(add(S,dir(a),H.f?44:46),dir(r+90),fx);
const neck=(S,h,r,a)=>P(limb(add(S,dir(a),2),add(add(h,dir(r+90),-5),dir(r),-12),12*H.g,10.5*H.g),H.sh);
const head=(h,r)=>`<g transform="translate(${q(h)}) rotate(${f(r)}) scale(${H.f?.54:.56})">${face()}</g>`;
// jambes : short pour lui, legging pour elles
const shoe=(p,r,o)=>`<g transform="translate(${q(p)}) rotate(${r}) translate(11 9)">${P('M-21 -9C-20 -17 -4 -18 -2 -12C8 -3 17 -1 22 3C25 6 24 10 22 11H-21C-23 4 -22 -3 -21 -9Z',o?H.low2:H.low)}${P('M22 3C25 6 24 10 22 11H10C11 6 14 3 17 1Z','#ffffff',`opacity="${o?.12:.2}"`)}${P('M-21 -9C-21 -13 -18 -15.500 -14 -16L-16 11H-21C-23 4 -22 -3 -21 -9Z','#00000030')}${L('M0 -8L-4 -4M4.500 -5L.500 -1M9 -2.500L5.500 1.500',o?'#cfc4cc':'#fff',1.9)}${L('M-11 6L-6 -1M-6 6L-1 0',trim,2)}${L('M-19 9.500H21','#f6ede6',3)}${L('M-19 12.200H21',trim,2.6)}</g>`;
const leg=(h,kk,a,o)=>{const m=frame(kk,a),t=frame(h,kk),c=o?H.far:H.sk,c2=o?H.fs:H.sh,x=H.f?.94:1,A=[13*x,8*x,1,9*x],T=[21*x,13.5*x,5,3];
 let d=H.f?P(limb(m.at(.68,0),a,9,7.6,.3,1),c):P(limb(kk,a,...A),c)+P(moon(m,-1,A[0],A[1],A[3]),c2,'opacity=".55"');
 if(H.f){const l=o?H.low2:H.low,e=m.at(.74,0);d+=P(limb(kk,e,A[0],10.2,1.5,5.5,1),l)+Li(m.at(.74,9.4),m.at(.74,-11),trim,2.4)+P(moon(frame(kk,e),-1,A[0],10.2,5.5),'#00000022')+P(limb(h,kk,...T),l)+P(moon(t,-1,T[0],T[1],T[3]),'#00000026')+(o?'':L(`M${q(t.at(.15,2))}C${q(t.at(.4,4))} ${q(t.at(.7,3))} ${q(t.at(1,1))}`,'#ffffff1f',2.4))}
 else d+=P(limb(h,kk,...T),c)+P(moon(t,-1,T[0],T[1],T[3]),c2,'opacity=".55"')+(o?'':L(`M${q(add(kk,V(6,-3)))}C${q(add(kk,V(8,2)))} ${q(add(kk,V(6,7)))} ${q(add(kk,V(2,9)))}`,c2,2,'opacity=".7"'));
 if(!o){d+=L(`M${q(m.at(.25,-8))}C${q(m.at(.45,-12))} ${q(m.at(.6,-8))} ${q(m.at(.7,-5))}`,H.f?'#00000030':H.sh,2.2,'opacity=".8"')}
 return d+P(limb(m.at(.86,0),a,8*x,8.2*x,0,0,2),o?'#cfc4cc':'#f6ede6')};
const tip=(h,kk,o)=>{if(H.f)return'';const t=frame(h,kk),c=o?H.low2:H.low;return P(limb(h,t.at(.4,0),22.5,21.5,2,2,1),c)+(o?'':P(moon(frame(h,t.at(.4,0)),-1,22,21,2),'#00000022')+Li(t.at(.05,1),t.at(.37,1),'#ffffff26',3))};
const hem=(h,kk)=>{if(H.f)return'';const t=frame(h,kk);return Li(t.at(.4,21),t.at(.4,-21),trim,3.4)};
const pelvis=(h,S)=>{const b=S?frame(h,S):null;return C(h,H.f?20.5:22,H.low)+(b&&H.f?P(limb(h,b.at(.27,0),20,16.5,0,0,1),H.low)+Li(b.at(.27,15.5),b.at(.27,-15.5),trim,3):b?L(`M${q(b.at(.2,17))}C${q(b.at(.27,8))} ${q(b.at(.27,-8))} ${q(b.at(.2,-17))}`,H.low2,4):'')};
// buste : l'avant est du côté négatif
const torso=(h,S)=>{const b=frame(h,S);
 if(H.f){const d=limb(h,S,19,18,-4,-2);return P(d,H.sk)+P(moon(b,1,18,17,-4,.05,.95),H.sh,'opacity=".6"')+L(`M${q(b.at(.33,-7))}C${q(b.at(.4,-9))} ${q(b.at(.45,-9))} ${q(b.at(.5,-8))}`,H.sh,2)+P(limb(b.at(.55,0),S,16.2,18,.3,1.5,2),H.top)+P(loop([[.6,-13],[.68,-21],[.78,-22.5],[.9,-17],[.85,-8],[.68,-6]].map(a=>b.at(...a))),H.top)+P(moon(frame(b.at(.55,0),S),1,16,17.5,.3),H.top2)+Li(b.at(.55,13.5),b.at(.55,-15),trim,3)}
 return P(limb(h,S,20,22,-2,1),H.top)+P(moon(b,1,19.5,21.5,-2),H.top2)+L(`M${q(b.at(.36,-12))}C${q(b.at(.38,-4))} ${q(b.at(.36,3))} ${q(b.at(.32,8))}M${q(b.at(.47,-15))}C${q(b.at(.48,-9))} ${q(b.at(.46,-4))} ${q(b.at(.43,0))}`,H.top2,1.8)+L(`M${q(b.at(1.24,-9))}C${q(b.at(1.13,-13))} ${q(b.at(1.13,-13))} ${q(b.at(1.05,-19))}`,trim,3)};
// bras
const fist=(p,r,o)=>`<g transform="translate(${q(p)}) rotate(${f(r)}) scale(${H.f?.9:1})">${R(-10,-8,20,17,7.5,o?H.far:H.sk)}${P('M-9 4C-6 9.500 6 9.500 9 4C10 2 10 4 9.500 5C7 10 -7 10 -9.500 5Z',o?H.fs:H.sh,'opacity=".8"')}${L('M-4.500 -2V4.500M.500 -2V5M5.500 -2V4.500',o?H.fs:H.sh,1.7)}${L('M-8 -6.500C-3 -9.500 3 -9.500 7 -7',o?H.far:H.sk,4.4)}${L('M-7 -4.200C-3 -6.500 3 -6.500 6.500 -4.500',o?H.fs:H.sh,1.4)}</g>`;
const armF=(s,e,h,r)=>{const g=H.g;return P(limb(s,e,11*g,8.5*g,1,2),H.far)+P(limb(e,h,8.5*g,6.5*g,2,1),H.far)+P(moon(frame(e,h),-1,8.5*g,6.5*g,1),H.fs,'opacity=".6"')+fist(h,r,1)};
const watch=(e,h)=>{if(H.nw)return'';const m=frame(e,h),w=7.6*H.g;return Li(m.at(.76,w),m.at(.76,-w),'#3d3543',6)+Li(m.at(.73,1.2),m.at(.79,1.2),trim,3.2)};
const arm=(s,e,h,r,mid='')=>{const g=H.g,u=frame(s,e),m=frame(e,h);return P(limb(e,h,9.5*g,7*g,2.5,1.5),H.sk)+P(moon(m,-1,9.5*g,7*g,1.5),H.sh,'opacity=".55"')+P(limb(s,e,14*g,9.5*g,1,3),H.sk)+P(moon(u,-1,14*g,9.5*g,3),H.sh,'opacity=".55"')+L(`M${q(u.at(.26,-7*g))}C${q(u.at(.36,-2))} ${q(u.at(.36,4))} ${q(u.at(.25,9*g))}`,H.sh,2,'opacity=".7"')+mid+watch(e,h)+fist(h,r)};
// muscle : forme découpée dans la silhouette (corps) pour suivre le contour du membre, bord ombré, séparations fines, un reflet
let U=0;
const mus=(p,sep,hi='',corps='')=>{const d=loop(p),a='m'+(++U),b='c'+U,c=(id,x)=>`<clipPath id="${id}"><path d="${x}"/></clipPath>`;
 return c(a,d)+(corps?c(b,corps):'')+`<g ${corps?`clip-path="url(#${b})"`:''}><g clip-path="url(#${a})">${P(d,'url(#mu)')}${L(d,'#7d0f16',8,'opacity=".16"')}${L(d,'#7d0f16',3.5,'opacity=".22"')}${L(sep,'#8a1219',1.7,'opacity=".6"')}${hi?L(hi,'#ffb79a',3.2,'opacity=".5"'):''}</g></g>`};
const pts=(fr,l,g=1)=>l.map(a=>fr.at(a[0],a[1]*g)),ln=(fr,l,g=1)=>line(fr,l.map(a=>[a[0],a[1]*g]));
const line=(fr,l)=>{const p=l.map(a=>fr.at(...a));return `M${q(p[0])}C${q(p[1])} ${q(p[2])} ${q(p[3])}`};
// les muscles, chacun dans le repère de son membre
const cuisse=(h,kk)=>{const x=H.f?.94:1;return limb(h,kk,21*x,13.5*x,5,3)};
const chest=(h,S)=>{const b=frame(h,S),g=H.g;return mus(pts(b,[[.42,-17],[.5,-24],[.67,-27.5],[.85,-24],[.96,-15],[.97,-3],[.86,7],[.68,6],[.5,-4]],g),ln(b,[[.53,-17],[.61,-10],[.71,-4],[.82,0]],g)+ln(b,[[.79,-21],[.81,-15],[.84,-9],[.87,-4]],g),ln(b,[[.54,-21.5],[.61,-23.5],[.68,-24],[.76,-23.5]],g))};
const dorsal=(h,S)=>{const b=frame(h,S),g=H.g;return mus(pts(b,[[.16,24],[.4,30],[.68,32],[.8,26],[.93,10],[.88,-7],[.7,-9],[.5,-4],[.32,6]],g),ln(b,[[.31,13],[.48,7],[.64,2.5],[.83,0]],g)+ln(b,[[.42,17],[.56,13.5],[.7,9.5],[.85,5]],g),ln(b,[[.4,12.5],[.5,10],[.6,7.5],[.7,5.500]],g),H.f?limb(h,S,19,18,-4,-2)+limb(b.at(.55,0),S,16.2,18,.3,1.5,2):limb(h,S,20,22,-2,1))};
const quadri=(h,kk)=>{const t=frame(h,kk);return mus(pts(t,[[.12,12],[.2,28],[.5,30],[.76,24],[.92,14],[.94,8],[.87,2],[.7,-4],[.45,-7],[.2,-2]]),ln(t,[[.2,10],[.4,12],[.62,11],[.86,8.5]])+ln(t,[[.56,-3],[.66,0],[.76,3],[.86,5.5]]),ln(t,[[.3,18],[.42,19.5],[.55,18.5],[.68,16]]),cuisse(h,kk))};
const biceps=(s,e,k)=>{const u=frame(s,e),g=mix(0,4.5,k),c=H.g;return mus(pts(u,[[.08,17],[.3,24],[.6,26],[.88,20],[1,10],[.93,3],[.72,-3],[.46,-3.5],[.24,4]],c),ln(u,[[.3,3],[.5,4+g*.4],[.7,4+g*.4],[.88,4]],c),ln(u,[[.34,9.5+g*.3],[.45,9.8+g*.7],[.56,9.4+g*.8],[.68,8.4+g*.6]],c),limb(s,e,14*c,9.5*c,1+g*1.5,3))};
// ---- matériel ----
const floor=(x=-10,w=172)=>`<ellipse cx="${x}" cy="156" rx="${w}" ry="9" fill="var(--sol)"/>`;
// barre vue légèrement de biais : le fond part vers l'arrière, le poids de devant passe devant tout le reste
const NB=V(47,14),FB=V(-44,-13);
const disc=(p,r)=>{const e=(o,k,c,x='')=>`<ellipse cx="${f(p.x+o)}" cy="${f(p.y+o*.3)}" rx="${f(r*k*.9)}" ry="${f(r*k)}" fill="${c}" ${x}/>`,ring=(o,k,c,w)=>e(o,k,'none',`stroke="${c}" stroke-width="${w}"`);return e(-6,1,'var(--metal3)')+e(0,1,M1)+ring(0,.82,M2,2.4)+ring(0,.93,HI,1.4)+e(3,.6,'var(--metal3)')+e(7,.58,M1)+ring(7,.44,M2,2)+e(8,.2,M2)};
const barre=(w,r,ez)=>{const a=add(w,FB),b=add(w,NB),u=V(NB.x/49,NB.y/49),pt=(t,s)=>q(add(add(w,u,t),V(-u.y,u.x),s)),d=ez?`M${q(a)}L${pt(-27,0)}L${pt(-18,-3)}L${pt(-9,3)}L${pt(0,0)}L${pt(12,0)}L${q(b)}`:`M${q(a)}L${q(b)}`;return disc(a,r)+L(d,'var(--metal3)',7)+L(d,M2,5)+L(d,HI,1.4)};
const barreD=(w,r)=>{const b=add(w,NB);return disc(b,r)+Li(add(b,V(8,2.4)),add(b,V(17,5)),M2,6)+Li(add(b,V(8,1.4)),add(b,V(17,4)),HI,1.4)};
// partie de la barre qui repasse devant le corps, entre la main et le poids de devant
const barreV=w=>{const b=add(w,NB);return Li(w,b,'var(--metal3)',7)+Li(w,b,M2,5)+Li(w,b,HI,1.4)};
// barre de tirage : bouts coudés vers le bas
const tringle=(w,av)=>{const d=av?`M${q(w)}L${q(add(w,V(27,9)))}L${q(add(w,V(38,20)))}`:`M${q(w)}L${q(add(w,V(-38,-12.500)))}L${q(add(w,V(-49,-5)))}`,g=av?`M${q(add(w,V(29,11)))}L${q(add(w,V(38,20)))}`:`M${q(add(w,V(-40,-11)))}L${q(add(w,V(-49,-5)))}`;return L(d,'var(--metal3)',7.5)+L(d,M2,5.5)+L(d,HI,1.4)+L(g,M1,7.5)};
const dumb=(p,r)=>`<g transform="translate(${q(p)}) rotate(${f(r)})">${L('M-18 0H18',M2,6)}${[-1,1].map(m=>R(m*20-6,-15,12,30,4.5,M1)+R(m*20-3.5,-11,2.4,22,1.2,HI)+R(m*29-4,-10,8,20,3.5,M2)+R(m*29-2.5,-7,1.8,14,.9,HI)).join('')}</g>`;
const pad=(x,y,w,h=16)=>R(x,y,w,h,Math.min(8,h/2),M2)+R(x+3,y+1.5,w-6,h*.32,h*.16,HI)+L(`M${x+8} ${y+h-4}H${x+w-8}`,'#00000026',1.4,'stroke-dasharray="3 4"');
const pulley=(x,y)=>C(V(x,y),10,M2)+C(V(x,y),6,M1)+C(V(x,y),2,M2);
const foot=(...x)=>x.map(a=>R(a-7,148,14,6,2.5,'var(--metal3)')).join('');
const stack=(x,y,n,k,up)=>Li(V(x-12,-156),V(x-12,150),M2,2.4)+Li(V(x+12,-156),V(x+12,150),M2,2.4)+Array.from({length:n},(_,i)=>{const yy=y+i*10-(i<4?k*up:0);return R(x-21,yy,42,8.6,2,i<4?M2:M1)+R(x-19,yy+1.2,38,1.6,.8,HI)}).join('')+R(x+13,y+32-k*up,13,4,2,trim);
// ---- exercices ----
let NOW='';
const EX={
bulg:{qui:'femme',ecc:1,nom:'Fente bulgare',mus:'Quadriceps',a:1.4,b:1.25,d(k,v){
 const an=V(56,131),re=V(-92,64),hip=V(mix(20,-4,k),mix(-16,58,k)),le=mix(5,15,k),S=add(hip,dir(le),80),kn=ik(hip,an,78,75,-1),kr=ik(hip,re,78,75,-1),sw=v*5,h=headAt(S,le*.45,le*.3);
 const A=o=>{const s=add(S,V(o,4)),w=add(s,V(-9-o*.3+sw,83));return[s,ik(s,w,44,42,1),w]},N=A(-2),F=A(9);
 return floor()+L('M-164 84L-170 150M-108 84L-102 150',M1,8)+L('M-166 122H-105',M1,6)+foot(-170,-102)+pad(-182,68,94,17)
 +armF(...F,sw)+dumb(F[2],sw)+fist(F[2],sw,1)+shoe(re,176,1)+leg(hip,kr,re,1)+tip(hip,kr,1)+neck(S,h,le*.3,le)+torso(hip,S)+shoe(an,0)+leg(hip,kn,an)
 +pelvis(hip,S)+tip(hip,kn)+hem(hip,kn)+quadri(hip,kn)+head(h,le*.3)+dumb(N[2],sw)+arm(...N,sw)}},
bench:{ecc:1,nom:'Développé couché barre',vb:'-168 -146 340 319',mus:'Pectoraux',a:1.4,b:1.1,d(k){
 const hip=V(46,68),S=V(-34,68),s=V(-34,63),an=V(108,131),kn=ik(hip,an,78,75,-1),a2=V(95,131),k2=ik(hip,a2,78,75,-1),h=V(-81,66),w=mv(V(-36,-22),V(-20,33),k);
 const l1=mix(44,27,Math.sin(k*1.571)),l2=mix(42,44,k),e=ik(s,w,l1,l2,1),o=V(-15,-5);
 return floor(2,158)+L('M-60 150V-34',M1,10)+L('M-62 146V-32',HI,1.6)+L('M-60 -14H-44V-22',M1,6)+L('M-78 150H-34',M1,8)+barre(w,25)
 +armF(add(s,o),add(e,o),add(w,o),0)+L('M-82 96V150M58 96V150',M1,8)+L('M-82 128H58',M1,6)+foot(-82,58)+pad(-112,89,184)
 +shoe(a2,0,1)+leg(hip,k2,a2,1)+tip(hip,k2,1)+neck(S,h,-88,-90)+torso(hip,S)+chest(hip,S)+shoe(an,0)+leg(hip,kn,an)+pelvis(hip,S)+tip(hip,kn)+hem(hip,kn)+head(h,-86)+barreV(w)+arm(s,e,w,0)+barreD(w,25)}},
curlez:{nom:'Curl barre EZ',mus:'Biceps',a:1.1,b:1.4,d(k,v){
 const hip=V(-4,-20),le=mix(2,-2,k),S=add(hip,dir(le),80),s=add(S,V(-1,5)),e=add(s,dir(mix(178,172,k)),45),fa=mix(172,38,k),w=add(e,dir(fa),42),h=headAt(S,le+2,le*.5+2);
 const an=V(2,131),kn=ik(hip,an,78,75,-1),a2=V(-18,131),k2=ik(hip,a2,78,75,-1),o=V(-14,-4),r=mix(0,-128,k);
 return floor(4,120)+barre(w,24,1)+armF(add(s,o),add(e,o),add(w,o),r)+shoe(a2,0,1)+leg(hip,k2,a2,1)+tip(hip,k2,1)+neck(S,h,le*.5+2,le)+torso(hip,S)+shoe(an,0)+leg(hip,kn,an)+pelvis(hip,S)+tip(hip,kn)+hem(hip,kn)+head(h,le*.5+2)+barreV(w)
 +arm(s,e,w,r,biceps(s,e,k))+barreD(w,24)}},
tirage:{qui:'femme2',nom:'Tirage vertical',mus:'Grand dorsal',a:1.1,b:1.4,d(k,v){
 const hip=V(-38,66),le=mix(-3,-15,k),S=add(hip,dir(le),80),s=add(S,V(0,4)),w=mv(V(-8,-97),V(-25,-16),k),l=mix(1,.86,k),e=ik(s,w,44*l,42*l,1),h=headAt(S,le*.4,le*.5-3*Math.sin(k*3.14));
 const an=V(50,131),kn=ik(hip,an,78,75,-1),a2=V(34,131),k2=ik(hip,a2,78,75,-1),o=V(-15,-5);
 return floor(0,176)+L('M150 150V-168H-8',M1,10)+L('M96 150H172',M1,8)+stack(128,62,8,k,52)+Li(V(128,58-k*52),V(128,-160),M2,2.4)+pulley(128,-162)+pulley(-8,-162)+Li(V(-8,-154),add(w,V(-7,-5)),M2,2.4)+C(add(w,V(-7,-4)),4.5,M1)+tringle(w,0)
 +armF(add(s,o),add(e,o),add(w,o),180)+L('M-36 96V150M-62 150H-10',M1,8)+foot(-60,-12)+pad(-68,88,62,14)+shoe(a2,0,1)+leg(hip,k2,a2,1)+tip(hip,k2,1)+neck(S,h,le*.5,le)+torso(hip,S)
 +dorsal(hip,S)
 +shoe(an,0)+leg(hip,kn,an)+pelvis(hip,S)+tip(hip,kn)+hem(hip,kn)+L('M150 34H36',M1,7)+pad(12,27,40)+tringle(w,1)+arm(s,e,w,180)+head(h,le*.5-3*Math.sin(k*3.14))}},
mchest:{nom:'Chest press assis (machine)',mus:'Pectoraux',a:1.1,b:1.4,d(k,v){
 const hip=V(-44,66),le=-6,S=add(hip,dir(le),80),s=add(S,V(-6,6)),pv=V(20,-150),an0=mix(4,-18,k),an1=180+an0,B=add(pv,dir(an1),150),w=add(B,dir(an1+90),36),l=mix(.92,1,k),e=ik(s,w,44*l,42*l,1),h=headAt(S,0,0);
 const an=V(44,131),kn=ik(hip,an,78,75,-1),a2=V(58,131),k2=ik(hip,a2,78,75,-1),o=V(7,-3);
 return floor(-10,176)+stack(-150,62,8,k,46)+Li(V(-150,58-k*46),V(-150,-160),M2,2.4)+L('M-176 150V-160H20V-150',M1,10)+L('M-184 150H-60',M1,8)+pulley(-150,-160)
 +L('M-92 150L-84 -40',M1,9)+L(`M${q(add(pv,V(4,-1)))}L${q(add(B,V(4,-1)))}L${q(add(w,o))}`,M1,7)+Li(add(add(w,o),V(0,-16)),add(add(w,o),V(0,16)),'var(--metal3)',8)+armF(add(s,o),add(e,o),add(w,o),90)+L('M-44 100V150M-92 128H-44',M1,8)+foot(-92,-44)+pad(-76,88,72,14)+`<g transform="rotate(${le} -70 66)">${R(-84,-58,15,140,7,M2)}${R(-81.5,-54,4,132,2,HI)}</g>`
 +shoe(a2,0,1)+leg(hip,k2,a2,1)+tip(hip,k2,1)+neck(S,h,0,le)+torso(hip,S)+chest(hip,S)+shoe(an,0)+leg(hip,kn,an)+pelvis(hip,S)+tip(hip,kn)+hem(hip,kn)+head(h,0)
 +L(`M${q(pv)}L${q(B)}L${q(w)}`,M1,8)+pulley(20,-150)+Li(add(w,V(0,-17)),add(w,V(0,17)),'var(--metal3)',8)+arm(s,e,w,90)}}
};
// ---- rythme : aller, court arrêt, retour, repos ----
const ease=x=>x*x*x*(x*(6*x-15)+10);
const cycle=e=>e.cy?e.a:e.a+.2+e.b+.55; // cy : mouvement continu (marche, vélo...), k tourne de 0 à 1 et recommence
const pos=(e,t)=>{const T=cycle(e);t=((t%T)+T)%T;return e.cy?t/T:t<e.a?ease(t/e.a):t<e.a+.2?1:t<e.a+.2+e.b?1-ease((t-e.a-.2)/e.b):0};
// l'effort se lit sur le visage pendant la phase dure du mouvement ; les yeux clignent de temps en temps
const pose=(id,k,v=0,ef=0,cl=0)=>{const e=EX[id];H={...LOOK[e.qui||'homme'],ef,cl,v};NOW=id;return defs+e.d(k,v)};
const drawAt=(id,t)=>{const e=EX[id],k=pos(e,t),v=e.cy?0:(pos(e,t-.02)-pos(e,t-.1))*2.5,d=e.cy?0:(pos(e,t+.15)-pos(e,t-.15))*(e.ecc?-1:1);return pose(id,k,v,Math.max(0,Math.min(1,d*2.6)),(t+id.length)%4.3<.13?1:0)};
// cadre par défaut ; un exercice peut avoir le sien (vb)
const VB='-200 -190 400 375';
