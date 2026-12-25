// ---- outils communs aux exercices de la bibliothèque : charges, postures toutes faites ----
const O=V(-15,-5),GV='-215 -235 430 403',LV='-205 -205 410 384',BAS='-200 -130 400 375';
const app=(f,y)=>typeof f=='function'?f(y):f||'';
// réunit une posture et du matériel : les couches b0 à b3, jb et tor s'additionnent
const plus=(c,...l)=>{const r={...c};for(const x of l)for(const k in x)if(/^(b[0-3]|jb|tor)$/.test(k)&&r[k]!=null){const a=r[k],b=x[k];r[k]=y=>app(a,y)+app(b,y)}else r[k]=x[k];return r};
const pr=(...l)=>prof(plus(...l)),fa=(...l)=>av(plus(...l));
let RG=0;
const lot=(gr,o)=>{for(const id in o){const e=o[id];RG++;e.gr=gr;e.neuf=1;if(!e.qui&&RG%3==1)e.qui=RG%6==1?'femme':'femme2';if(e.cy)e.b=1;if(!e.a){e.a=e.ecc?1.4:1.1;e.b=e.ecc?1.1:1.4}}Object.assign(EX,o)};
const ang=(a,b)=>Math.atan2(b.x-a.x,a.y-b.y)/rad,lim=(x,a=0,b=1)=>Math.max(a,Math.min(b,x));
// charges
const kb=(w,r=0,z=1)=>`<g transform="translate(${q(w)}) rotate(${f(r)}) scale(${z})">${L('M-9 15C-15 -4 -9 -5 0 -5C9 -5 15 -4 9 15',M1,6)}${C(V(0,25),16,M1)}${C(V(-5,20),5,HI)}${L('M-9 37H9','var(--metal3)',4)}</g>`;
const plaque=(w,r=20)=>C(w,r,'var(--metal3)')+C(w,r-3,M1)+C(w,r*.45,M2)+C(w,r*.18,'var(--metal3)');
const EL='#2f9e94',elast=(...p)=>L(T(...p),EL,5)+L(T(...p),'#ffffff40',1.5);
const sangle=(p,w,a=0)=>Li(p,w,'#e0a92e',3.4)+Li(vers(w,a,11),vers(w,a,-11),'var(--metal3)',8);
const rail=(x,y0=-172)=>tube(`M${x} 150V${y0}M${x-28} 150H${x+28}`,7);
const ch={
 h:(w,o=O)=>({b0:haltA(add(w,o))+haltB(add(w,o)),b2:haltA(w),b3:haltB(w)}),h1:w=>({b2:haltA(w),b3:haltB(w)}),
 d:(w,r=0,o=O)=>({b0:dumb(add(w,o),r),b2:dumb(w,r)}),d1:(w,r=0)=>({b2:dumb(w,r)}),
 b:(w,R=25,ez)=>({b0:barre(w,R,ez),b2:barreV(w),b3:barreD(w,R)}),
 s:(w,x,R=25)=>({b0:rail(x)+barre(w,R),b2:barreV(w),b3:barreD(w,R)+pulley(w.x,w.y).replace(/<circle[^>]*>$/,'')}),
 k:(w,r=0,o=O)=>({b0:kb(add(w,o),r),b2:kb(w,r)}),k1:(w,r=0)=>({b2:kb(w,r)}),
 p:(w,R)=>({b2:plaque(w,R)}),
 e:(w,p,o=O)=>({b0:elast(add(p,o),add(w,o)),b2:elast(p,w)}),
 t:(w,p)=>({b0:sangle(add(p,O),add(w,O)),b2:sangle(p,w)}),
 c:(w,p)=>{const t=tige(w);return{b0:t[0],b2:cable(w,p)+t[1]}},
 co:(w,p)=>({b2:cable(vers(w,cible(p,w),14),p)+corde(w,cible(p,w)+180)}),
 po:(w,p)=>({b2:cable(w,p)+Li(vers(w,ang(w,p)+90,9),vers(w,ang(w,p)-90,9),'var(--metal3)',7)}),
};
// barre et haltères vus de face
const barreF=(y,x=0,R=27,l=112)=>tube(`M${x-l-12} ${f(y)}H${x+l+12}`,6)+deux(g=>R_(x+g*l,y,R)+R_(x+g*(l-10),y,R*.8));
const R_=(x,y,r)=>R(x-5,y-r,10,r*2,4,M1)+R(x-2.5,y-r+3,2.4,r*2-6,1.2,HI);
const sy=p=>[V(-p.x,p.y),p];
const sol=(x=0,w=176)=>floor(x,w),tapis=(x=-150,w=300)=>R(x,151,w,6,3,'#c4552f');
// allongé : le = inclinaison (-90 à plat, -60 incliné, -108 décliné), sol = par terre ; charge(w,k)
const lit=(c,k)=>{const le=c.le??-90,plat=le==-90,hip=c.hip||(c.sol?V(46,130):plat?V(46,68):le<-90?V(44,46):V(32,62)),S=vers(hip,le,80),s=add(S,V(0,plat?-5:-3)),w=c.w?c.w(s,k):add(s,mv(c.p0||V(-4,-84),c.p1||V(16,-31),k)),b=frame(hip,S),j=b.at(.8,34);
 return pr({hip,le,s,w,o:c.o||O,e:c.e?c.e(s,w,k):ik(s,w,mix(44,29,Math.sin(k*1.571)),mix(42,44,k),1),an:V(hip.x+62,131),a2:V(hip.x+49,131),h:vers(S,le,47),hr:le+4,r:c.r?c.r(k):0,tor:c.tor?c.tor(hip,S):chest(hip,S),
  b0:floor(2,158)+(c.fond||''),b1:c.sol?tapis(-120,270):plat?tube('M-82 96V150M58 96V150M-82 128H58',8)+foot(-82,58)+pad(-112,89,184):tube(`M${q(j)}L${f(j.x)} 150M${hip.x+16} ${hip.y+36}V150M${f(j.x-14)} 150H${hip.x+30}`,8)+foot(j.x-10,hip.x+26)+pad(hip.x-14,hip.y+22,58,14)+coussin(b.at(.02,29),b.at(1.6,29)),
  ...c.br?{br:x=>c.br(x.s,x.e,k)}:{}},c.un?{w2:V(hip.x-14,hip.y-26),e2:V(hip.x-46,hip.y-34)}:{},c.ch(w,k))};
// pompes : pieds en an (ou genoux posés), mains en w
const pompe=(c,k)=>{const w=c.w||V(82,138),d=mix(c.d0||85,c.d1||33,k),g=c.genoux,an0=c.an||V(-150,118),kn=g?V(-76,136):0,p=g?kn:an0,S=ik(p,w,g?158:233,d,-1),le=ang(p,S),hip=vers(p,le,g?78:153),kk=g?kn:vers(p,le,75),an=g?V(-140,104):an0;
 return pr({hip,S,le,an,kn:kk,a2:add(an,V(-8,0)),k2:add(kk,V(-6,-1)),w,fr:c.fr??(g?120:72),o:V(-12,-4),hr:le-28,ha:le-8,tor:(c.tor||chest)(hip,S),b0:floor(c.fx||-25,160)},c.x?c.x({hip,S,b:frame(hip,S),w,an}):{},c.br?{br:x=>c.br(x.s,x.e)}:{})};
