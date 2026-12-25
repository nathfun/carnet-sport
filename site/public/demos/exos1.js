// ---- pecs et épaules ----
const ASSIS=V(-40,66);
// poussée à la machine, assis : le = inclinaison du dossier, d'une position de main à l'autre, pivot à la distance d
const poussee=(c,k)=>{const hip=c.hip||ASSIS,S=vers(hip,c.le,80),s=add(S,V(-4,6)),A=arc(add(s,c.p0),add(s,c.p1),c.d),w=A.at(k),b=frame(hip,S),lv=frame(A.pv,w),dq=c.avant?lv.at(.98,46):mv(A.pv,w,.42),lev=o=>tube(T(add(A.pv,o),add(w,o)),c.avant?10:8)+(c.avant?tube(T(add(lv.at(.98,0),o),add(dq,o)),10):'');
 return prof({hip,le:c.le,s,w,r:c.r,o:V(7,-3),an:V(48,131),a2:V(62,131),l:mix(.93,1,k),hr:c.le*.3,ha:c.le*.7,tor:chest(hip,S),
 b0:floor(-10,176)+(c.disque?'':stack(-152,62,8,k,44)+cable(V(-152,58-k*44),V(-152,-160))+tube('M-178 150V-164H-140',9)+pulley(-152,-164))+tube(A.pv.y<-60?`M-130 150H0M-108 150V${f(A.pv.y)}H${f(A.pv.x)}`:`M-186 150H${f(A.pv.x+16)}M${q(A.pv)}L${f(A.pv.x)} 150`,9)+lev(V(7,-3))+(c.disque?disc(add(dq,c.avant?V(9,-5):V(0,0)),27):'')+poignee(add(w,V(7,-3)),c.pa||0),
 b1:tube(`M${q(b.at(1.1,34))}L-96 150`,8)+siege(hip.x-34,88,74)+coussin(b.at(-.02,29),b.at(1.45,29)),
 b2:lev(V(0,0))+pulley(A.pv.x,A.pv.y)+(c.disque?disc(dq,27):'')+poignee(w,c.pa||0)})};
// allongé ou incliné sur un banc, charge au-dessus de la poitrine
const couche=(c,k)=>{const le=c.le,hip=c.hip,S=vers(hip,le,80),s=add(S,V(0,-3)),w=add(s,mv(V(-4,-84),V(16,-31),k)),b=frame(hip,S),e=ik(s,w,mix(44,29,Math.sin(k*1.571)),mix(42,44,k),1),o=V(-15,-5),h=vers(S,le,47);
 return prof({hip,le,s,w,e,o,an:V(hip.x+62,131),a2:V(hip.x+49,131),h,hr:le+4,tor:chest(hip,S),
 b0:floor(2,158)+(c.b0||'')+(c.barre?barre(w,25):haltA(add(w,o))),b1:(c.barre?'':haltB(add(w,o)))+(c.plat?tube('M-82 96V150M58 96V150M-82 128H58',8)+foot(-82,58)+pad(-112,89,184):tube(`M${q(b.at(.8,34))}L${f(b.at(.8,34).x)} 150M${hip.x+16} 98V150M${f(b.at(.8,34).x-14)} 150H${hip.x+30}`,8)+foot(b.at(.8,34).x-10,hip.x+26)+pad(hip.x-14,84,58,14)+coussin(b.at(.02,29),b.at(1.6,29))),
 b2:c.barre?barreV(w):haltA(w),b3:c.barre?barreD(w,25):haltB(w)})};
