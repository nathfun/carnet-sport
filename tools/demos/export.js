// Convertit les dessins en listes de tracés (tout est ramené dans le repère du cadre), pour demos.py.
// Lancé par demos.py avec osascript ; IDS et le code des dessins sont ajoutés devant.
const cmdN={M:1,L:1,C:3,Z:0};
const mul=(m,n)=>[m[0]*n[0]+m[2]*n[1],m[1]*n[0]+m[3]*n[1],m[0]*n[2]+m[2]*n[3],m[1]*n[2]+m[3]*n[3],m[0]*n[4]+m[2]*n[5]+m[4],m[1]*n[4]+m[3]*n[5]+m[5]];
const transf=s=>{let m=[1,0,0,1,0,0];for(const t of s.matchAll(/(\w+)\(([^)]*)\)/g)){const a=t[2].trim().split(/[ ,]+/).map(Number);let n;
 if(t[1]=='translate')n=[1,0,0,1,a[0],a[1]||0];else if(t[1]=='scale')n=[a[0],0,0,a[1]??a[0],0,0];else if(t[1]=='rotate'){const c=Math.cos(a[0]*Math.PI/180),d=Math.sin(a[0]*Math.PI/180);n=[c,d,-d,c,0,0];if(a.length>1)n=mul(mul([1,0,0,1,a[1],a[2]],n),[1,0,0,1,-a[1],-a[2]])}else throw Error(t[1]);m=mul(m,n)}return m};
// arc de cercle : toujours deux courbes, pour que la structure ne change jamais
const arcC=(x0,y0,r,big,sw,x,y)=>{const dx=x-x0,dy=y-y0,d=Math.hypot(dx,dy);if(d<1e-9)return[x0,y0,x0,y0,x0,y0,x,y,x,y,x,y];r=Math.max(r,d/2);const h=Math.sqrt(Math.max(0,r*r-d*d/4)),g=(big!=sw)?1:-1,cx=(x0+x)/2-g*h*dy/d,cy=(y0+y)/2+g*h*dx/d;
 let a=Math.atan2(y0-cy,x0-cx),b=Math.atan2(y-cy,x-cx);if(sw&&b<=a)b+=2*Math.PI;if(!sw&&b>=a)b-=2*Math.PI;const o=[];for(let i=0;i<2;i++){const p=a+(b-a)*i/2,q=a+(b-a)*(i+1)/2,t=4/3*Math.tan((q-p)/4);o.push(cx+r*(Math.cos(p)-t*Math.sin(p)),cy+r*(Math.sin(p)+t*Math.cos(p)),cx+r*(Math.cos(q)+t*Math.sin(q)),cy+r*(Math.sin(q)-t*Math.cos(q)),cx+r*Math.cos(q),cy+r*Math.sin(q))}return o};
const parse=d=>{const t=d.match(/[A-Za-z]|-?(?:\d+\.?\d*|\.\d+)(?:e-?\d+)?/g);let i=0,c='',x=0,y=0,sx=0,sy=0,s='',p=[];const n=()=>+t[i++];
 while(i<t.length){if(/[A-Za-z]/.test(t[i]))c=t[i++];
  if(c=='M'){x=n();y=n();sx=x;sy=y;s+='M';p.push(x,y);c='L'}else if(c=='L'){x=n();y=n();s+='L';p.push(x,y)}else if(c=='H'){x=n();s+='L';p.push(x,y)}else if(c=='V'){y=n();s+='L';p.push(x,y)}
  else if(c=='C'){const a=[n(),n(),n(),n(),n(),n()];x=a[4];y=a[5];s+='C';p.push(...a)}else if(c=='A'){const r=n();n();n();const b=n(),w=n(),X=n(),Y=n();s+='CC';p.push(...arcC(x,y,r,b,w,X,Y));x=X;y=Y}
  else if(c=='Z'){s+='Z';x=sx;y=sy}else throw Error('commande '+c)}return[s,p]};