// debout de profil, un pied devant ; w par rapport à l'épaule
const fente=(c,k)=>{const hip=c.hip||V(-30,-16),le=c.le??8,S=vers(hip,le,80),s=add(S,V(0,4)),w=c.w?c.w(s,k):add(s,mv(c.p0,c.p1,k));return pr({hip,le,s,w,an:V(6,131),a2:V(-62,128),f2:12,r:90,hr:c.hr??2,l:mix(c.l0||.95,1,k),tor:(c.tor||chest)(hip,S),...c.e?{e:c.e(s,w,k)}:{},...c.p||{}},c.ch(w,k,s))};
// assis ou debout de face
const pose1=(c)=>{const x=c.x||0,dy=c.dy||0;return c.as?{...AS(x)}:{...deb(x),k:sy(V(14,56+dy*.5)).map(p=>add(p,V(x,0))),Hp:V(x,-18+dy),S:V(x,-98+dy)}};
const epA=(c,g=1)=>V((c.x||0)+g*SW(),(c.as?-16:-98+(c.dy||0))+6.4);
// de face, bras symétriques : e, w = coude et main de droite (x compté depuis le milieu)
const sym2=(c,e,w,...l)=>{const m=p=>V((c.x||0)-(p.x-(c.x||0)),p.y);return fa({...pose1(c),E:[m(e),e],W:[m(w),w],libre:1,b0:floor(0,c.as?130:120)+(c.as?dossierA():''),...c.as?{b1:siegeA()}:{},...c.p||{}},...l)};
const halA=(w,r=0)=>dumb(w,r);
// développé au-dessus de la tête, de face
const devA=(c,k,q0)=>{const y0=c.as?-16:-98+(c.dy||0),x0=c.w0||74,x1=c.w1||45,y=y0+mix(c.h0??-30,c.h1??-76,k),x=mix(x0,x1,k),e=V(mix(c.e0||76,c.e1||57,k),y0+mix(c.f0??12,c.f1??-33,k));return sym2({...c,p:{br:(s,e)=>deltA(s,e),...c.p||{}}},e,V(x,y),q0?q0(V(x,y),y):{b2:deux(g=>halA(V(g*x,y)))})};
// élévation : bras presque tendu, angle a depuis le haut (180 = le long du corps)
const leve=(c,a,...l)=>{const s=epA(c),e=vers(s,a,44),w=vers(e,a+(c.pli??-8),41);return sym2({...c,p:{r:[180-a,a-180],br:(s,e)=>deltA(s,e),...c.p||{}}},e,w,...l.map(z=>typeof z=='function'?z(e,w):z))};
// un seul bras (à droite de l'écran), l'autre le long du corps ou sur la hanche
const un=(c,e,w,...l)=>{const x=c.x||0,y=c.as?-16:-98;return fa({...pose1(c),E:[V(x-SW()-20,y+30),e],W:[V(x-SW()+6,y+60),w],r:[-60,c.r||0],libre:1,br:(s,e,i)=>i?deltA(s,e):'',b0:floor(x,120)+(c.as?dossierA(x):''),...c.as?{b1:siegeA(x)}:{},...c.p||{}},...l)};
const mainsH=w=>({b0:haltA(w,.5)+haltA(V(-w.x,w.y),.5),b3:haltB(w,.35)+haltB(V(-w.x,w.y),.35)});
// buste penché de profil
const penche=(c,k)=>{const hip=c.hip||V(-46,4),le=c.le??62,S=vers(hip,le,80),s=add(S,V(0,4)),w=c.w(s,k);return pr({hip,le,s,w,o:V(-13,-4),an:V(-6,131),a2:V(-24,131),hr:18,ha:le-12,b0:floor(0,140),tor:(c.tor||dorsal)(hip,S),...c.e?{e:c.e(s,w,k)}:{},...c.p||{}},c.ch(w,k,s))};
// coude fixe, l'avant-bras tourne : ae = angle du bras, f0 à f1 = angles de l'avant-bras
const avb=(c,k,...l)=>{const hip=c.hip||V(-14,-20),le=c.le??3,S=vers(hip,le,80),s=add(S,c.ds||V(0,4)),e=vers(s,typeof c.ae=='number'?c.ae:mix(c.ae[0],c.ae[1],k),44),fv=mix(c.f0,c.f1,k),w=vers(e,fv,42);return pr({hip,le,s,e,w,an:V(-2,131),a2:V(-22,131),o:V(-12,-4),hr:le*.5,r:c.r?c.r(fv):fv,b0:floor(0,c.fl||130),br:c.bi?biceps(s,e,k):triceps(s,e),...c.p||{}},...l.map(z=>typeof z=='function'?z(w,e,fv,s,S):z))};
// vu du dessus, allongé sur un banc
const dessus=(c,e,w,...l)=>sym2({...c,as:1,p:{b0:R(-41,-84,82,184,16,M2)+R(-34,-78,68,12,6,HI)+tube('M-44 -50H44M-44 74H44',8),b1:'',k:sy(V(29,96)),a:sy(V(31,132)),r:[90,-90],...c.p||{}}},e,w,...l);
const mur=(x,l=14)=>R(x,-240,l,392,4,M2)+R(x+3,-236,3,384,1.5,HI);
// poses clés : interpole points et nombres d'une pose à la suivante, puis dessine de profil
const cles=(k,P)=>{const n=P.length-1,i=Math.min(n-1,Math.floor(k*n)),t=ease(lim(k*n-i)),a=P[i],b=P[i+1],r={};for(const x in P[0]){const u=a[x],v=b[x];r[x]=typeof u=='number'?mix(u,v,t):mv(u,v,t)}return r};
const film=(k,P,c,...l)=>{const p=cles(k,P),le=ang(p.hip,p.S);return pr({b0:floor(0,170),r:0,...p,le,ha:p.ha??le,hr:p.hr??le*.6,s:add(p.S,V(0,4)),...c},...l.map(z=>typeof z=='function'?z(p):z))};
const b1=(h,S)=>frame(h,S).at(.92,SW());
// élévation frontale, bras tendus
const frontal1=(k,cg,o)=>{const hip=V(-10,-20),le=mix(2,-3,k),S=vers(hip,le,80),s=add(S,V(0,4)),a=mix(172,86,k),w=vers(s,a,84);return pr({hip,le,s,w,an:V(-4,131),a2:V(-24,131),r:a,hr:2,o:o||V(-14,-4),b0:floor(0,130),br:x=>delto(x.s,x.e)},cg(w))};
// tirage menton, de face
const menton=(k,cg)=>{const e=mv(V(48,-50),V(82,-108),k),w=mv(V(18,-6),V(18,-76),k);return sym2({p:{br:(s,e)=>deltA(s,e)}},e,w,cg(w))};
// rotation de l'épaule, coude au corps, de face
const rotE=(k,g,cg)=>{const e=V(SW()+5,-48),w=add(mv(V(4,-46),V(e.x+40,-51),k),V(0,16*Math.sin(k*Math.PI)));return un({r:mix(-80,80,k)},e,w,cg(w,e))};
// oiseau buste penché, de profil : le bras proche part vers l'arrière, l'autre vers l'avant
const oisP=(k,cg,p={})=>{const w0=(s,g)=>{const e=vers(s,mix(180,180+g*78,k),mix(44,34,k));return[e,vers(e,mix(178,180+g*70,k),mix(42,34,k))]};return penche({le:66,w:s=>w0(s,1)[1],e:s=>w0(s,1)[0],tor:()=>'',ch:(w,k,s)=>{const f2=w0(add(s,V(-8,-4)),-1);return plus({w2:f2[1],e2:f2[0],br:x=>delto(x.s,x.e),b0:haltA(f2[1])+haltB(f2[1])},cg(w,f2[1]),p)}},k)};
// allongé sur le côté, face à nous ; a = angle du bras du dessus
const coteS=(k,a,cg,rot)=>{const S=V(-62,112),Hp=V(18,122),b=frame(Hp,S),hi=b.at(.92,-SW()),e=rot?add(hi,V(42,2)):vers(hi,a,44),w=vers(e,a-(rot?0:4),rot?40:41);return fa({S,Hp,k:[V(92,128),V(90,114)],a:[V(162,140),V(162,124)],fr:[-72,-72],E:[V(-100,142),e],W:[V(-134,132),w],r:[60,a],libre:1,h:V(-108,110),hr:-80,br:(s,e,i)=>i?deltA(s,e):'',b0:floor(20,172)+tapis(-150,310)},cg(e,w))};
// en équilibre, tête en bas, pieds au mur
const envers=(k,d)=>{const w=V(4,140),d1=mix(84,64,k),S=add(w,V(-6,-d1)),hip=add(S,V(6,-80)),kn=vers(hip,6,78),an=vers(kn,8,75);return pr({hip,S,le:ang(hip,S),kn,an,k2:add(kn,V(4,2)),a2:add(an,V(5,3)),w,s:add(S,V(0,2)),aj:1,r:0,fr:176,o:V(9,-3),h:add(S,V(-6,46)),hr:186,b0:floor(0,150)+mur(42),br:x=>delto(x.s,x.e)})};
const turc=k=>film(k,[
 {hip:V(34,128),S:V(-46,130),an:V(98,131),a2:V(182,136),w:V(-46,50),w2:V(-100,140),ha:-90,hr:-84},
 {hip:V(26,126),S:V(-26,65),an:V(92,131),a2:V(174,136),w:V(-22,-16),w2:V(-74,138),ha:-36,hr:-26},
 {hip:V(-6,54),S:V(-8,-26),an:V(58,131),a2:V(-74,137),w:V(-4,-106),w2:V(-28,48),ha:0,hr:0},
 {hip:V(0,-20),S:V(0,-100),an:V(6,131),a2:V(-16,131),w:V(4,-179),w2:V(-20,-22),ha:2,hr:0}],{br:x=>delto(x.s,x.e)},p=>({b2:kb(p.w,150)}));