const deb=(x=0)=>({k:[V(-14+x,56),V(14+x,56)],a:[V(-18+x,131),V(18+x,131)]});
const AS=(x=0)=>({assis:1,Hp:V(x,64),S:V(x,-16),k:[V(-27+x,80),V(27+x,80)],a:[V(-27+x,131),V(27+x,131)]});
const dossierA=(x=0)=>R(x-25,-58,50,140,12,M2)+R(x-20,-54,40,12,6,HI)+R(x-19,-36,38,110,9,'#00000014');
const siegeA=(x=0)=>tube(`M${x} 92V150M${x-34} 150H${x+34}`,9)+foot(x-32,x+32)+pad(x-38,82,76,15);
const cadreA=(k,up)=>stack(-158,62,8,k,up)+cable(V(-158,58-k*up),V(-158,-160))+tube('M-184 150V-166H0V-60M-184 150H0',9)+pulley(-158,-166);
const poulieA=(g,y,k,up)=>tube(`M${g*184} 150V-172M${g*150} 150H${g*196}`,9)+stack(g*160,62,8,k,up)+pulley(g*142,y)+tube(`M${g*184} ${y}H${g*152}`,6);
const ecarte=(k,W0,W1,E0,E1,y)=>{const W=mv(W0,W1,k),E=mv(E0,E1,k),m=p=>[V(-p.x,p.y),V(p.x,p.y)];return av({...deb(),Hp:V(0,-18),S:V(0,-98),E:m(E),W:[V(-W.x,W.y),V(W.x,W.y)],r:[90,-90],libre:1,
 b0:floor(0,120)+deux(g=>poulieA(g,y,k,46)),tor:x=>y>0?pecsHaut(x.b):pecsA(x.b),b2:deux(g=>cable(V(g*142,y),V(g*(W.x+8),W.y))+Li(V(g*(W.x+3),W.y-9),V(g*(W.x+3),W.y+9),'var(--metal3)',6))})};
// dips : les mains restent fixes, le corps descend
const dips=(k,aide)=>{const w=V(6,-6),le=mix(10,27,k),S=add(w,mv(V(-4,-88),V(17,-50),k)),hip=vers(S,le+180,80),kn=vers(hip,mix(168,160,k),78),an=vers(kn,aide?266:mix(236,248,k),75),y=kn.y+17;
 return prof({hip,S,le,w,s:add(S,V(0,4)),kn,an,k2:add(kn,V(-7,-1)),a2:add(an,V(-7,-3)),fr:aide?92:70,o:V(-12,-4),hr:le*.3,tor:chest(hip,S),
 b0:floor(0,150)+(aide?tour(k,44,-120,158,118)+tube(`M${f(kn.x-6)} ${f(y+10)}H176`,8):'')+tube('M-62 -6V150M58 -6V150M-62 -10H58',8),
 b1:aide?pad(kn.x-72,y-3,92,14):'',b2:tube('M-70 150V0H50V150',8)+foot(-70,50),b3:''})};
