// ---- constructeurs : un personnage de profil (prof) ou de face / de dos (av) à partir de quelques points ----
const ALERTE=new Map(),loin=(n,a,b,m)=>{const d=Math.hypot(a.x-b.x,a.y-b.y)-m,i=NOW+' '+n;if(d>1.5&&d>(ALERTE.get(i)||0))ALERTE.set(i,Math.round(d))};
const vers=(p,a,l)=>add(p,dir(a),l);
// autres muscles de profil
const bande=(b,p,sep,hi,corps,g=1)=>mus(pts(b,p,g),sep.map(l=>ln(b,l,g)).join(''),hi?ln(b,hi,g):'',corps);
const buste=(h,S)=>H.f?limb(h,S,19,18,-4,-2)+limb(frame(h,S).at(.55,0),S,16.2,18,.3,1.5,2):limb(h,S,20,22,-2,1);
const brasP=(s,e)=>limb(s,e,14*H.g,9.5*H.g,1,3);
const triceps=(s,e)=>bande(frame(s,e),[[.12,-17],[.3,-25],[.6,-26],[.86,-20],[.98,-9],[.9,0],[.7,3],[.42,2.5],[.22,-3]],[[[.3,-5],[.5,-5],[.68,-4],[.86,-4]]],[[.36,-10],[.47,-10.5],[.58,-10],[.7,-8.5]],brasP(s,e),H.g);
const delto=(s,e)=>bande(frame(s,e),[[-.45,0],[-.35,16],[-.05,24],[.25,20],[.46,9],[.55,1],[.44,-7],[.22,-19],[-.05,-24],[-.35,-16]],[[[-.2,5],[.05,6],[.26,4],[.46,1]],[[-.18,-6],[.05,-7],[.26,-5],[.44,-1]]],[[-.12,9.5],[.02,10.5],[.14,10],[.25,8]],brasP(s,e),H.g);
const mollet=(k,a)=>{const x=H.f?.94:1;return bande(frame(k,a),[[.02,-6],[.14,-26],[.36,-30],[.55,-22],[.66,-9],[.52,1],[.28,3],[.1,1]],[[[.12,-7],[.28,-9],[.42,-8],[.56,-6]]],[[.16,-13],[.26,-15.5],[.36,-15],[.45,-12]],H.f?limb(k,frame(k,a).at(.74,0),13*x,10.2,1.5,5.5,1):limb(k,a,13*x,8*x,1,9*x))};
const ischio=(h,k)=>bande(frame(h,k),[[.1,-6],[.24,-28],[.55,-30],[.85,-22],[1,-9],[.88,-3],[.62,0],[.32,0]],[[[.25,-8],[.45,-9],[.65,-8],[.88,-7]]],[[.35,-15],[.46,-15.5],[.58,-14.5],[.7,-12.5]],cuisse(h,k));
const fesse=(h,S,k)=>bande(frame(h,S),[[.3,6],[.27,28],[.02,34],[-.3,30],[-.42,8],[-.2,-6],[.08,-7]],[[[-.2,4],[-.08,8],[.06,9],[.2,7]]],[[-.1,14],[-.02,16],[.07,16.5],[.16,15]],`${limb(h,frame(h,k).at(.4,0),22,21,2,2)}${limb(h,add(h,V(.1,.1)),21,21)}`);
const lombes=(h,S)=>bande(frame(h,S),[[.04,8],[.08,30],[.35,32],[.66,28],[.74,12],[.5,7],[.2,4]],[[[.14,11],[.3,12],[.46,12.5],[.64,14]]],[[.2,15],[.3,16],[.4,16.5],[.5,17]],buste(h,S),H.g);
const hautDos=(h,S)=>bande(frame(h,S),[[.5,30],[.7,34],[.95,32],[1.2,22],[1.16,8],[.95,3],[.72,6],[.58,14]],[[[.62,18],[.76,13],[.9,9],[1.05,9]]],[[.72,17.5],[.82,17.5],[.92,17],[1,15]],buste(h,S),H.g);
const abdos=(h,S,m)=>{const b=frame(h,S),c=buste(h,S);return bande(b,[[.14,-10],[.18,-30],[.45,-32],[.76,-30],[.8,-13],[.6,-6],[.3,-5]],[[[.32,-22],[.32,-16],[.33,-11],[.35,-5]],[[.48,-22],[.48,-16],[.49,-11],[.5,-5]],[[.64,-24],[.63,-17],[.63,-12],[.64,-6]]],[[.37,-15.5],[.4,-16],[.42,-16],[.45,-15.500]],c,H.g)};
// buste enroulé : deux segments, hip -> m -> S
const enroule=(h,m,S)=>{const g=H.f;return P(limb(h,m,g?18.500:20.5,g?16.5:21),g?H.sk:H.top)+P(limb(m,S,g?16.5:21,g?17.5:22),H.top)+P(moon(frame(m,S),1,g?16:20.5,g?17:21.5,0),H.top2)};
const abdosE=(h,m,S)=>{const a=frame(h,m),b=frame(m,S),g=H.f?.84:1,A=(t,s)=>a.at(t,s*g),B=(t,s)=>b.at(t,s*g),sil=limb(h,m,20.5*g,21*g)+limb(m,S,21*g,22*g),dd=(f1,t)=>`M${q(f1(t,-24))}L${q(f1(t,-6))}`;return mus([A(.35,-8),A(.3,-32),A(.8,-32),B(.3,-32),B(.72,-32),B(.78,-12),B(.4,-5),A(.85,-3)],dd(A,.72)+dd(B,.12)+dd(B,.46),'',sil)};
// profil. Champs : hip, le (angle du buste) ou S, an/a2 (chevilles), w (main), r (rotation main), tor/jb/br (muscles), b0..b3 (matériel, du fond vers l'avant)
let UNI=null; // un seul bras travaille : position de l'autre
const uni=(fn,x)=>{UNI=x;try{return fn()}finally{UNI=null}};
const prof=c=>{if(UNI)c={...c,...UNI};
 const hip=c.hip,S=c.S||vers(hip,c.le,80),an=c.an,a2=c.a2||add(an,V(-16,0)),kn=c.kn||ik(hip,an,78,75,c.kj||-1),k2=c.k2||ik(hip,a2,78,75,c.kj||-1);
 const s=c.s||add(S,V(0,4)),w=c.w,l=c.l||1,aj=c.aj||1,e=c.e||ik(s,w,44*l,42*l,aj),o=c.o||V(-15,-5),w2=c.w2||add(w,o),e2=c.e2||(c.w2?ik(add(s,o),w2,44,42,aj):add(e,o)),hr=c.hr??c.le*.4,h=c.h||headAt(S,c.ha??c.le*.5,hr),r=c.r||0;
 if(!c.e)loin('bras',s,w,86*l);if(!c.kn)loin('jambe',hip,an,153);if(!c.k2)loin('jambe2',hip,a2,153);if(c.kn&&c.an)loin('tibia',kn,an,75);
 const x={hip,S,an,kn,s,e,w,h},F=y=>typeof y=='function'?y(x):y||'';
 return F(c.b0)+armF(add(s,o),e2,w2,c.r2??r)+F(c.b1)+shoe(a2,c.f2??c.fr??0,1)+leg(hip,k2,a2,1)+tip(hip,k2,1)+neck(S,h,hr,c.le)+(c.m?enroule(hip,c.m,S):torso(hip,S))+F(c.tor)+shoe(an,c.fr||0)+leg(hip,kn,an)+pelvis(hip,c.m||S)+tip(hip,kn)+hem(hip,kn)+F(c.jb)+head(h,hr)+F(c.b2)+arm(s,e,w,r,F(c.br))+F(c.b3)};