// ---- dos et bras ----
const basket=(p,y=0)=>add(p,V(0,y));
const portique=tube('M-160 154V-166H160V154M-190 154H-130M130 154H190',9)+L('M-150 -166H150','var(--metal3)',8);
// tractions vues de dos : g = écart des mains, corps de y0 à y1
const tracD=(c,k)=>{const y=mix(c.y0??-86,c.y1??-126,k),g=c.g||67,sw=SW(),s=V(sw,y+6.4),w=V(g,-160),e=mv(ik(s,w,44,42,g>80?1:.6),V(c.ex||g+12,mix(-119,-116,k)),lim(k*1.2)),j=c.pl;
 return fa({...AS(),assis:0,dos:1,Hp:V(0,y+80),S:V(0,y),k:j?sy(V(13,y+140)):sy(V(13,y+154)),a:j?sy(V(12,y+176)):sy(V(11,y+206)),E:sy(e),W:sy(w),libre:1,tor:x=>dosA(x.b),b0:floor(0,170)+portique},c.x?c.x(y,k):{})};
// tirage vertical assis, face à la tour
const tirV=(c,k)=>{const hip=V(-38,66),le=mix(-3,-15,k),S=vers(hip,le,80),s=add(S,V(0,4)),w=mv(c.w0||V(5,-80),c.w1||V(-16,-6),k),x=c.px??-2;return pr({hip,le,s,w,l:mix(1,.9,k),r:c.r??90,o:c.o||V(-4,-3),an:V(50,131),a2:V(34,131),hr:le*.5-3*Math.sin(k*3.14),ha:le*.4,tor:dorsal(hip,S),b0:floor(0,176)+tube(`M150 150V-168H${x}M96 150H172`,9)+stack(128,62,8,k,52)+cable(V(128,58-k*52),V(128,-160))+pulley(128,-162)+pulley(x,-162),b1:siege(-68,88,62),jb:tube('M150 34H36',7)+pad(12,27,40)},c.ch(w,V(x,-154)))};
// rowing machine, poitrine appuyée ; mains de p0 à p1 (depuis l'épaule)
const rowM=(c,k)=>{const hip=V(-52,66),le=9,S=vers(hip,le,80),s=add(S,V(0,4)),b=frame(hip,S),A=arc(add(s,c.p0),add(s,c.p1),c.d),w=A.at(k),o=V(9,-4),lev=o=>tube(T(add(A.pv,o),add(w,o)),8),P0=A.pv,haut=P0.y<-40,dq=mv(P0,w,.36);
 return pr({hip,le,s,w,o,l:mix(1,.95,k),an:V(34,131),a2:V(48,131),r:90,hr:4,ha:6,tor:(c.tor||dorsal)(hip,S),b0:floor(0,176)+(c.disque?tube(haut?`M-10 150H150M136 150V${f(P0.y)}H${f(P0.x)}`:`M-10 150H140M${q(P0)}L${f(P0.x+8)} 150`,9)+disc(dq,27):stack(156,62,8,k,44)+cable(V(156,58-k*44),V(156,-160))+tube('M182 150V-166H134M-10 150H190',9)+pulley(156,-166)+(haut?tube(`M134 -166V${f(P0.y)}H${f(P0.x)}`,8):''))+lev(o)+poignee(add(w,o),c.pa||0),
 b1:tube(`M44 150V${f(b.at(.72,-40).y)}H${f(b.at(.72,-34).x)}`,8)+siege(-90,88,70),b2:coussin(b.at(.5,-29),b.at(.98,-30),13)+lev(V(0,0))+pulley(P0.x,P0.y)+(c.disque?disc(dq,27):'')+poignee(w,c.pa||0)})};
