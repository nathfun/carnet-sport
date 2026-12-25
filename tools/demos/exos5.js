// ---- dos, biceps, avant-bras : le reste de la bibliothèque ----
const cBar=(w,p)=>({b0:cable(p,add(w,V(-7,-5)))+tringle(w,0),b2:tringle(w,1)}),cV=(w,p)=>({b2:cable(p,add(w,V(0,-20)))+vneutre(w)}),cVh=(w,p)=>({b2:cable(add(w,V(16,0)),p)+`<g transform="rotate(90 ${q(w)})">${vneutre(w)}</g>`});
const land=(p,t=.12)=>w=>({b2:tube(T(p,w),7)+disc(mv(w,p,t),24)});
const shrugA=(k,cg)=>{const u=mix(0,13,k),y=-93-u,x=cg.x||51;return fa({...deb(),dos:1,Hp:V(0,-18),S:V(0,-98),up:u,h:V(0,-143-u*.12),E:sy(V(x-4,y+42)),W:sy(V(x,y+84)),tor:x=>trapA(x.b,k),b0:floor(0,130)},cg(V(x,y+84)))};
const banc2=tube('M-108 108V150M50 108V150M-108 130H50',8)+foot(-108,50)+pad(-130,94,204,15);
const rowU=(k,cg)=>{const hip=V(-52,6),le=mix(80,77,k),S=vers(hip,le,80),s=add(S,V(0,4)),w=mv(V(30,78),V(-2,22),k);return pr({hip,le,s,w,l:mix(.97,1,k),an:V(-58,131),k2:V(-26,79),a2:V(-100,84),f2:60,w2:V(42,88),e2:V(34,48),r2:0,hr:22,ha:le-14,tor:dorsal(hip,S),b0:floor(-20,160),b1:banc2},cg(w))};
const rowBuste=(c,k)=>penche({hip:V(-46,4),w:(s,k)=>add(s,mv(c.p0||V(4,84),c.p1||V(-20,42),k)),...c},k);
lot('Dos',{
mtract:{vb:'-215 -222 430 403',d:k=>tracD({pl:1,x:(y,k)=>({b0:stack(-172,62,6,k,-30)+tube(`M-160 ${f(y+166)}H46`,8),b1:'',b3:pad(-42,y+150,84,15)})},k)},
tractsup:{vb:'-215 -222 430 403',d:k=>tracD({g:36,ex:47},k)},
tractneutre:{vb:'-215 -222 430 403',d:k=>tracD({g:30,ex:50,x:()=>({b3:deux(g=>tube(`M${g*30} -166V-150`,7))})},k)},
tirhsunil:{d:k=>uni(()=>EX.tirhs.d(k),{w2:V(-20,58),e2:V(-66,28),r2:0})},
tirsupi:{d:k=>tirV({w0:V(-6,-80),w1:V(-20,-6),r:180,o:V(-15,-5),ch:cBar},k)},
pullpoulie1:{d:k=>uni(()=>tirV({ch:(w,p)=>({b2:cable(p,add(w,V(0,-14)))+L(T(add(w,V(-9,0)),add(w,V(0,-16)),add(w,V(9,0))),'var(--metal3)',5)})},k),{w2:V(0,52),e2:V(-44,34),r2:0})},
rowhsbas:{d:k=>rowM({p0:V(72,-42),p1:V(18,30),d:150,disque:1,pa:20},k)},
rowhshaut:{d:k=>rowM({p0:V(84,8),p1:V(20,6),d:-120,disque:1,tor:hautDos},k)},
rowt:{d:k=>ventre({le:52,w:(s,k)=>add(s,mv(V(12,82),V(-14,40),k)),ch:land(V(-150,146),-.1)},k)},
mpullo:{d:k=>{const hip=V(-44,66),le=-4,S=vers(hip,le,80),s=add(S,V(0,4)),w=vers(s,mix(18,142,k),80),b=frame(hip,S);return pr({hip,le,s,w,an:V(44,131),a2:V(58,131),o:V(8,-3),r:mix(-60,50,k),hr:0,tor:dorsal(hip,S),b0:floor(0,176)+colonne2(k),b1:siege(-78,88,74)+coussin(b.at(-.02,29),b.at(1.2,29)),b2:tube(T(s,vers(s,mix(18,142,k)-24,50),w),7)+pulley(s.x,s.y)+poignee(w,90,13)})}},
mlomb:{d:k=>{const hip=V(-36,66),le=mix(38,-18,k),S=vers(hip,le,80),s=add(S,V(0,4)),b=frame(hip,S);return pr({hip,le,s,w:add(b.at(.62,-34),V(0,0)),e:b.at(.42,-30),an:V(56,128),a2:V(70,128),o:V(5,-3),hr:le*.5,ha:le,r:le+40,tor:lombes(hip,S),b0:floor(0,176)+colonne2(k)+tube(T(V(-36,84),b.at(.2,48),b.at(.86,46)),9)+tube('M30 150H110L96 120',8),b1:siege(-72,88,76)+coussin(b.at(.62,32),b.at(1.04,33),16)+pulley(-36,84)})}},
mshrug:{vb:LV,d:k=>shrugA(k,w=>({b0:deux(g=>tube(`M${g*100} 150V-190M${g*82} 150H${g*122}`,7)),b3:barreF(w.y+3,0,25,136)}))},
mshrugm:{vb:LV,d:k=>shrugA(k,w=>({b0:deux(g=>tube(`M${g*150} 60L${g*62} ${f(w.y+2)}M${g*150} 60V150M${g*126} 150H${g*174}`,8)+disc(V(g*118,mix(38,34,k)),22)),b3:deux(g=>Li(V(g*(w.x-14),w.y+4),V(g*(w.x+14),w.y+4),'var(--metal3)',7))}))},
invrow:{d:k=>rowI({ch:w=>({b0:rail(-58)+barre(w,1),b2:barreV(w)+pulley(w.x,w.y)})},k)},
rowlarge:{d:k=>rowA({w1:V(-34,26),ch:(w,p)=>{const t=tige(w);return{b0:t[0],b2:cable(w,p)+t[1]}}},k)},
rowunip:{d:k=>uni(()=>rowA({ch:(w,p)=>({b2:cable(add(w,V(14,0)),p)+L(T(add(w,V(0,-9)),add(w,V(15,0)),add(w,V(0,9))),'var(--metal3)',5)})},k),{w2:V(-20,62),e2:V(-46,38),r2:40})},
rowcorde:{d:k=>rowA({w1:V(-22,-18),ch:(w,p)=>ch.co(w,p)},k)},
pendlay:{d:k=>rowBuste({hip:V(-50,24),le:80,p0:V(-2,84),p1:V(-14,34),ch:w=>ch.b(w,30)},k)},
rackpull:{d:k=>sdt({h0:V(-34,2),l0:46,ch:w=>({b0:tube('M-70 150V-150M-94 150H60M-70 86H46',8)+barre(w,28),b2:barreV(w),b3:barreD(w,28)})},k)},
souleve:{d:k=>sdt({ch:w=>ch.b(w,33)},k)},
shrugbar:{vb:LV,d:k=>shrugA(k,w=>({b3:barreF(w.y+3,0,27)}))},
rowinc:{d:k=>ventre({w:(s,k)=>add(s,mv(V(6,84),V(-18,36),k)),ch:w=>ch.d(w,0,V(-8,-5))},k)},
rowseal:{d:k=>{const hip=V(-54,12),le=90,S=V(26,12),s=add(S,V(0,4)),w=add(s,mv(V(0,84),V(-22,38),k));return pr({hip,S,le,s,w,kn:V(-128,18),an:V(-176,-26),k2:V(-134,14),a2:V(-182,-30),fr:130,o:V(-10,-4),hr:50,ha:78,tor:dorsal(hip,S),b0:floor(-20,170),b1:tube('M-100 54V150M30 54V150M-100 122H30',8)+foot(-100,30)+pad(-138,36,190,16)},ch.d(w,0))}},
kbrow:{d:k=>rowU(k,w=>ch.k1(w))},
elasticrow:{d:k=>{const hip=V(-66,122),le=mix(6,-6,k),S=vers(hip,le,80),s=add(S,V(0,4)),w=mv(V(18,76),V(-38,88),k),an=V(78,132);return pr({hip,le,s,w,an,a2:add(an,V(8,-3)),k2:V(10,102),kn:V(8,106),fr:-80,o:V(5,-3),r:90,hr:0,l:.98,tor:dorsal(hip,S),b0:floor(0,170)+tapis(-120,240),b2:elast(V(88,134),w)})}},
superman:{vb:BAS,a:1.2,b:1.3,d:k=>{const hip=V(-24,134),le=mix(90,72,k),S=vers(hip,le,80),s=add(S,V(0,2)),w=vers(s,mix(94,70,k),84),a=mix(270,281,k),kn=vers(hip,a,78),an=vers(kn,a+mix(0,4,k),75);return pr({hip,S,le,s,w,kn,an,k2:add(kn,V(-3,-3)),a2:add(an,V(-3,-3)),fr:mix(170,186,k),r:90,hr:le-34,ha:le-6,o:V(4,-5),tor:lombes(hip,S),b0:floor(0,190)+tapis(-190,380)})}},
mrowbas:{d:k=>rowM({p0:V(80,34),p1:V(24,48),d:130},k)},
mtractneutre:{d:k=>{const hip=V(-50,66),le=mix(-2,-8,k),S=vers(hip,le,80),s=add(S,V(0,4)),A=arc(V(-7,-80),V(-15,-10),150),w=A.at(k),lev=o=>tube(T(add(A.pv,o),add(w,o)),9);return pr({hip,le,s,w,o:V(-9,-4),l:mix(1,.92,k),r:90,an:V(38,131),a2:V(22,131),hr:le*.5,tor:dorsal(hip,S),b0:floor(0,180)+tube(`M140 150V-150M110 150H176M140 ${f(A.pv.y)}H${f(A.pv.x)}`,10)+stack(140,72,7,k,44)+lev(V(-9,-4))+poignee(add(w,V(-9,-4))),b1:siege(-80,88,62),jb:tube('M136 34H26',8)+pad(0,27,40),b2:lev(V(0,0))+pulley(A.pv.x,A.pv.y)+poignee(w)})}},
trowlibre:{d:k=>rowBuste({le:58,p0:V(0,84),p1:V(-14,44),ch:land(V(-160,146),-.12)},k)},
tirarriere:{d:k=>tirV({ch:cV},k)},
rowpronp:{vb:LV,d:k=>rowBuste({hip:V(-46,-8),le:32,p0:V(48,68),p1:V(-10,46),p:{r:90,hr:8},ch:w=>{const t=tige(w);return{b0:tour(k,46,110)+t[0],b2:cable(w,V(118,104))+t[1]}}},k)},
rowcroise:{vb:LV,d:k=>{const w=mv(V(-24,-118),V(62,-2),k),e=mv(V(40,-92),V(70,-42),k);return fa({...deb(),dos:1,Hp:V(0,46),S:V(0,-34),k:sy(V(15,128)),a:sy(V(16,140)),E:sy(e),W:sy(w),r:[0,0],libre:1,tor:x=>dosA(x.b),b0:deux(g=>poulieA(g,-150,k,46)+cable(V(-g*142,-150),V(g*w.x,w.y)))+floor(0,120)})}},
facepgenoux:{vb:LV,d:k=>genou({hr:0,w:(s,k)=>add(s,mv(V(82,-12),V(34,-24),k)),e:(s,w,k)=>mv(vers(s,97,43),add(s,V(-4,-3)),k),tor:hautDos,p:{o:V(10,-4),r:90,br:x=>delto(x.s,x.e)},ch:w=>({b0:tour(k,44,-70),...ch.co(w,V(112,-70))})},k)},
rowbsupi:{d:k=>rowBuste({hip:V(-38,-6),le:42,p0:V(12,83),p1:V(6,48),ch:w=>ch.b(w)},k)},
rowmeadows:{d:k=>uni(()=>rowBuste({le:64,p0:V(8,83),p1:V(-18,40),ch:land(V(176,146),.1)},k),{w2:V(16,46),e2:V(-2,10),r2:0})},
soulevesumo:{d:k=>{const y=mix(4,-98,k),w=V(18,y+90);return fa({...deb(),S:V(0,y),Hp:V(0,y+mix(66,80,k)),k:sy(V(mix(66,40,k),mix(74,56,k))),a:sy(V(64,131)),fr:[22,-22],E:sy(V(27,y+48)),W:sy(w),libre:1,tor:()=>'',b0:floor(0,170),b2:barreF(w.y+2,0,33,122)})}},
soulevetrap:{d:k=>sdt({h0:V(-46,40),l0:58,p0:V(-6,83),p1:V(2,84),ch:w=>({b0:disc(add(w,V(-20,-4)),30)+tube(T(add(w,V(-66,-9)),add(w,V(60,-9))),6),b3:tube(T(add(w,V(-60,9)),add(w,V(70,9))),7)+disc(add(w,V(6,12)),30)})},k)},
souledeficit:{d:k=>sdt({h0:V(-56,48),l0:80,h1:V(-6,-36),bas:18,ch:w=>ch.b(w,30)},k)},
rowkroc:{d:k=>rowU(k,w=>ch.d1(w))},
pullhbanc:{ecc:1,d:k=>{const S=V(-20,60),hip=V(58,mix(70,78,k)),le=ang(hip,S),s=V(-20,55),w=vers(s,mix(4,-80,k),82);return pr({hip,S,le,s,w,an:V(118,131),a2:V(106,131),o:V(-6,-2),h:V(-66,54),hr:-84,r:mix(0,-80,k),tor:dorsal(hip,S),b0:floor(10,160),b1:tube('M-58 96V150M20 96V150',8)+foot(-58,20)+pad(-66,82,94,18),b2:dumb(vers(w,mix(4,-82,k),16),mix(94,8,k))})}},
rowrenegade:{vb:BAS,d:k=>{const an=V(-150,118),S=V(80,46),le=ang(an,S),hip=vers(an,le,153),kn=vers(an,le,75),s=add(S,V(0,4)),w=mv(V(82,130),V(46,78),k);return pr({hip,S,le,an,kn,a2:add(an,V(-8,0)),k2:add(kn,V(-6,-1)),s,w,w2:V(94,126),e2:V(90,88),o:V(9,-3),fr:72,hr:le-28,ha:le-8,tor:dorsal(hip,S),b0:floor(-20,168)+dumb(V(94,130),0),b2:dumb(w,0)})}},
tractlest:{vb:'-215 -222 430 403',d:k=>tracD({x:y=>({b3:L(`M-14 ${f(y+86)}L0 ${f(y+128)}L14 ${f(y+86)}`,'var(--metal3)',3)+plaque(V(0,y+146),22)})},k)},
tractlarge:{vb:'-215 -222 430 403',d:k=>tracD({g:96,ex:92,y1:-120},k)},
tractneg:{vb:'-215 -222 430 403',ecc:1,a:2.6,b:.9,d:k=>tracD({},1-k)},
tractelast:{vb:'-215 -222 430 403',d:k=>tracD({pl:1,x:y=>({b3:elast(V(20,-164),V(10,y+160))+elast(V(-20,-164),V(-10,y+160))})},k)},
tractscap:{vb:'-215 -222 430 403',a:.9,b:1.1,d:k=>tracD({y0:-80,y1:-94,ex:62},k)},
muscleup:{a:1.6,b:1.6,d:k=>{const w=V(20,-110),p=cles(k,[{S:V(6,-24),hip:V(-2,55)},{S:V(-34,-96),hip:V(-22,-17)},{S:V(4,-142),hip:V(-22,-66)},{S:V(12,-194),hip:V(-2,-115)}]),le=ang(p.hip,p.S),kn=vers(p.hip,mix(196,176,k),78),an=vers(kn,mix(280,206,k),75);return pr({hip:p.hip,S:p.S,le,kn,an,k2:add(kn,V(-6,-2)),a2:add(an,V(-6,-3)),fr:mix(84,40,k),w,s:add(p.S,V(0,4)),aj:mix(1,1,k),o:V(-9,-3),r:180,hr:le*.4,tor:dorsal(p.hip,p.S),b0:floor(0,170)+tube('M120 154V-118H-30M80 154H160',10),b2:L('M-30 -110H70','var(--metal3)',8)})},vb:'-240 -268 480 450'},
rowsangles:{d:k=>rowI({w:V(-52,14),ch:w=>ch.t(w,V(-52,-190))},k)},
elastpulldown:{vb:LV,d:k=>genou({w:(s,k)=>add(s,mv(V(30,-79),V(8,18),k)),p:{r:180},ch:w=>({b0:tube('M130 150V-186H44M100 150H160',10)+elast(V(52,-182),add(w,V(-10,-4))),b2:elast(V(58,-182),w)})},k)},
kbgorilla:{a:1,b:1,d:k=>{const s=add(vers(V(-46,14),72,80),V(0,4)),p=j=>add(s,mv(V(2,82),V(-20,38),j));return penche({hip:V(-46,14),le:72,w:()=>p(k),p:{w2:add(p(1-k),V(-13,-4)),e2:add(ik(s,p(1-k),44,42,1),V(-13,-4))},ch:w=>({b0:kb(add(p(1-k),V(-13,-4))),b2:kb(w)})},k)}},
});
const curlF=(k,cg,fx=0)=>{const w=mv(V(38+fx,-6),V(40+fx,-88),k),e=V(mix(43,46,k)+fx*.5,-46),z=1-.35*Math.sin(k*Math.PI);return sym2({p:{br:()=>''}},e,V(w.x,mix(-6,-86,k)),cg(V(w.x,mix(-6,-86,k))))};
const curlU=(k,cg)=>uni(()=>curl({x:w=>cg(w)},k),{w2:V(-34,-14),e2:V(-52,-46),r2:-30});
lot('Biceps',{
mcurl:{d:k=>pup({},k,(w,e)=>({b0:colonne2(k),b2:tube(T(e,w),7)+pulley(e.x,e.y)+poignee(w,mix(118,-6,k)+90,13)}))},
curlpouliebarre:{d:k=>curl({x:w=>{const t=tige(w);return{b0:floor(0,176)+tour(k,46,122)+t[0],b2:cable(w,V(112,116))+t[1]}}},k)},
curlph:{vb:LV,d:k=>{const w=mv(V(118,-104),V(56,-126),k),e=V(78,-96);return sym2({p:{r:[90,-90],br:(s,e)=>bicA(s,e)}},e,w,{b0:deux(g=>poulieA(g,-124,k,46)),b2:deux(g=>cable(V(g*142,-124),V(g*w.x,w.y))+Li(V(g*w.x,w.y-9),V(g*w.x,w.y+9),'var(--metal3)',7))})}},
curlbayes:{vb:LV,d:k=>avb({bi:1,hip:V(-2,-18),le:5,ae:[206,196],f0:192,f1:44,p:{an:V(22,131),a2:V(-38,130),f2:10}},k,w=>({...plus({b0:tour(k,40,110,-160,-118)},ch.po(w,V(-118,106)))}))},
marteaucorde:{d:k=>curl({x:w=>({b0:floor(0,176)+tour(k,46,122),...ch.co(w,V(112,116))})},k)},
curlb:{d:k=>curl({x:w=>plus({b0:floor(4,120)},ch.b(w,25))},k)},
pupitre:{d:k=>pup({},k,w=>ch.b(w,20,1))},
curl21:{a:.9,b:1,d:k=>curl({x:w=>plus({b0:floor(4,120)},ch.b(w,22,1))},k)},
dragcurl:{d:k=>{const hip=V(-4,-20),S=vers(hip,0,80),s=add(S,V(-1,5)),w=mv(V(16,-14),V(20,-62),k),e=ik(s,w,45,42,1);return prof({hip,le:0,s,e,w,an:V(2,131),a2:V(-18,131),r:mix(0,-80,k),hr:2,br:biceps(s,e,k),...plus({b0:floor(4,120)},ch.b(w))})}},
curlmarteaucroise:{d:k=>curlCr(k)},
curlh:{a:1,b:1,d:k=>curl({x:w=>{const hip=V(-4,-20),s=add(vers(hip,2-4*k,80),V(-1,5)),j=1-k,e2=add(vers(s,mix(178,172,j),45),V(-14,-4)),w2=vers(e2,mix(172,38,j),42);return plus({b0:floor(4,120),w2,e2,r2:mix(0,-128,j)},{b0:haltA(w2)+haltB(w2)},ch.h1(w))}},k)},
curlconc:{d:k=>{const hip=V(-44,70),le=46,S=vers(hip,le,80),s=add(S,V(0,4)),e=vers(s,176,45),fa=mix(172,44,k),w=vers(e,fa,42);return pr({hip,le,s,e,w,an:V(34,131),a2:V(18,131),r:mix(0,-120,k),hr:24,ha:34,w2:V(26,52),e2:V(-4,30),r2:0,br:biceps(s,e,k),b0:floor(0,150),b1:siege(-80,92,72)},ch.h1(w))}},
curlpupitreh:{d:k=>uni(()=>pup({},k,w=>ch.h1(w)),{w2:V(8,44),e2:V(-20,30),r2:-60})},
curlzottman:{d:k=>curl({x:w=>plus({b0:floor(4,120),r:mix(0,-40,k)},ch.h(w))},k)},
spider:{d:k=>spid(k,w=>ch.h(w,V(-8,-5)))},
curlkb:{d:k=>curl({x:w=>plus({b0:floor(4,120)},ch.k(w,mix(0,-30,k)))},k)},
curlelastic:{d:k=>curl({x:w=>({b0:floor(4,120)+elast(V(-6,148),add(w,V(-14,-4))),b2:elast(V(12,148),w)})},k)},
mcurlass:{d:k=>pup({},k,(w,e)=>({b0:colonne2(k),b2:tube(T(e,vers(e,mix(118,-6,k)+16,24),w),7)+pulley(e.x,e.y)+poignee(w,mix(118,-6,k),13)}))},
curlpupp:{d:k=>pup({},k,w=>{const t=tige(w);return{b0:tour(k,40,126,162,122)+t[0],b2:cable(w,V(122,124))+t[1]}})},
curlallonge:{vb:BAS,d:k=>{const hip=V(-20,132),S=V(-100,132),s=V(-100,127),e=V(-56,132),w=vers(e,mix(92,-24,k),42);return pr({hip,S,le:-90,s,e,w,an:V(52,131),a2:V(66,131),o:V(4,-6),h:V(-147,128),hr:-84,r:mix(-80,-200,k),br:biceps(s,e,k),b0:floor(0,190)+tapis(-180,250)+tube('M170 150V20M140 150H196',9)+pulley(158,128)},{b2:cable(w,V(158,128))+tige(w)[1]})}},
curlpronpou:{d:k=>curlU(k,w=>({b0:floor(0,176)+tour(k,46,122),...ch.po(w,V(112,116))}))},
curlbarresp:{d:k=>spid(k,w=>ch.b(w,19,1))},
curllargeb:{vb:LV,d:k=>curlF(k,w=>({b2:barreF(w.y,0,26)}),22)},
curlstrict:{d:k=>curl({o:V(-10,-4),x:w=>plus({b0:floor(4,150)+mur(-52)},ch.b(w,24))},k)},
curlinverseh:{d:k=>curl({x:w=>plus({b0:floor(4,120),r:mix(180,60,k)},ch.h(w))},k)},
curlwaiter:{d:k=>curl({x:w=>({b0:floor(4,120),o:V(-5,-2),b2:dumb(add(w,V(4,18)),90)})},k)},
curlassis:{d:k=>curlS(k,-6,w=>ch.h(w))},
curlmartinc:{d:k=>curlS(k,-34,(w,fa)=>ch.d(w,mix(0,-128,k)))},
curlsangles:{vb:LV,d:k=>{const an=V(122,126),le=-58+mix(0,16,k),S=vers(an,le,233),hip=vers(an,le,153),kn=vers(an,le,75),s=add(S,V(0,2)),e=vers(s,mix(64,54,k),44),w=vers(e,mix(62,-50,k),42);return pr({hip,S,le,an,kn,a2:add(an,V(8,-2)),k2:add(kn,V(5,-4)),s,e,w,fr:-40,hr:le+20,ha:le+6,r:mix(-60,-170,k),br:biceps(s,e,k),b0:floor(0,176)},ch.t(w,V(70,-190)))}},
});
const pg=(c,k)=>{const hip=V(-52,68),le=c.le??30,S=vers(hip,le,80),s=add(S,V(0,4)),an=V(28,131),kn=ik(hip,an,78,75,-1),e=c.e||add(mv(hip,kn,.62),V(-2,-24)),w=c.w||add(kn,V(18,-19)),a=mix(c.a0??24,c.a1??-34,k),z=vers(add(w,V(-4,0)),90+a,9);return pr({hip,le,s,e,w,an,a2:V(42,131),o:V(6,-6),hr:16,r:mix(c.r0??40,c.r1??-50,k),br:x=>avantbras(x.e,x.w),b0:floor(0,150),b1:siege(-86,90,72)},c.ch(z,a))};
const debA=(c,k,cg)=>{const hip=V(-8,-20),S=vers(hip,1,80),s=add(S,V(0,4)),e=c.e?c.e(s):vers(s,176,44),w=c.w(s,e);return pr({hip,le:1,s,e,w,an:V(-2,131),a2:V(-20,131),o:V(-14,-4),hr:4,br:x=>avantbras(x.e,x.w),b0:floor(0,130),...c.p||{}},cg(w))};
lot('Avant-bras',{
wristcurl:{a:.9,b:1.1,d:k=>pg({ch:z=>ch.b(z,20)},k)},
curlinvez:{d:k=>curl({x:w=>plus({b0:floor(4,120),r:mix(180,60,k),br:x=>avantbras(x.e,x.w)},ch.b(w,21,1))},k)},
reversewrist:{a:.9,b:1.1,d:k=>pg({r0:120,r1:50,ch:z=>ch.h(z,V(6,-6))},k)},
farmer:{a:.7,b:.7,d:k=>marche(k,{p:{br:x=>avantbras(x.e,x.w)}},w=>ch.d(w,0,V(-10,-4)))},
hang:{a:1.8,b:1.8,vb:'-215 -225 430 403',d:k=>{const x=mix(-5,5,k),y=-84;return fa({...deb(),dos:1,S:V(x,y),Hp:V(x*.6,y+80),k:sy(V(13,y+154)).map(p=>add(p,V(-x*.4,0))),a:sy(V(11,y+206)).map(p=>add(p,V(-x,0))),E:[V(-50+x*.6,-119),V(50+x*.6,-119)],W:sy(V(58,-160)),libre:1,tor:()=>'',b0:floor(0,170)+portique,b3:avA2([V(-50+x*.6,-119),V(50+x*.6,-119)],sy(V(58,-160)))})}},
platepinch:{a:1.6,b:1.6,d:k=>debA({w:s=>add(s,V(4,83+k*2))},k,w=>({b0:plaque(add(w,V(-14,20)),25),b3:plaque(add(w,V(3,26)),25)}))},
wristroller:{a:1.4,b:1.4,d:k=>debA({e:s=>vers(s,94,44),w:s=>vers(s,90,85),p:{r:mix(-40,60,k)}},k,w=>{const y=mix(118,-20,k);return{b2:Li(add(w,V(-9,-3)),add(w,V(11,4)),M2,9)+Li(w,V(w.x,y),'#d9c7b0',3)+plaque(V(w.x,y+14),18)}})},
wristder:{a:.9,b:1.1,d:k=>debA({e:s=>vers(s,192,44),w:s=>add(s,V(-22,82)),p:{r:mix(-20,40,k)}},k,w=>{const z=add(w,V(mix(4,-8,k),mix(8,-2,k)));return ch.b(z,20)})},
wristpou:{a:.9,b:1.1,d:k=>pg({ch:z=>{const t=tige(z);return{b0:tour(k,24,124,162,122)+t[0],b2:cable(z,V(122,122))+t[1]}}},k)},
wristh:{a:.9,b:1.1,d:k=>pg({ch:z=>ch.h(z,V(6,-6))},k)},
pronosup:{a:1.1,b:1.1,d:k=>pg({a0:0,a1:0,r0:90,r1:-90,ch:z=>({b2:dumb(z,mix(0,180,k))})},k)},
farmerkb:{a:.7,b:.7,d:k=>marche(k,{p:{br:x=>avantbras(x.e,x.w)}},w=>ch.k(w,0,V(-10,-4)))},
farmertrap:{a:.7,b:.7,d:k=>marche(k,{w:(s)=>add(s,V(0,84)),p:{br:x=>avantbras(x.e,x.w)}},w=>({b0:tube(T(add(w,V(-66,-9)),add(w,V(60,-9))),6)+disc(add(w,V(-10,-6)),27),b3:tube(T(add(w,V(-60,8)),add(w,V(70,8))),7)+disc(add(w,V(6,12)),27)}))},
rackcarry:{a:.7,b:.7,d:k=>marche(k,{w:s=>add(s,V(22,-12)),p:{r:-40,o:V(12,-4),br:x=>biceps(x.s,x.e,1)}},w=>({b0:kb(add(w,V(12,-4)),-60),b2:kb(w,-70)}))},
hangserv:{a:1.8,b:1.8,vb:'-215 -225 430 403',d:k=>{const x=mix(-5,5,k),y=-60;const E=[V(-44+x*.6,-94),V(44+x*.6,-94)],W=sy(V(44,-134));return fa({...deb(),dos:1,S:V(x,y),Hp:V(x*.6,y+80),k:sy(V(13,y+154)).map(p=>add(p,V(-x*.4,0))),a:sy(V(12,y+196)).map(p=>add(p,V(-x,0))),E,W,libre:1,tor:()=>'',b0:floor(0,170)+portique,b2:deux(g=>L(`M${g*38} -168V-112M${g*50} -168V-116`,'#6aa7d8',9)),b3:avA2(E,W)})}},
gripper:{a:.7,b:.8,d:k=>debA({e:s=>vers(s,168,44),w:(s,e)=>vers(e,64,42),p:{r:-100}},k,w=>{const u=mix(13,4,k);return{b2:C(vers(w,64,20),5,M2)+Li(vers(w,64,20),add(vers(w,244,16),vers(V(0,0),154,u)),'var(--metal3)',6)+Li(vers(w,64,20),add(vers(w,244,16),vers(V(0,0),-26,u)),'var(--metal3)',6)}})},
plategrip:{a:1.6,b:1.6,d:k=>debA({w:s=>add(s,V(4,83+k*2)),p:{w2:V(-30,-18),e2:V(-48,-50)}},k,w=>({b3:plaque(add(w,V(3,26)),27)}))},
});
const avA2=(E,W)=>[0,1].map(i=>avantbras(E[i],W[i])+fist(W[i],0)).join('');
const bicA=(s,e)=>mus(pts(frame(s,e),[[.12,-12],[.4,-15],[.8,-12],[.98,-2],[.8,9],[.4,11],[.12,9]],H.g),ln(frame(s,e),[[.25,0],[.42,1.5],[.6,1.5],[.8,0]],H.g),'',limb(s,e,13*H.g,9*H.g,2.5,2.5));
const colonne2=k=>stack(-152,62,8,k,44)+cable(V(-152,58-k*44),V(-152,-160))+tube('M-178 150V-166H-134M-184 150H60',9)+pulley(-152,-166);
const curlCr=k=>{const w=mv(V(44,-6),V(4,-78),k),e=V(mix(41,43,k),-48);return un({p:{br:(s,e,i)=>i?bicA(s,e):''}},e,w,{b0:haltA(w,.3),b3:tete6(add(w,V(0,15)),12.5)+tete6(add(w,V(0,-15)),11)})};
const spid=(k,cg)=>{const hip=V(-34,60),le=46,S=vers(hip,le,80),s=add(S,V(0,4)),e=vers(s,176,45),w=vers(e,mix(174,40,k),42),b=frame(hip,S);return pr({hip,le,s,e,w,an:V(-84,128),a2:V(-98,128),kj:-1,hr:20,ha:34,o:V(-8,-5),r:mix(0,-128,k),br:biceps(s,e,k),b0:floor(0,150)+tube(`M${q(b.at(.4,-42))}L60 150M${q(b.at(.4,-42))}L-20 150M-50 150H90`,8),b1:coussin(b.at(-.05,-30),b.at(.95,-32),15)},cg(w))};
const curlS=(k,le,cg)=>{const I=incl({hip:V(-10,62),le}),s=add(I.S,V(-2,4)),e=vers(s,mix(184,178,k),45),fa=mix(176,34,k),w=vers(e,fa,42);return pr({hip:I.hip,le,s,e,w,an:V(60,131),a2:V(46,131),hr:le*.5,ha:le*.7,r:mix(0,-128,k),br:biceps(s,e,k),b0:floor(0,158),b1:I.banc},cg(w,fa))};