// ---- de face ou de dos ----
const SW=()=>H.f?25:35;
const sym=(b,l)=>loop([...l.map(a=>b.at(a[0],a[1])),...l.slice().reverse().map(a=>b.at(a[0],-a[1]))]);
const busteA=b=>sym(b,H.f?[[-.05,18],[.12,17],[.32,14],[.55,18],[.74,23.5],[.88,26],[.98,23.5],[1.05,13],[1.12,7.5]]:[[-.05,17],[.15,17],[.34,18.5],[.55,26],[.74,33.5],[.88,37],[.99,34],[1.07,19],[1.14,10]]);
const deux=fn=>fn(1)+fn(-1);
const bA=(b,g,p,sep,hi)=>{const x=H.f?.72:1,z=l=>l.map(a=>[a[0],a[1]*g*x]);return mus(pts(b,z(p)),sep.map(l=>ln(b,z(l))).join(''),hi?ln(b,z(hi)):'',busteA(b))};
const pecsA=b=>deux(g=>bA(b,g,[[.96,1.2],[1.01,16],[.97,32],[.84,37],[.7,33],[.61,20],[.6,7],[.65,1.2]],[[[.73,5],[.75,14],[.8,23],[.89,31]]],[[.87,9],[.9,14],[.9,19],[.88,24]]));
const pecsHaut=b=>deux(g=>bA(b,g,[[1,1.2],[1.04,16],[.98,32],[.86,36],[.77,28],[.73,14],[.74,1.2]],[[[.83,5],[.85,14],[.88,22],[.93,30]]],[[.93,9],[.955,14],[.955,19],[.935,24]]));
const dosA=b=>deux(g=>bA(b,g,[[.86,16],[.9,42],[.62,42],[.34,24],[.14,5],[.3,2.5],[.55,2.5],[.74,7]],[[[.3,8],[.48,13],[.66,21],[.82,29]],[[.5,7],[.6,11],[.7,16],[.8,21]]],[[.5,18],[.58,21.5],[.67,25.5],[.75,29]]));
const trapA=(b,u)=>mus([[1.4,0],[1.36,8],[1.17,13],[1.04,34],[.92,26],[.64,5],[.48,0],[.64,-5],[.92,-26],[1.04,-34],[1.17,-13],[1.36,-8]].map(a=>b.at(a[0]+(a[0]>1&&a[0]<1.2?u*.05:0),a[1]*(H.f?.74:1))),ln(b,[[1.35,0],[1.1,0],[.8,0],[.58,0]])+ln(b,[[1.16,5],[1.05,9],[.99,14],[.97,20]])+ln(b,[[1.16,-5],[1.05,-9],[.99,-14],[.97,-20]]),'');
const oblA=(b,g)=>bA(b,g,[[.04,26],[.3,30],[.58,38],[.64,24],[.5,13],[.24,9],[.07,11]],[[[.22,10],[.3,13],[.38,16],[.46,20]],[[.38,10],[.46,13],[.53,17],[.6,22]]]);
const abdA=b=>mus([[.08,9],[.3,11],[.58,12],[.64,5],[.64,-5],[.58,-12],[.3,-11],[.08,-9],[.04,0]].map(a=>b.at(...a)),ln(b,[[.62,0],[.4,0],[.2,0],[.06,0]])+[.24,.38,.51].map(t=>ln(b,[[t,9],[t-.01,3],[t-.01,-3],[t,-9]])).join(''),'',busteA(b));
const deltA=(s,e)=>mus(pts(frame(s,e),[[-.45,0],[-.35,16],[-.05,22],[.25,20],[.48,9],[.6,0],[.48,-9],[.25,-20],[-.05,-22],[-.35,-16]],H.g),ln(frame(s,e),[[-.15,5],[.08,6],[.28,4.5],[.48,1]],H.g)+ln(frame(s,e),[[-.15,-5],[.08,-6],[.28,-4.5],[.48,-1]],H.g),'',limb(s,e,13*H.g,9*H.g,2.5,2.5));
const teteDos=(h,r)=>`<g transform="translate(${q(h)}) rotate(${f(r)}) scale(${H.f?.54:.56})"><ellipse cx="-37" cy="4" rx="7" ry="11" fill="${H.sh}"/><ellipse cx="37" cy="4" rx="7" ry="11" fill="${H.sh}"/>${P('M-30 6C-28 34 -14 46 0 46C14 46 28 34 30 6Z',H.sk)}${P('M-37 6C-44 -40 -22 -64 0 -64C22 -64 44 -40 37 6C33 20 22 28 0 28C-22 28 -33 20 -37 6Z',H.hair)}${L('M-24 -36C-14 -50 6 -54 18 -46M-28 -16C-22 -26 -16 -30 -8 -32','#ffffff2e',2.6)}${H.coif=='chignon'?`<circle cx="0" cy="-60" r="18" fill="${H.hair}"/>`+L('M-10 -68C-5 -74 5 -74 10 -68','#ffffff2e',2.4):''}${H.coif=='queue'?P('M-11 -26C-18 0 -14 40 0 62C14 40 18 0 11 -26Z',H.hair)+L('M-4 -10C-6 10 -5 28 0 44','#ffffff2e',2.4)+L('M-10 -26H10',trim,6):''}${H.f?L('M-33 -30C-18 -44 18 -44 33 -30',trim,5):''}</g>`;
const chaussA=(p,r=0)=>`<g transform="translate(${q(p)}) rotate(${r})">${P('M-9 -9C-10 1 -14 9 -12 16C-8 20 8 20 12 16C14 9 10 1 9 -9Z',H.low)}${P('M-11 11C-6 7 6 7 11 11L12 16C8 20 -8 20 -12 16Z','#ffffff','opacity=".18"')}${L('M-4 -3H4M-5 1.500H5M-5 6H5','#fff',1.8)}${L('M-11 17.500C-5 20 5 20 11 17.500','#f6ede6',3)}${L('M-11 20C-5 22 5 22 11 20',trim,2.4)}</g>`;
const jambeA=(h,k,a,g,dos)=>{const x=H.f?.92:1,t=frame(h,k),m=frame(k,a),l=H.f?H.low:H.sk,l2=H.f?'#00000026':H.sh;
 return P(limb(k,H.f?m.at(.76,0):a,11.6*x,H.f?8.6:7.2,4,4,H.f?1:0),l)+P(moon(m,-1,11.6*x,7.2*x,4,.02,H.f?.74:.98),l2,H.f?'':'opacity=".5"')+(H.f?P(limb(m.at(.74,0),a,8,7.4),H.sk)+Li(m.at(.75,8.6),m.at(.75,-8.6),trim,2.4):'')+P(limb(h,k,16.8*x,11.8*x,2.5,2.5),l)+P(moon(t,-1,16.8*x,11.8*x,2.5),l2,H.f?'':'opacity=".5"')
 +(dos?L(`M${q(add(k,V(-6,1)))}C${q(add(k,V(-2,3)))} ${q(add(k,V(2,3)))} ${q(add(k,V(6,1)))}`,H.f?'#00000030':H.sh,2):L(`M${q(add(k,V(-6,4)))}C${q(add(k,V(-3,8)))} ${q(add(k,V(3,8)))} ${q(add(k,V(6,4)))}`,H.f?'#00000030':H.sh,2))
 +P(limb(m.at(.87,0),a,7.6,8,0,0,2),'#f6ede6')};