// rowing assis à la poulie basse
const rowA=(c,k)=>{const hip=V(-72,72),le=mix(16,-5,k),S=vers(hip,le,80),s=add(S,V(0,4)),w=mv(c.w0||V(32,26),c.w1||V(-34,42),k),p=V(118,34);return pr({hip,le,s,w,l:mix(1,.95,k),r:90,o:V(5,-3),an:V(66,96),a2:V(74,93),fr:-68,tor:dorsal(hip,S),hr:le*.3,b0:floor(0,176)+tour(k,46,34),b1:tube('M-86 104V150M10 104V150M-110 150H90M10 128H96L84 74',8)+pad(-112,94,140,14)},c.ch(w,p))};
// corps allongé sur le dos sous une barre ou des sangles
const rowI=(c,k)=>{const an=V(132,126),w=c.w||V(-58,16),S=ik(an,w,233,mix(85,c.d1||38,k),1),le=ang(an,S),hip=vers(an,le,153),kn=vers(an,le,75),h=vers(S,le+4,47);return pr({hip,S,le,an,kn,a2:add(an,V(8,-2)),k2:add(kn,V(4,-5)),w,s:add(S,V(0,-3)),aj:1,r:0,fr:-66,h,hr:le+8,tor:(c.tor||dorsal)(hip,S),b0:floor(0,176),...c.p||{}},c.ch(w,k))};
// soulevé de terre et variantes : bas et haut
const sdt=(c,k)=>{const hip=mv(c.h0||V(-52,46),c.h1||V(-6,-20),k),le=mix(c.l0??74,c.l1??-2,k),S=vers(hip,le,80),s=add(S,V(0,4)),w=add(s,mv(c.p0||V(2,83),c.p1||V(9,84),k)),bas=c.bas||0;return pr({hip,le,s,w,an:V(-4,131-bas),a2:V(-20,131-bas),o:V(-13,-4),hr:le*.32,ha:le*.8,b0:floor(0,150)+(bas?R(-54,151-bas,96,bas+2,4,M2):''),tor:(c.tor||lombes)(hip,S),jb:c.fe?x=>fesse(hip,S,x.kn):'',...c.p||{}},c.ch(w,k))};
// un pas sur place : les jambes s'échangent entre k = 0 et k = 1
const pas=(k,a=34,h=10,y=131)=>{const u=Math.sin(k*Math.PI)*h;return{an:V(mix(a,-a,k),y),a2:V(mix(-a,a,k),y-u),fr:mix(-6,16,k),f2:mix(16,-6,k)}};
const marche=(k,c,cg)=>{const hip=V(-4,-18-2.5*Math.sin(k*Math.PI)),le=c.le??1,S=vers(hip,le,80),s=add(S,V(0,4)),w=c.w?c.w(s,k):add(s,V(mix(-4,5,k),84));return pr({hip,le,s,w,...pas(k,c.pas),o:V(-10,-4),hr:0,b0:floor(0,150),...c.p||{}},cg(w,s))};
const avantbras=(e,w)=>bande(frame(e,w),[[.02,-9],[.2,-13],[.45,-13],[.75,-9],[.78,6],[.5,11],[.2,12],[.02,8]],[[[.12,-3],[.3,-3],[.5,-2],[.7,-1]]],[[.16,5],[.3,6.5],[.44,6],[.58,5]],limb(e,w,9.5*H.g,7*H.g,2.5,1.5),H.g);
// curl au pupitre
const pup=(c,k,cg)=>{const hip=V(-54,66),le=12,S=vers(hip,le,80),s=add(S,V(4,6)),e=vers(s,132,45),fa=mix(118,-6,k),w=vers(e,fa,42),b0=vers(add(s,V(2,20)),132,6),b1=vers(add(s,V(2,20)),132,60);return pr({hip,le,s,e,w,o:V(-10,-4),an:V(36,131),a2:V(50,131),hr:10,r:mix(-60,-184,k),br:biceps(s,e,k),b0:floor(0,176),b1:siege(-90,88,70)+tube(T(V(b1.x-14,b1.y),V(b1.x-10,150))+`M${f(b1.x-44)} 150H${f(b1.x+24)}`,9)+coussin(b0,b1,16)},cg(w,e,fa))};
// à genoux
const genou=(c,k)=>{const kn=V(6,134),an=V(-68,136),hip=vers(kn,c.hk??-4,78),le=c.le??4,S=vers(hip,le,80),s=add(S,V(0,4)),w=c.w(s,k);return pr({hip,le,s,w,kn,an,k2:add(kn,V(-8,-1)),a2:add(an,V(-8,-1)),fr:174,o:V(-10,-4),hr:c.hr??2,tor:(c.tor||dorsal)(hip,S),b0:floor(0,170),...c.e?{e:c.e(s,w,k)}:{},...c.p||{}},c.ch(w,k,s))};
// ventre sur un banc incliné
const ventre=(c,k)=>{const hip=V(-34,68),le=c.le??44,S=vers(hip,le,80),s=add(S,V(0,4)),w=c.w(s,k),b=frame(hip,S);return pr({hip,le,s,w,an:V(-84,128),a2:V(-98,128),kj:-1,hr:20,ha:le-10,o:V(-8,-5),tor:(c.tor||dorsal)(hip,S),b0:floor(0,150)+tube(`M${q(b.at(.4,-42))}L60 150M${q(b.at(.4,-42))}L-20 150M-50 150H90`,8),b1:coussin(b.at(-.05,-30),b.at(.95,-32),15),...c.e?{e:c.e(s,w,k)}:{},...c.p||{}},c.ch(w,k))};
// ---- jambes ----
const Q=x=>quadri(x.hip,x.kn),IS=x=>ischio(x.hip,x.kn),FE=x=>fesse(x.hip,x.S,x.kn),MO=x=>mollet(x.kn,x.an);
const caisse=(x,y,w)=>R(x,y,w,154-y,4,M2)+R(x+4,y+3,w-8,3,1.5,HI);
const semelle=(p,r,x=11,y=21)=>add(p,V(x*Math.cos(r*rad)-y*Math.sin(r*rad),x*Math.sin(r*rad)+y*Math.cos(r*rad)));
// position des mains et de la charge selon la prise
const prise={
 dos:(S,le)=>{const w=vers(S,le-84,17);return{w,e:vers(add(S,V(0,4)),le+196,34),r:0}},
 avant:(S,le)=>{const w=vers(S,le+82,23),s=add(S,V(0,4));return{w,e:vers(s,le+104,42),r:-90}},
 torse:(S,le)=>{const w=vers(vers(S,le+90,33),le+180,14);return{w,e:vers(add(S,V(0,4)),le+158,42),r:0}},
 bas:(S,le)=>({w:add(S,V(1,87)),r:0}),haut:(S,le)=>({w:vers(add(S,V(0,4)),4,83),r:180}),
 loin:(S,le)=>({w:add(S,V(72,20)),r:90}),hanche:(S,le)=>({w:add(S,V(18,64)),e:add(S,V(-16,44)),r:60})};
// squat de profil : X = aplomb des épaules
const sq=(c,k)=>{const le=mix(c.l0??2,c.l1??36,k),y=mix(-19,c.y1??60,k),hip=V((c.X??2)-80*Math.sin(le*rad),y),S=vers(hip,le,80),p=typeof c.pr=='function'?c.pr(S,le,k):prise[c.pr||'dos'](S,le),dy=c.dy||0;return pr({hip:add(hip,V(0,-dy)),le,S:add(S,V(0,-dy)),s:add(S,V(0,4-dy)),w:add(p.w,V(0,-dy)),...p.e?{e:add(p.e,V(0,-dy))}:{},r:p.r,an:V(c.ax??0,131-dy),a2:V((c.ax??0)-17,131-dy),fr:c.fr||0,o:c.o||V(-13,-4),hr:le*.12,ha:le*.7,jb:c.jb||Q,b0:floor(0,150)+(dy?caisse(-46,151-dy,96):''),...c.p||{}},c.ch?c.ch(add(p.w,V(0,-dy)),k,add(hip,V(0,-dy)),add(S,V(0,-dy)),le,p):{})};
// fente ou split squat : jambes écartées, le bassin descend
const fe=(c,k)=>{const y=mix(c.y0??0,c.y1??62,k),le=mix(3,c.le??9,k),X=c.X??-4,hip=V(X-80*Math.sin(le*rad),y),S=vers(hip,le,80),p=prise[c.pr||'bas'](S,le),banc=c.banc;return pr({hip,le,S,w:p.w,...p.e?{e:p.e}:{},r:p.r,an:V(c.ax??52,131),a2:banc?V(-100,64):V(-74,mix(120,112,k)),f2:banc?176:mix(38,62,k),o:c.o||V(-12,-4),hr:le*.3,jb:Q,b0:floor(-8,165)+(banc?L('M-170 84L-176 150M-114 84L-108 150',M1,8)+foot(-176,-108)+pad(-188,68,94,17):''),...c.p||{}},c.ch?c.ch(p.w,k,hip,S):{})};
// un pas en avant (av) ou en arrière depuis la position debout
const pasF=(c,k)=>{const u=ease(k),h=Math.sin(u*Math.PI)*16,av=c.av,X=av?mix(-34,-2,u):mix(14,0,u),le=mix(2,8,u),hip=V(X-80*Math.sin(le*rad),mix(-19,60,u)),S=vers(hip,le,80),p=prise[c.pr||'bas'](S,le);return pr({hip,le,S,w:p.w,...p.e?{e:p.e}:{},r:p.r,an:av?V(mix(-32,54,u),131-h):V(22,131)&&V(mix(16,50,0)+30*u*0+16,131),a2:av?V(-48-u*10,mix(131,118,u)):V(mix(0,-78,u),mix(131,114,u)-h),f2:av?mix(0,46,u):mix(0,58,u),o:V(-12,-4),hr:le*.3,jb:Q,b0:floor(-8,165),...c.p||{}},c.ch?c.ch(p.w,k,hip,S):{})};
// fentes alternées : k = 0 une jambe devant, k = 1 l'autre
const alt=(c,k)=>{const z=Math.sin(k*Math.PI),st=z*z,y=mix(60,c.saut?-34:-18,st),dy=c.saut?Math.max(0,st-.62)*42:0,le=6,hip=V(-8,y),S=vers(hip,le,80),p=prise[c.pr||'bas'](S,le),t=ease(k),xa=mix(50,-70,t),xb=mix(-70,50,t),ya=x=>131-lim((-x)/70)*17*(1-st),l1=c.saut?0:z*(t>.0?14:0);return pr({hip,le,S,w:p.w,...p.e?{e:p.e}:{},r:p.r,an:V(xa,ya(xa)-dy),a2:V(xb,ya(xb)-dy-l1),fr:lim(-xa/70)*58,f2:lim(-xb/70)*58,o:V(-12,-4),hr:2,jb:Q,b0:floor(-8,165),...c.p||{}},c.ch?c.ch(p.w,k,hip,S):{})};
// machine à rail incliné (hack squat)
const hackM=(c,k)=>{const le=c.le??-26,an=c.an||V(44,112),fr=c.fr??-18,h1=c.h1||V(-12,64),hip=vers(h1,le,mix(c.L??80,0,k)),S=vers(hip,le,80),b=frame(hip,S),B=frame(h1,vers(h1,le,80)),s=add(S,V(0,4)),w=b.at(1.02,-30),g=c.inv?-1:1,p0=semelle(an,fr,-26),p1=semelle(an,fr,44);return pr({hip,S,le,an,a2:add(an,V(-7,4)),fr,w,r:le,o:V(9,-3),hr:c.hr??le*.3,ha:c.ha??le*.7,jb:Q,b0:floor(0,170)+tube(T(B.at(-.75,46*g),B.at(2.35,46*g)),9)+tube(T(B.at(2.2,46*g),V(B.at(2.2,46*g).x-g*14,150)),8)+tube('M-160 150H140',8)+tube(T(V(p1.x,150),mv(p0,p1,.8)),8)+tube(T(V(p0.x+8,150),mv(p0,p1,.15)),8)+Li(p0,p1,'var(--metal3)',9),
 b1:(c.inv?'':coussin(b.at(-.12,31),b.at(1.12,31)))+tube(T(b.at(.35,g*38),b.at(.35,g*48)),8)+disc(b.at(.55,g*50),27),b2:(c.inv?coussin(b.at(.2,-34),b.at(1.05,-34)):'')+coussin(b.at(1.24,g*22),b.at(1.2,-g*10),13)+tube(T(b.at(1.2,-g*10),b.at(1.02,-34)),6)+poignee(w,le,11),...c.p||{}})};