const K=.5522847;
const ell=(x,y,a,b)=>['MCCCCZ',[x+a,y,x+a,y+b*K,x+a*K,y+b,x,y+b,x-a*K,y+b,x-a,y+b*K,x-a,y,x-a,y-b*K,x-a*K,y-b,x,y-b,x+a*K,y-b,x+a,y-b*K,x+a,y]];
const rec=(x,y,w,h,r)=>{r=Math.min(r,w/2,h/2);const c=r*(1-K),X=x+w,Y=y+h;return['MLCLCLCLCZ',[x+r,y,X-r,y,X-c,y,X,y+c,X,y+r,X,Y-r,X,Y-c,X-c,Y,X-r,Y,x+r,Y,x+c,Y,x,Y-c,x,Y-r,x,y+r,x,y+c,x+c,y,x+r,y]]};
// lit le dessin et rend la liste des tracés, avec leurs découpes et leur visibilité (0 toujours, 1 yeux ouverts, 2 yeux fermés)
const flat=h=>{const out=[],clips={},st=[{m:[1,0,0,1,0,0],c:[],v:0,o:1}];let inClip='';
 for(const g of h.matchAll(/<(\/?)([a-zA-Z]+)([^>]*?)(\/?)>/g)){const[,end,tag,rest,self]=g;if(/^(defs|linearGradient|stop)$/.test(tag))continue;const top=st[st.length-1];
  if(tag=='clipPath'){if(end)inClip='';else inClip=rest.match(/id="([^"]*)"/)[1];continue}
  if(tag=='g'){if(end)st.pop();else{const a=Object.fromEntries([...rest.matchAll(/([\w-]+)="([^"]*)"/g)].map(x=>[x[1],x[2]]));const n={m:top.m,c:top.c,v:top.v};if(a.transform)n.m=mul(top.m,transf(a.transform));if(a['clip-path'])n.c=[...top.c,clips[a['clip-path'].slice(5,-1)]];if(a['data-v'])n.v=+a['data-v'];st.push(n)}continue}
  const a=Object.fromEntries([...rest.matchAll(/([\w-]+)="([^"]*)"/g)].map(x=>[x[1],x[2]]));let s,p;
  if(tag=='path')[s,p]=parse(a.d);else if(tag=='circle')[s,p]=ell(+a.cx,+a.cy,+a.r,+a.r);else if(tag=='ellipse')[s,p]=ell(+a.cx,+a.cy,+a.rx,+a.ry);else if(tag=='rect')[s,p]=rec(+a.x,+a.y,+a.width,+a.height,+a.rx);else throw Error(tag);
  const m=a.transform?mul(top.m,transf(a.transform)):top.m,P=[];for(let i=0;i<p.length;i+=2)P.push(m[0]*p[i]+m[2]*p[i+1]+m[4],m[1]*p[i]+m[3]*p[i+1]+m[5]);
  if(inClip){clips[inClip]=[s,P];continue}
  if(tag=='ellipse'&&a.rx=='0')continue;
  const o=a.opacity==null?1:+a.opacity,z=Math.hypot(m[0],m[1]);
  if((a.fill??'#000')!='none')out.push({s,p:P,t:0,col:a.fill,w:0,o,c:top.c,v:top.v,d:0});
  if(a.stroke)out.push({s,p:P,t:1,col:a.stroke,w:+a['stroke-width']*z,o,c:top.c,v:top.v,d:a['stroke-dasharray']?1:0});}
 return out};
const sig=l=>l.map(e=>[e.s,e.t,e.col,e.v,e.d,e.c.map(x=>x[0]).join('+')].join('|')).join('\n');
const vec=l=>l.flatMap(e=>[...e.p,...e.c.flatMap(x=>x[1])]);
const res=IDS.map(id=>{const e=EX[id],ref=flat(pose(id,.37,0,0,0)),S=sig(ref);
 const take=(k,v,ef)=>{const l=flat(pose(id,k,v,ef,0));if(sig(l)!=S){const A=S.split('\n'),B=sig(l).split('\n'),i=B.findIndex((x,j)=>x!=A[j]);throw Error(id+' : la structure change à '+k+' ; '+A.length+'/'+B.length+' '+A[i]+' -> '+B[i])}return l};
 const N=NODES,ks=[...Array(N)].map((_,j)=>(1-Math.cos(Math.PI*(j+.5)/N))/2),r=a=>a.map(x=>Math.round(x*1000)/1000);
 return{id,qui:e.qui||'homme',nom:e.nom,ecc:e.cy?2:e.ecc?1:0,a:e.a,b:e.b,vb:(e.vb||VB).split(' ').map(Number),
  el:ref.map(x=>({s:x.s,t:x.t,col:x.col,w:x.w,v:x.v,d:x.d,c:x.c.map(y=>y[0])})),op:ref.map(x=>x.o),op1:take(.37,0,1).map(x=>x.o),
  base:ks.map(k=>r(vec(take(k,0,0)))),ef:ks.map(k=>r(vec(take(k,0,1)))),v:ks.map(k=>r(vec(take(k,.2,0)))),
  test:[...Array(33)].map((_,i)=>r(vec(take(i/32,0,0))))}});
JSON.stringify(res)