const hanches=(b,hs,ks,as)=>P(sym(b,H.f?[[-.2,14],[-.09,20],[.07,19],[.26,14.8]]:[[-.2,14],[-.09,21],[.08,19.5],[.18,17.5]]),H.low)+(H.f?Li(b.at(.27,14),b.at(.27,-14),trim,3):as?'':hs.map((h,i)=>{const t=frame(h,ks[i]),z=mix(.7,.42,Math.max(0,Math.min(1,(t.l-41)/8)));return P(limb(h,t.at(z,0),18,17.2,1,1,1),H.low)+Li(t.at(z,16.8),t.at(z,-16.8),trim,3.2)}).join('')+L(`M${q(b.at(.02,0))}L${q(b.at(-.16,0))}`,H.low2,2.4));
const busteAv=(b,dos)=>{const d=busteA(b),M=l=>deux(g=>L(line(b,l.map(a=>[a[0],a[1]*g])),H.f?H.top2:H.top2,1.9)),deco=(l)=>P(sym(b,l),H.sk);
 if(!H.f)return P(d,H.top)+P(moon(b,-1,17,34,0,.06,.86),H.top2)+(dos?deco([[1.02,8],[1.13,11],[1.2,8]])+L(`M${q(b.at(.9,0))}L${q(b.at(.2,0))}`,H.top2,1.8)+M([[.86,9],[.78,16],[.7,17],[.62,12]])
  :deco([[.93,5],[1.02,11],[1.12,12],[1.18,8]])+deux(g=>L(`M${q(b.at(1.1,g*13.5))}C${q(b.at(.98,g*12))} ${q(b.at(.92,g*8))} ${q(b.at(.92,0))}`,trim,3))+M([[.7,31],[.61,22],[.6,9],[.65,1]])+L(`M${q(b.at(.86,0))}L${q(b.at(.2,0))}`,H.top2,1.8)+M([[.47,3],[.46,7],[.47,10],[.49,13]])+M([[.33,3],[.32,6],[.33,9],[.35,11]]));
 return P(d,H.sk)+P(moon(b,-1,14,19,0,.1,.6),H.sh,'opacity=".6"')+(dos?L(`M${q(b.at(.48,0))}L${q(b.at(.3,0))}`,H.sh,1.8):L(`M${q(b.at(.48,0))}L${q(b.at(.36,0))}`,H.sh,1.8)+C(b.at(.32,0),1.4,H.sh))+P(sym(b,[[.53,16.5],[.7,22.5],[.84,23.5],[.93,17],[1.05,14],[1.05,9.5],[.92,7],[.86,3]]),H.top)+(dos?'':M([[.7,19],[.605,15],[.6,5],[.68,1]]))+Li(b.at(.53,16.8),b.at(.53,-16.8),trim,3)};