// presse à 45° : sh décale les pieds sur le plateau, r fait pivoter la cheville
const presse45=(c,k)=>{const hip=V(-52,92),le=-42,S=vers(hip,le,80),s=add(S,V(0,4)),n=dir(47),cc=V(-n.y,n.x),L0=c.L?c.L:mix(145,88,k),d=c.L?mix(-14,24,k):0,sh=c.sh||0,an=add(vers(hip,47,L0),cc,sh),b=frame(hip,S),pd=20*Math.cos(d*rad)+25*Math.sin(d*rad)+1,p=add(vers(hip,47,L0+pd),cc,c.pz||0),at=(t,x)=>add(add(p,n,t),cc,x);
 return pr({hip,le,s,w:V(-48,72),l:.98,an,a2:c.un?V(56,131):add(an,c.large?V(8,-10):V(4,-4)),f2:c.un?0:-133+d,fr:-133+d,hr:-14,ha:-30,o:V(9,-4),jb:c.jb||Q,b0:floor(0,176)+tube(T(vers(add(hip,cc,34),47,70),vers(add(hip,cc,34),47,246)),9)+tube('M-150 150H150M128 150V-20',9),
 b1:tube(`M${q(b.at(1,34))}L-128 150`,8)+tube('M-44 124V150',9)+coussin(add(hip,V(-22,31)),add(hip,V(30,31)))+coussin(b.at(-.05,30),b.at(1.5,30))+tube(T(at(8,0),at(8,30)),8)+Li(at(0,-46),at(0,30),'var(--metal3)',10)+Li(at(-1,-42),at(-1,26),M2,3)+disc(at(26,-10),30),b2:tube('M-50 118V74',6)})};