ajoute({
minclp:{qui:'femme',nom:'Chest press inclinée (machine)',mus:'Haut des pecs',gr:'Pecs',a:1.1,b:1.4,d:k=>poussee({le:-22,p0:V(37,-2),p1:V(62,-56),d:-150,r:60,pa:-25},k)},
chesti:{nom:'Chest press inclinée Hammer Strength',mus:'Haut des pecs',gr:'Pecs',a:1.1,b:1.4,d:k=>poussee({le:-24,p0:V(37,0),p1:V(60,-58),d:-140,r:55,pa:-25,disque:1},k)},
chestp:{nom:'Chest press convergente Hammer Strength',mus:'Pectoraux',gr:'Pecs',a:1.1,b:1.4,d:k=>poussee({le:-6,p0:V(38,16),p1:V(83,8),d:125,r:90,disque:1,avant:1},k)},
couchh:{qui:'femme2',ecc:1,nom:'Développé couché haltères',mus:'Pectoraux',gr:'Pecs',vb:'-168 -146 340 319',a:1.4,b:1.1,d:k=>couche({le:-90,hip:V(46,68),plat:1},k)},
inclh:{ecc:1,nom:'Développé incliné haltères 30°',mus:'Haut des pecs',gr:'Pecs',vb:'-178 -156 350 328',a:1.4,b:1.1,d:k=>couche({le:-60,hip:V(32,62)},k)},
inclb:{ecc:1,nom:'Développé incliné barre ou Smith',mus:'Haut des pecs',gr:'Pecs',vb:'-178 -156 350 328',a:1.4,b:1.1,d:k=>couche({le:-60,hip:V(32,62),barre:1,b0:tube('M-66 150V-146M-96 150H-30',10)+L('M-66 -96H-50V-104M-66 -40H-50V-48',M1,6)},k)},
pecdeck:{nom:'Pec deck (pec fly)',mus:'Pectoraux',gr:'Pecs',a:1.1,b:1.4,d:k=>{const W=V(mix(116,11,k),mix(-20,-14,k)),E=V(mix(77,46,k),mix(-9,14,k));return av({...AS(),E:[V(-E.x,E.y),E],W:[V(-W.x,W.y),W],r:[90,-90],libre:1,b0:floor(0,176)+cadreA(k,46)+dossierA(),b1:siegeA(),tor:x=>pecsA(x.b),b2:deux(g=>tube(`M${g*14} -140L${f(g*Math.max(38,W.x+3))} -134V${f(mix(W.y-14,-62,Math.max(0,Math.min(1,(38-W.x)/20))))}L${f(g*(W.x+3))} ${f(W.y-14)}`,7)+Li(V(g*(W.x+3),W.y-18),V(g*(W.x+3),W.y+18),'var(--metal3)',9))})}},
ecpou:{nom:'Écarté poulie vis-à-vis',mus:'Pectoraux',gr:'Pecs',vb:'-205 -205 410 384',a:1.1,b:1.4,d:k=>ecarte(k,V(112,-88),V(9,-32),V(76,-76),V(48,-50),-128)},
ecbh:{qui:'femme2',nom:'Écarté poulie bas vers haut',mus:'Haut des pecs',gr:'Pecs',vb:'-205 -205 410 384',a:1.1,b:1.4,d:k=>ecarte(k,V(78,-20),V(8,-82),V(53,-57),V(45,-60),118)},
dips:{ecc:1,nom:'Dips',mus:'Pectoraux',gr:'Pecs',a:1.4,b:1.1,d:k=>dips(k)},
mdips:{ecc:1,nom:'Dips assistés (machine)',mus:'Pectoraux',gr:'Pecs',a:1.4,b:1.1,d:k=>dips(k,1)},
pompes:{ecc:1,nom:'Pompes lestées',mus:'Pectoraux',gr:'Pecs',vb:'-190 -110 380 356',a:1.3,b:1,d:k=>{const an=V(-150,118),le=mix(74.5,86.5,k),S=vers(an,le,233),hip=vers(an,le,153),kn=vers(an,le,75),w=V(82,138),b=frame(hip,S);return prof({hip,S,le,an,kn,a2:add(an,V(-8,0)),k2:add(kn,V(-6,-1)),w,aj:1,fr:72,o:V(-12,-4),hr:le-28,ha:le-8,tor:chest(hip,S),b0:floor(-25,160),b2:Li(b.at(.28,26),b.at(.92,28),'var(--metal3)',11)+Li(b.at(.28,28),b.at(.92,30),M1,8)+Li(b.at(.52,34),b.at(.68,35),M2,5)})}},
mshoul:{qui:'femme',nom:'Développé épaules (machine)',mus:'Épaules',gr:'Épaules',a:1.1,b:1.4,d:k=>{const y=mix(-46,-92,k),ex=mix(60,46,k),ey=mix(-6,-50,k),x=mix(55,41,k);return av({...AS(),E:[V(-ex,ey),V(ex,ey)],W:[V(-x,y),V(x,y)],libre:1,br:(s,e)=>deltA(s,e),b0:floor(0,176)+cadreA(k,46)+dossierA()+deux(g=>tube(`M${g*x} ${f(y)}H${g*82}V${f(y+96)}L${g*40} 96`,7)),b1:siegeA(),b2:deux(g=>Li(V(g*(x-15),y),V(g*(x+16),y),'var(--metal3)',8))})}},
milit:{nom:'Développé militaire haltères assis',mus:'Épaules',gr:'Épaules',a:1.1,b:1.4,d:k=>{const y=mix(-46,-92,k),ex=mix(76,57,k),ey=mix(-4,-49,k),x=mix(74,45,k);return av({...AS(),E:[V(-ex,ey),V(ex,ey)],W:[V(-x,y),V(x,y)],libre:1,br:(s,e)=>deltA(s,e),b0:floor(0,130)+dossierA(),b1:siegeA(),b2:deux(g=>dumb(V(g*x,y),0))})}},
mlat:{nom:'Élévations latérales (machine)',mus:'Épaules',gr:'Épaules',a:1.1,b:1.4,d:k=>{const a=mix(168,92,k),e=vers(V(35,-10),a,44),w=add(e,V(mix(-4,-3,k),mix(18,22,k)));return av({...AS(),E:[V(-e.x,e.y),e],W:[V(-w.x,w.y),w],r:[0,0],libre:1,br:(s,e)=>deltA(s,e),b0:floor(0,176)+cadreA(k,46)+dossierA()+deux(g=>{const c=vers(V(35,-10),a,34),n=dir(a-90),p=add(c,n,19);return tube(T(V(g*20,-40),V(g*40,-44),V(g*p.x,p.y)),7)}),b1:siegeA(),b3:deux(g=>{const c=n=>add(vers(V(35,-10),a,n),dir(a-90),17),m=p=>V(g*p.x,p.y);return coussin(m(c(22)),m(c(46)),12)})})}},
oiseau:{qui:'femme',nom:"Oiseau machine (arrière d'épaules)",mus:"Arrière d'épaules",gr:'Épaules',a:1.1,b:1.4,d:k=>{const ex=mix(35,68,k),wx=mix(20,108,k),ey=mix(-20,-19,k);return av({...AS(),dos:1,dv:[1,1],E:[V(-ex,ey),V(ex,ey)],W:[V(-wx,-24),V(wx,-24)],r:[90,-90],libre:1,br:(s,e)=>deltA(s,e),b0:floor(0,176)+cadreA(k,46)+dossierA()+deux(g=>tube(`M${g*12} -140L${f(g*(wx+4))} -134V-6`,7)+Li(V(g*(wx+4),-42),V(g*(wx+4),-6),'var(--metal3)',9)),tor:x=>trapA(x.b,0),b1:siegeA()})}},
latpou:{nom:'Élévations latérales poulie',mus:'Épaules',gr:'Épaules',vb:'-205 -205 410 384',a:1.1,b:1.4,d:k=>{const a=mix(170,86,k),s=V(75,-92),e=vers(s,a,44),w=vers(e,a-7,42);return av({...deb(40),Hp:V(40,-18),S:V(40,-98),E:[V(-33,-70),e],W:[V(6,-46),w],r:[-60,a-180],libre:1,br:(s,e,i)=>i?deltA(s,e):'',b0:floor(20,150)+poulieA(-1,118,k,46),b2:cable(V(-142,118),w)+Li(vers(w,a-90,9),vers(w,a-90,-9),'var(--metal3)',7)})}},
lath:{qui:'femme2',nom:'Élévations latérales haltères',mus:'Épaules',gr:'Épaules',vb:'-205 -205 410 384',a:1.1,b:1.4,d:k=>{const a=mix(170,88,k),e=vers(V(25,-92),a,44),w=vers(e,a-9,41),m=p=>V(-p.x,p.y);return av({...deb(),Hp:V(0,-18),S:V(0,-98),E:[m(e),e],W:[m(w),w],r:[180-a,a-180],br:(s,e)=>deltA(s,e),b0:floor(0,120)+haltA(w,.5)+haltA(m(w),.5),b3:haltB(w,.35)+haltB(m(w),.35)})}}
});