// bras vu de face : épaule ronde mais moins large que le buste
const brasA=(s,e,h,r,mid='')=>{const g=H.g,u=frame(s,e),m=frame(e,h);return P(limb(e,h,9.4*g,6.8*g,3,3),H.sk)+P(moon(m,-1,9.4*g,6.8*g,3),H.sh,'opacity=".5"')+P(limb(s,e,13*g,9*g,2.5,2.5),H.sk)+P(moon(u,-1,13*g,9*g,2.5),H.sh,'opacity=".5"')+(mid||(z=>L(`M${q(u.at(.3,-9*g*z))}C${q(u.at(.3+.18*z,-4*g*z))} ${q(u.at(.3+.18*z,4*g*z))} ${q(u.at(.3,9*g*z))}`,H.sh,2,'opacity=".7"'))(Math.max(0,Math.min(1,(u.l-18)/8))))+watch(e,h)+fist(h,r)};
// av : S, Hp (bassin), k/a (genoux, chevilles, [gauche écran, droite]), E/W/r (coudes, mains, rotations), dos, dv (bras derrière le buste), tor (muscles), br (muscle par bras)
const av=c=>{const b=frame(c.Hp,c.S),wd=SW(),up=c.up||0,sh=[1,-1].map(g=>add(b.at(.92,g*wd),b.u,up)),hs=[1,-1].map(g=>b.at(-.04,g*(H.f?9.5:9.2))),hd=c.h||add(c.S,b.u,H.f?43:45),r=c.r||[0,0],F=y=>typeof y=='function'?y({b,sh}):y||'';
 const bras=[0,1].map(i=>{H.nw=i==0?0:1;const x=brasA(sh[i],c.E[i],c.W[i],r[i],c.br?c.br(sh[i],c.E[i],i):'');H.nw=0;return x});
 if(!c.libre)[0,1].forEach(i=>{const d1=Math.hypot(sh[i].x-c.E[i].x,sh[i].y-c.E[i].y),d2=Math.hypot(c.W[i].x-c.E[i].x,c.W[i].y-c.E[i].y);if(d1>47||d2>45)ALERTE.set(NOW+' bras face',Math.round(Math.max(d1,d2)))});
 const jb=[0,1].map(i=>chaussA(c.a[i],c.fr?c.fr[i]:(i?-8:8))+jambeA(hs[i],c.k[i],c.a[i],i?-1:1,c.dos)).join(''),dv=c.dv||[0,0],cou=P(limb(add(c.S,b.u,2),add(hd,b.u,-14),13.5*H.g,11.5*H.g),c.dos?H.sk:H.sh),tt=c.dos?teteDos(hd,c.hr||0):head(hd,c.hr||0);
 return F(c.b0)+(dv[0]?bras[0]:'')+(dv[1]?bras[1]:'')+(c.assis?'':jb)+(c.dos?'':cou)+busteAv(b,c.dos)+(c.dos?cou:'')+F(c.tor)+hanches(b,hs,c.k,c.assis)+F(c.b1)+(c.assis?jb+hanchesA(hs,c.k):'')+tt+F(c.b2)+(dv[0]?'':bras[0])+(dv[1]?'':bras[1])+F(c.b3)};