// jambe (hanche, genou, cheville) debout sur l'autre jambe
const surUn=(c,k)=>{const hip=c.hip||V(-6,-20),le=c.le??3,S=vers(hip,le,80),s=add(S,V(0,4)),kn=vers(hip,mix(c.t0,c.t1,k),78),ta=mix(c.g0,c.g1,k),an=vers(kn,ta,75),w=c.w?c.w(s):add(s,V(56,40));return pr({hip,le,S,s,w,kn,an,a2:c.a2||V(-10,131),fr:ta-180,f2:0,o:V(-8,-4),r:90,hr:le*.3,jb:c.jb||IS,b0:floor(0,150)+(c.barre===0?'':tube(`M${f(w.x+4)} 150V${f(w.y)}M${f(w.x-16)} 150H${f(w.x+24)}`,8)),...c.p||{}},c.ch?c.ch(an,kn,w,k):{})};
// à plat ventre, tête à droite
const ventreP=(c,k)=>{const hip=V(-14,62),le=c.le??84,S=vers(hip,le,80),s=add(S,V(0,4)),kn=vers(hip,272,78),a=mix(270,376,k),an=vers(kn,a,75),t=frame(kn,an);return pr({hip,le,S,s,kn,k2:add(kn,V(-3,-4)),an,a2:add(an,V(-7,-3)),fr:a-180,w:add(s,V(20,58)),r:0,o:V(-10,-4),hr:40,ha:le-22,jb:IS,b0:floor(0,176)},c.ch(an,kn,t,a))};
// charnière de hanche sur une jambe
const uneJ=(c,k)=>{const hip=V(mix(-6,-18,k),mix(-20,-12,k)),le=mix(2,c.l1??80,k),S=vers(hip,le,80),s=add(S,V(0,4)),a=mix(c.bst?196:184,c.bst?200:266,k),w=add(s,V(mix(8,2,k),84)),k2=vers(hip,c.bst?mix(188,186,k):a,78),a2=c.bst?V(-46,124):vers(hip,a,152);return pr({hip,le,S,s,w,an:V(-2,131),a2,...c.bst?{}:{k2},f2:c.bst?34:a-184,o:V(-13,-4),hr:le*.3,ha:le*.8,jb:IS,b0:floor(0,150),...c.p||{}},c.ch(w))};
// pont fessier et hip thrust, tête à gauche
const pont=(c,k)=>{const sol=c.sol,S=sol?V(-70,131):V(-72,54),le=sol?mix(-88,-116,k):mix(-52,-93,k),hip=vers(S,le+180,80),an=V(sol?c.pied||66:60,131),b=frame(hip,S),r=b.at(.04,c.dr||-32),un=c.un,ga=mix(28,un?64:0,k);return pr({hip,S,le,an,a2:un?vers(hip,le+180+mix(-42,-4,k),150):add(an,V(14,0)),...un?{k2:vers(hip,le+180+mix(-42,-4,k),77),f2:-60}:{},s:add(S,V(sol?0:4,sol?-4:0)),w:c.mains?V(S.x+74,146):add(r,V(-16,2)),l:c.mains?.96:.82,h:vers(S,sol?mix(-84,-84,k):mix(-38,-30,k),46),hr:sol?-78:mix(-26,-14,k),o:c.mains?V(4,-5):V(8,-4),jb:FE,b0:floor(0,176)+(sol?tapis(-150,300):tube('M-124 92V150M-70 92V150',8)+foot(-124,-70)),b1:sol?'':pad(-140,78,84,18),...c.p||{}},c.ch?c.ch(r,k,b):{})};
// à quatre pattes
const patte4=(c,k)=>{const hip=V(-48,56),le=c.le??82,S=vers(hip,le,80),s=add(S,V(0,4)),w=V(S.x+4,136),l=c.jambe?c.jambe(hip,k):{};return pr({hip,le,S,s,w,kn:V(-46,134),an:V(-120,137),k2:V(-54,133),a2:V(-128,136),fr:176,f2:176,r:0,o:V(9,-4),hr:le-46,ha:le-14,b0:floor(-20,160)+tapis(-150,270),...l,...c.p||{}},c.ch?c.ch(l,k):{})};
// sumo, de face
const sumo=(c,k)=>{const y=mix(c.y0??-2,-98,k),a=c.a??58,w=c.w||V(9,84),e=c.e||V(33,44);return fa({...deb(),S:V(0,y),Hp:V(0,y+mix(70,80,k)),k:sy(V(mix(a+4,a*.6,k),mix(76,56,k))),a:sy(V(a,131)),fr:[24,-24],E:sy(V(e.x,y+e.y)),W:sy(V(w.x,y+w.y)),libre:1,b0:floor(0,170),b1:''},c.ch?c.ch(y,k):{})};
const intA=(h,k,g)=>mus(pts(frame(h,k),[[.05,-g*4],[.2,-g*15],[.5,-g*15],[.8,-g*9],[.7,-g*1],[.4,g*2],[.15,g*1]]),ln(frame(h,k),[[.2,-g*8],[.36,-g*8.5],[.52,-g*7.5],[.68,-g*5]]),'',limb(h,k,16.8,11.8,2.5,2.5));
const fesA=(h,k,g)=>mus(pts(frame(h,k),[[-.1,g*6],[.05,g*24],[.5,g*26],[.86,g*18],[.9,g*7],[.5,g*2],[.1,-g*1]]),ln(frame(h,k),[[.12,g*9],[.35,g*11],[.6,g*10],[.82,g*8]]),'',limb(h,k,17,11.8,2,2));
// mollets debout sur une marche
const mol=(c,k)=>{const r=mix(-12,30,k),h=c.h??12,Y=152-h,bal=V(-14,Y-11),an=add(bal,V(-Math.cos(r*rad)*24-Math.sin(r*rad)*4,-Math.sin(r*rad)*24-8*Math.cos(r*rad))),le=c.le??2,hip=add(an,c.hh||V(2,-150)),S=vers(hip,le,80),s=add(S,V(0,4)),p=c.w?{w:c.w(s)}:prise[c.pr||'bas'](S,le);return pr({hip,le,S,s,w:p.w,...p.e?{e:p.e}:{},an,...c.un?{a2:add(hip,V(-46,124)),k2:add(hip,V(4,78)),f2:40}:{a2:add(an,V(-7,-1))},fr:r,r:p.r??c.r??0,o:c.o||V(-12,-4),hr:le*.4,ha:le*.7,jb:MO,b0:floor(0,150)+(h?caisse(-36,Y,c.lw||66):''),...c.p||{}},c.ch?c.ch(p.w,k,hip,S,an):{})};
const RD={h0:V(-44,-8),l0:80,p0:V(-2,83),h1:V(-4,-20),l1:1,p1:V(10,83),tor:()=>'',p:{jb:IS}};
const quaA=(h,k)=>mus(pts(frame(h,k),[[.15,0],[.25,13],[.55,14],[.85,9],[.94,0],[.85,-9],[.55,-13],[.25,-12]]),ln(frame(h,k),[[.25,0],[.42,1],[.6,1],[.8,0]]),'',limb(h,k,16.8,11.8,2.5,2.5));
const tibia=(k,a)=>bande(frame(k,a),[[.12,8],[.2,17],[.45,16],[.72,10],[.8,4],[.6,2],[.3,2]],[[[.22,8],[.35,8.5],[.48,7.5],[.62,6]]],null,limb(k,a,13,8,3,3));
// marche ou banc : du sol à debout dessus
const marcheP=(c,k)=>{const t=c.y,ya=t-20,le0=c.le||6,u=ease(k),hip=mv(V(-26,-14),V(34,ya-150),u),le=mix(le0+8,2,k),S=vers(hip,le,80),p=prise[c.pr||'bas'](S,le),z=lim((k-.12)/.88);return pr({hip,le,S,w:p.w,...p.e?{e:p.e}:{},r:p.r,an:V(36,ya),a2:V(mix(-36,20,ease(z)),mix(131,ya,ease(lim(z*1.25)))-Math.sin(z*Math.PI)*10),f2:mix(12,0,k),o:V(-12,-4),hr:le*.3,jb:c.jb||Q,b0:floor(0,165)+caisse(-6,t,100)},c.ch?c.ch(p.w,k):{})};
// buste et jambes de face, une jambe à la poulie : g = -1 écarter, 1 ramener
const jambeF=(k,g)=>{const u=g<0?k:1-k,x=mix(g<0?-4:2,62,u),kn=V(mix(8,42,u),mix(56,54,u)),an=V(x,mix(130,118,u));const G=g;return fa({...deb(),Hp:V(0,-18),S:V(0,-98),k:[V(-13,56),kn],a:[V(-15,131),an],fr:[8,-8-22*u],E:[V(-60,-60),V(52,-52)],W:[V(-92,-44),V(22,-22)],r:[90,60],libre:1,b0:floor(0,120)+tube('M-92 150V-60M-114 150H-70',8)+poulieA(G,128,k,40)+cable(V(G*142,128),V(an.x,an.y-8)),b1:'',b2:(g<0?fesA(V(9.5,-14),kn,1):intA(V(9.5,-14),kn,1))+Li(V(an.x-9,an.y-9),V(an.x+9,an.y-9),'var(--metal3)',7)})};
const colonneD=k=>stack(152,72,7,k,40)+cable(V(152,68-k*40),V(152,-120))+tube('M178 150V-126H134M190 150H20',9)+pulley(152,-126);
const colonne3=k=>stack(-150,62,8,1-k,40)+cable(V(-150,58-(1-k)*40),V(-150,-160))+tube('M-176 150V-166H-74M-184 150H60',9)+pulley(-150,-166);
const nord=(k,x)=>{const kn=V(-50,134),an=V(-124,137),a=mix(3,66,k),hip=vers(kn,a,78),S=vers(kn,a,158),s=add(S,V(0,4)),w=add(s,mv(V(26,36),V(48,46),k));return pr({hip,S,le:a,kn,an,k2:add(kn,V(-7,-1)),a2:add(an,V(-7,-1)),fr:176,s,w,r:-20,o:V(9,-3),hr:a*.3,ha:a*.8,jb:IS,b0:floor(0,176)+tapis(-150,190)+tube('M-134 150V112M-104 150V112',7),b2:coussin(V(-140,116),V(-96,116),12)},x(S))};
// sur le dos, talons sur un support qui roule : le bassin reste haut
const curlS2=(k,x,h)=>{const S=V(-86,128),an=V(mix(126,64,k),130-h-(h?6:0)),hip=V(mix(-10,-10,k),mix(108,h?88:92,k)-(h>40?6:0)),le=ang(hip,S);return pr({hip,S,le,an,a2:add(an,V(6,-4)),fr:mix(-78,-46,k),s:add(S,V(0,-4)),w:V(-12,146),l:.98,h:vers(S,-86,46),hr:-80,o:V(6,-5),jb:IS,b0:floor(0,190)+tapis(-160,240)},x(an,mix(126,64,k)+2))};
const thr=(k,cg)=>film(k,[{hip:V(-44,58),S:V(-14,-16),an:V(0,131),a2:V(-17,131),w:V(12,-18),e:V(28,4)},{hip:V(-4,-19),S:V(-2,-99),an:V(0,131),a2:V(-17,131),w:V(20,-102),e:V(34,-72)},{hip:V(-4,-20),S:V(-2,-100),an:V(0,131),a2:V(-17,131),w:V(4,-179),e:V(8,-138)}],{o:V(-13,-4),jb:Q},p=>cg(p.w));
// machine à fessiers : buste appuyé, une jambe pousse vers l'arrière
const fesM=(k,pl)=>{const hip=V(-10,-6),le=46,S=vers(hip,le,80),s=add(S,V(0,4)),t=mix(pl?120:160,232,k),g=mix(pl?226:196,pl?222:236,k),kn=vers(hip,t,78),an=vers(kn,g,75),b=frame(hip,S),w=add(s,V(34,44)),pv=V(20,-20),rl=vers(an,g+90,-20);return pr({hip,le,S,s,w,kn,an,a2:V(-6,131),fr:g-180,f2:0,r:-20,o:V(8,-4),hr:16,ha:34,jb:FE,b0:floor(0,176)+colonneD(k)+tube(T(b.at(.7,-46),V(b.at(.7,-46).x,150)),9)+tube(T(V(146,100),V(b.at(.7,-46).x,100)),8),b1:coussin(b.at(.15,-31),b.at(1.02,-31),15),b2:pl?tube(T(V(b.at(.7,-46).x,96),semelle(an,g-180,0,30)),8)+Li(semelle(an,g-180,-18,24),semelle(an,g-180,36,24),'var(--metal3)',9):tube(T(V(b.at(.7,-46).x,96),add(an,V(4,16)),add(an,V(-14,0))),8)+rouleau(vers(kn,g,60).x?add(vers(kn,g,60),dir(g+90),-0):an,12),b3:poignee(w,-20,12)})};
const molA=(k,x)=>{const r=mix(-14,28,k),bal=V(30,128),an=add(bal,V(-Math.cos(r*rad)*24-Math.sin(r*rad)*4,-Math.sin(r*rad)*24-8*Math.cos(r*rad))),hip=V(-52,66),kn=ik(hip,an,78,75,-1),S=vers(hip,2,80);return pr({hip,S,le:2,an,kn,a2:add(an,V(9,-2)),fr:r,w:add(kn,V(-14,-34)),o:V(9,-4),r:60,hr:4,jb:MO,b0:floor(0,170)+caisse(10,140,60),b1:siege(-88,88,72)},x(kn))};
// banc à lombaires 45°
const hyper45=(k,c)=>{const an=V(-78,112),hip=vers(an,43,151),le=mix(142,43,k),S=vers(hip,le,80),s=add(S,V(0,4)),m=vers(hip,mix(118,43,k),1),kn=vers(an,43,75),b=frame(an,hip);return pr({hip,S,le,an,kn,k2:add(kn,V(-6,-3)),a2:add(an,V(-7,-3)),fr:43,s,w:c.w?c.w(s,le):add(vers(hip,le,56),dir(le+90),26),...c.w?{}:{e:vers(s,le+158,44)},r:le,o:V(8,-3),hr:le*.35,ha:le*.9,jb:c.fe?FE:'',tor:c.fe?'':lombes(hip,S),b0:floor(0,170)+tube(T(V(-120,150),V(100,150)),9)+tube(T(b.at(0,-40),b.at(1,-46)),9)+tube(`M${q(b.at(.75,-46))}L60 150M-86 150L${q(b.at(.1,-40))}`,9)+Li(b.at(-.14,-34),b.at(-.14,26),'var(--metal3)',9),b1:'',b2:coussin(b.at(.72,-29),b.at(.98,-29),20)+rouleau(b.at(.14,22),10)},c.ch?c.ch(add(s,V(0,0)),s,le):{})};
// ---- marche, course et machines de cardio : mouvement continu, f = avancée du cycle de 0 à 1 ----
const TAU=Math.PI*2,tours=(f,l)=>{const n=l.length,x=((f%1)+1)%1*n,i=Math.floor(x),t=x-i,p=j=>l[(i+j+n)%n];return l[0].map((_,c)=>{const[a,b,d,e]=[p(-1)[c],p(0)[c],p(1)[c],p(2)[c]];return b+.5*t*(d-a+t*(2*a-5*b+4*d-e+t*(3*(b-d)+e-a)))})};
const PAS={marche:[[34,0,-14],[18,0,0],[0,0,0],[-18,0,4],[-36,-8,28],[-24,-20,38],[4,-16,12],[28,-8,-12]],court:[[22,0,-8],[11,0,0],[0,0,0],[-12,0,4],[-24,-7,26],[-15,-14,30],[4,-12,8],[18,-6,-8]],course:[[24,0,-6],[2,0,0],[-20,-2,14],[-42,-20,50],[-48,-50,82],[-18,-54,62],[20,-36,12],[33,-14,-12]],genoux:[[6,0,0],[2,0,0],[-4,0,4],[-10,-10,26],[0,-38,24],[26,-62,4],[32,-54,-4],[18,-20,-4]],pousse:[[-6,-2,22],[-22,-2,28],[-40,-4,36],[-56,-10,48],[-54,-30,66],[-26,-38,52],[4,-30,28],[8,-12,20]],marches:[[14,-46,0],[12,-34,0],[8,-22,0],[4,-10,0],[0,2,4],[-10,-8,30],[-4,-40,26],[10,-56,0]]};
const allure=(k,c,...l)=>{const g=PAS[c.pas||'marche'],p=tours(c.rec?-k:k,g),p2=tours(c.rec?-k+.5:k+.5,g),X=c.X||0,sl=c.pente||0,gy=x=>131-x*sl,bob=(c.bob??2.5)*Math.cos(TAU*2*k+(c.ph||0)),hip=V(X+(c.hx||0),(c.hy??-18)+bob),le=c.le??3,S=vers(hip,le,80),s=add(S,V(0,4)),z=Math.cos(TAU*k)*(c.bras||0),A=(d,o)=>{const e=vers(add(s,o),(c.a0||180)+le*.5+d,44);return[e,vers(e,(c.a0||180)+le*.5+d-(c.plie??90)+(d>0?0:d*.25),42)]};
 const [e,w]=A(z,V(0,0)),[e2,w2]=A(-z,V(-9,-3)),fx=c.w?{w:c.w(s,0),w2:c.w(s,1)}:{e,w,e2,w2};
 return pr({hip,le,S,s,...fx,an:V(X+p[0],gy(p[0])+p[1]),a2:V(X+p2[0],gy(p2[0])+p2[1]),fr:p[2]-Math.atan(sl)/rad,f2:p2[2]-Math.atan(sl)/rad,r:c.r??90,hr:c.hr??0,ha:c.ha??le*.6,b0:floor(0,150),...c.p||{}},...l.map(q=>typeof q=='function'?q(fx.w||w,s,p,p2):q))};