const hanchesA=(hs,ks)=>H.f?'':hs.map((h,i)=>{const g=i?1:-1,k=ks[i],y=k.y+5,a=V(k.x+g*14.5,y),z=V(k.x-g*13.5,y);return P(`M${q(V(h.x-g*9.4,h.y-19))}L${q(V(h.x+g*7,h.y-18))}C${q(V(k.x+g*9,h.y-16))} ${q(V(k.x+g*18,k.y-16))} ${q(a)}L${q(z)}C${q(V(k.x-g*15,k.y-3))} ${q(V(h.x-g*4,h.y+17))} ${q(V(h.x-g*9.4,h.y+15))}Z`,H.low)+Li(a,z,trim,3.2)+L(`M${q(V(k.x-g*4,y-7))}C${q(V(k.x-g*6,k.y-10))} ${q(V(h.x+g*6,h.y+8))} ${q(V(h.x+g*2,h.y+4))}`,H.low2,2)}).join('');
// arc de cercle rigide entre deux points, d = distance du pivot (le signe choisit le côté)
const arc=(a,b,d)=>{const m=mv(a,b,.5),fr=frame(a,b),pv=add(m,fr.n,d),A=p=>Math.atan2(p.y-pv.y,p.x-pv.x);let a0=A(a),a1=A(b);while(a1-a0>Math.PI)a1-=2*Math.PI;while(a1-a0<-Math.PI)a1+=2*Math.PI;const R0=Math.hypot(a.x-pv.x,a.y-pv.y);return{pv,at:(k,r=1)=>V(pv.x+Math.cos(mix(a0,a1,k))*R0*r,pv.y+Math.sin(mix(a0,a1,k))*R0*r)}};
// ---- matériel ----
const tube=(d,w=9)=>L(d,M1,w)+L(d,HI,1.6,'transform="translate(-1.500 -1.500)"');
const T=(...p)=>'M'+p.map(q).join('L');
const coussin=(a,b,w=15)=>Li(a,b,M2,w)+(()=>{const k=frame(a,b);return Li(k.at(.04,w*.24),k.at(.96,w*.24),HI,w*.24)+Li(k.at(.08,-w*.27),k.at(.92,-w*.27),'#00000026',1.4,'stroke-dasharray="3 4"')})();
const cable=(a,b)=>Li(a,b,M2,2.4);
const rouleau=(p,r=11)=>C(p,r,M2)+C(add(p,V(-r*.25,-r*.25)),r*.45,HI)+C(p,2.6,'var(--metal3)');
const poignee=(p,a=0,l=17)=>Li(vers(p,a,l),vers(p,a,-l),'var(--metal3)',8);
// haltère vu un peu de biais : une tête derrière la main, l'autre devant
const tete6=(p,r)=>{const h=(o,k,c)=>P('M'+[0,1,2,3,4,5].map(i=>q(V(p.x+o+Math.cos((i*60+30)*rad)*r*k*.92,p.y+o*.3+Math.sin((i*60+30)*rad)*r*k))).join('L')+'Z',c,`stroke="${c}" stroke-width="3" stroke-linejoin="round"`);return h(-5,1,'var(--metal3)')+h(0,1,M1)+h(0,.62,M2)+h(.4,.4,M1)};
const haltA=(w,x=1)=>Li(add(w,V(-15*x,-5)),w,M2,5.5)+tete6(add(w,V(-17*x,-5.5)),12),haltB=(w,x=1)=>Li(w,add(w,V(13*x,4)),M2,5.5)+tete6(add(w,V(16*x,5)),12.5);
const tour=(k,up,y,x=158,px=118)=>tube(`M${x+24} 150V-170H${px}V${y}`,9)+tube(`M${x-34} 150H${x+34}`,8)+stack(x,62,8,k,up)+cable(V(x,58-k*up),V(x,-164))+pulley(x,-164)+pulley(px,y);
const tige=(w)=>[Li(add(w,V(-22,-7)),w,'var(--metal3)',7.5)+Li(add(w,V(-22,-7)),w,M2,5),Li(w,add(w,V(19,6)),'var(--metal3)',7.5)+Li(w,add(w,V(19,6)),M2,5)+Li(add(w,V(2,0)),add(w,V(18,5)),HI,1.4)];
const siege=(x,y,w)=>tube(`M${x+w/2} ${y+10}V150M${x+w/2-26} 150H${x+w/2+26}`,8)+foot(x+w/2-24,x+w/2+24)+pad(x,y,w,14);
const ajoute=o=>Object.assign(EX,o);