const tapis2=(sl,y=152)=>({b0:floor(0,190)+tube(T(V(-140,y+140*sl+6),V(124,y-124*sl+6)),13)+L(T(V(-136,y+136*sl),V(118,y-118*sl)),'var(--metal3)',5)+tube(T(V(112,y-112*sl),V(128,-34-60*sl),V(84,-24-60*sl)),9)+R(112,-66-60*sl,16,34,5,M1)+R(108,-62-60*sl,5,26,2,'#6aa7d8')});
// vélo : f = tour de pédale ; le guidon et la selle changent selon l'appareil
const velo=(k,c)=>{const cx=V(c.cx||8,c.cy||96),R0=24,a=TAU*k,pd=V(cx.x+Math.cos(a)*R0,cx.y+Math.sin(a)*R0),pe=V(cx.x-Math.cos(a)*R0,cx.y-Math.sin(a)*R0),hip=add(c.hip||V(-42,-26),V(0,c.leve?3*Math.cos(2*a):0)),le=c.le??16,S=vers(hip,le,80),s=add(S,V(0,4)),br=c.air?13*Math.cos(a):0,w=add(c.w||V(62,-28),V(br,0)),fr=q=>8+12*Math.sin(q);
 return pr({hip,le,S,s,w,...c.air?{w2:add(c.w,V(-br-8,-3))}:{o:V(8,-4)},an:add(pd,V(-10,-21)),a2:add(pe,V(-10,-21)),fr:fr(a),f2:fr(a+Math.PI),r:c.r??90,hr:le*.35,ha:le*.8,jb:Q,b0:floor(0,170)+tube(`M-96 150H128M${q(V(hip.x-4,hip.y+34))}L${q(cx)}L${q(V(92,c.air?96:108))}M-30 150L${q(cx)}L40 150`,9)+(c.air?C(V(100,86),56,'var(--metal3)')+C(V(100,86),50,M1)+[0,1,2,3,4,5].map(i=>L(T(V(100,86),vers(V(100,86),i*60+k*120,48)),M2,5)).join('')+tube(T(V(74,110),add(c.w,V(-br-8,-3))),8):C(V(96,110),c.rg||34,'var(--metal3)')+C(V(96,110),(c.rg||34)-6,M1)+C(V(96,110),9,M2)+tube(T(V(84,100),V(70,(c.w||V(0,-28)).y+8),add(c.w||V(62,-28),V(6,2))),9))+(c.ecran?R(78,-62,20,28,4,M1)+R(74,-58,5,20,2,'#6aa7d8'):'')+Li(cx,pe,'var(--metal3)',7)+Li(add(pe,V(-10,0)),add(pe,V(12,0)),M2,6),
 b1:R(hip.x-30,hip.y+20,46,13,6,'var(--metal3)')+R(hip.x-26,hip.y+22,38,3,1.5,HI),jb2:'',b2:C(cx,11,'var(--metal3)')+Li(cx,pd,'var(--metal3)',7)+Li(add(pd,V(-10,0)),add(pd,V(12,0)),M2,6)+(c.air?tube(T(V(80,112),w),8):'')+poignee(w,c.pa??90,9)})};
// rameur : attaque, jambes, buste, bras
const rame=k=>{const p=cles(k,[{x:-6,le:24,wx:66,wy:18},{x:-56,le:12,wx:18,wy:18},{x:-84,le:-16,wx:-66,wy:16}]),hip=V(p.x,84),le=p.le,S=vers(hip,le,80),an=V(66,100),w=V(p.wx,p.wy+4);return pr({hip,le,S,w,an,a2:add(an,V(6,-4)),fr:-42,f2:-42,r:90,o:V(7,-3),hr:le*.3,ha:le*.7,tor:dorsal(hip,S),jb:Q,b0:floor(0,190)+tube('M-160 118H150M-150 118V150M120 118V150',10)+C(V(136,84),38,'var(--metal3)')+C(V(136,84),32,M1)+C(V(136,84),9,M2)+tube('M120 60L98 -14',7)+R(84,-44,30,28,5,M1)+R(82,-40,5,20,2,'#6aa7d8')+cable(w,V(112,62)),b1:pad(p.x-28,103,58,13)+Li(V(54,132),V(88,102),'var(--metal3)',9),b2:poignee(w,96,15)})};
// allongé sur le dos, tête à gauche : l1 et l2 = angles du bas et du haut du buste
const dosS=(c,k)=>{const h0=c.hip||V(8,128),hip=typeof h0=='function'?h0(k):h0,l1=mix(c.l1?.[0]??-88,c.l1?.[1]??-88,k),l2=mix(c.l2?.[0]??-88,c.l2?.[1]??-88,k),m=vers(hip,l1,41),S=vers(m,l2,41),s=add(S,V(1,1)),J=c.j(k,hip),kn=vers(hip,J[0],78),an=vers(kn,J[1],75),kk=J[2]!=null?vers(hip,J[2],78):add(kn,V(4,-4)),aa=J[2]!=null?vers(kk,J[3],75):add(an,V(5,-4)),h=vers(S,l2+(c.nuque??16)*(.2+.8*lim((l2+88)/24)),46),w=c.w?c.w(s,k,h,an):add(h,vers(V(0,0),l2+100,8));return pr({hip,S,m,le:l2,s,w,...c.e?{e:c.e(s,w,k,h)}:c.w?{}:{e:add(h,vers(V(0,0),l2+66,37))},kn,an,k2:kk,a2:aa,fr:J[4]??J[1]-180,f2:J[5]??J[4]??(J[3]??J[1])-180,r:c.r??l2+60,o:V(5,-6),h,hr:l2+8+8*lim((l2+88)/24),jb:abdosE(hip,m,S),b0:floor(0,190)+(c.sol===0?'':tapis(-165,330)),...c.p||{}},c.ch?c.ch(w,k,hip,S,an):{})};
const PLIE=()=>[52,152,null,null,0];
// suspendu à une barre, de profil : m0 → m1 = bassin, a = cuisses, g = tibias
const susp=(c,k)=>{const S=V(-6,-92),s=add(S,V(-6,4)),w=V(-8,-172),m=vers(S,mix(181,c.m??186,k),41),hip=vers(m,mix(180,c.b??146,k),39),a=mix(c.a0??172,c.a1,k),kn=vers(hip,a,78),an=vers(kn,a+mix(c.g0??20,c.g1,k),74);return pr({hip,S,m,le:0,s,w,kn,an,k2:add(kn,V(-6,-3)),a2:add(an,V(-6,-4)),fr:a+mix(c.g0??20,c.g1,k)-180+14,r:180,o:V(-9,-2),hr:mix(2,8,k),h:add(S,V(21,-41)),jb:abdosE(hip,m,S),b0:floor(0,170)+tube('M-120 154V-178H60M-160 154H-70',10)+L('M-60 -178H60','var(--metal3)',8)})};
// planche : pieds en an, épaules S, corps droit
const gain=(c,k)=>{const an=c.an||V(-150,118),S=c.S(k),le=ang(an,S),hip=add(vers(an,le,153),V(0,c.bosse?c.bosse(k):0)),kn=vers(an,le,75),s=add(S,V(0,4)),w=c.w(s,k),b=ang(hip,S);return pr({hip,S,le:b,an,kn,a2:add(an,V(-8,0)),k2:add(kn,V(-6,-1)),s,w,...c.e?{e:c.e(s,k)}:{},r:c.r||0,fr:c.fr??72,o:c.o||V(9,-4),hr:le-30,ha:le-8,tor:c.tor===0?'':abdos(hip,S),b0:floor(-20,168)+(c.tap===0?'':tapis(-176,324)),...c.p||{}},c.ch?c.ch(w,k,hip,S,s,kn):{})};
// buste de face, les deux mains ensemble en w
const rotF=(c,w,...l)=>{const x=c.x||0,y=c.y??(c.as?-16:-98),SX=x+(c.dx||0),eb=g=>{const s=V(SX+g*SW(),y+6.4),p=add(w,V(g*8,0)),m=mv(s,p,.52),d=Math.hypot(p.x-s.x,p.y-s.y),z=1-d/86,b=(z+Math.sqrt(z*z+.01))*17;return V(m.x+g*b*.9,m.y+b*.7)};return fa({...(c.as?AS(x):deb(x)),Hp:V(x,c.as?AS(x).Hp.y:-18),S:V(SX,y),hr:(c.dx||0)*.5,E:[eb(-1),eb(1)],W:[add(w,V(-8,0)),add(w,V(8,0))],r:c.r||[0,0],libre:1,tor:z=>abdA(z.b)+oblA(z.b,1)+oblA(z.b,-1),b0:floor(x,130),...c.as?{b1:''}:{},...c.p||{}},...l)};
// inclinaison sur le côté, de face
const flexL=(a,c,cg)=>{const Hp=V(0,-18),S=vers(Hp,a,80),b=frame(Hp,S),p=[1,-1].map(g=>b.at(.92,g*SW())),wd=add(p[1],V(6,84)),d=c.dr||wd;return fa({...deb(),Hp,S,hr:a*.7,h:vers(S,a*1.15,45),E:[vers(p[0],-74+a,42),c.ed?c.ed:add(p[1],V(5,43))],W:[vers(p[0],-10+a,34),d],r:[60,0],libre:1,tor:z=>oblA(z.b,-1)+oblA(z.b,1),b0:floor(0,130)},cg(d))};
const cylindre=(x,y=136,r=16)=>C(V(x,y),r,'#3f8f86')+C(V(x,y),r-6,'#347a72')+C(V(x,y),r-9,'#22534d')+C(V(x-r*.4,y-r*.55),2.4,'#ffffff55');
const balle=(p,r=17)=>C(p,r,'#7a4a3a')+C(add(p,V(-r*.3,-r*.35)),r*.4,'#ffffff30')+L(`M${f(p.x-r)} ${f(p.y)}C${f(p.x-r*.4)} ${f(p.y+r*.5)} ${f(p.x+r*.4)} ${f(p.y+r*.5)} ${f(p.x+r)} ${f(p.y)}`,'#4d2c22',2);
const ballon=(p,r=42)=>C(p,r,'#5b86b8')+C(add(p,V(-r*.32,-r*.36)),r*.25,'#ffffff40');
