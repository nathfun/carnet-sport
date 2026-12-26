// Accueil : une seule boucle lit le défilement et fait avancer chaque scène. Puis la navigation entre les pages.
{
const {$,$$,still,esc,fr,borne,flame,exo,anime,dess,parId,barre,corps,touche,G,REC,MOI,pages}=B;
const doux=x=>x*x*(3-2*x),ent=(p,a,b)=>doux(borne((p-a)/(b-a))),mel=(a,b,t)=>a+(b-a)*t;
// ---- le film : le téléphone de l'accueil devient la séance ----
$('#jrs').innerHTML=[...'LMMJVSD'].map((d,i)=>`<span>${d}<i class="${i==0||i==2?'y':i==4?'n':''}">${i==4?'25':''}</i></span>`).join('');barre($('#b0'),0,18,96,'');
flame('#mascotte','fier',{rod:'#ffe9d9',view:'-112 -80 224 150',label:'Braizy soulève une barre'});
const SE=[['bench','60 kg',8,'57,5 kg × 8'],['tract','Poids du corps',8,'7 répétitions'],['milit','18 kg',10,'18 kg × 9'],['rowb','50 kg',10,'47,5 kg × 10'],['lath','8 kg',15,'8 kg × 13'],['curlez','25 kg',12,'25 kg × 11']];
$('#dm').innerHTML=exo('bench');const dm=$('#dm svg');anime($('#dm'));
let fait=-1;const seance=n=>{if(n==fait)return;fait=n;const i=Math.min(5,Math.floor(n/3)),s=SE[i],d=n-i*3,fini=n>=18;$('#nom').textContent=parId[s[0]].n;$('#fois').textContent='La dernière fois : '+s[3];
 $('#rows').innerHTML=[0,1,2].map(k=>`<div class="r ${k<d?'k':k==d?'c':''}"><span>${k+1}</span><b>${s[1]} × ${s[2]}</b><i></i></div>`).join('');$('#val').textContent=fini?'Séance terminée':'Valider la série '+(d+1);if(fini)$('#der').textContent='18 séries, 52 minutes';barre($('#b1'),n,18,70,n+'/18');
 if(dm.dataset.id!=s[0]){dm.dataset.id=s[0];dm.setAttribute('viewBox',EX[s[0]].vb||VB);dess(dm,.8)}};
// ordre du film : 0 à .16 accueil, puis dix-huit séries jusqu'à .9
const D0=.2,D1=.9,film=$('#film'),tel=$('#tel'),T=[0,1,2,3,4].map(i=>$('#t'+i)),FE=[[-1,.115],[.145,.36],[.38,.55],[.57,.76],[.79,2]],fm=$('#mascotte');
$('#val').onclick=()=>{if(simple())return seance(fait>=18?0:fait+1);const r=film.offsetHeight-innerHeight,n=fait>=18?0:fait+1;scrollTo({top:film.offsetTop+r*(D0+(D1-D0)*(n+.02)/18),behavior:'smooth'})};
const simple=()=>still.matches;
const joueFilm=p=>{const L=innerWidth,H=innerHeight-68,mob=L<940,e1=Math.min(1,(H-(mob?250:50))/752),e0=mob?Math.min(.86,(H-20)/752):Math.min(1.06,(H+130)/752),z=ent(p,.02,.17),e=mel(e0,e1,z);
 const x0=mob?0:Math.min(360,L*.26),x=mob?0:x0,y0=mob?H*.5:(752*e0-H)/2+54,y1=mob?(H-752*e1)/2-10:0;tel.style.transform=`translate(-50%,-50%) translate(${x}px,${mel(y0,y1,z)}px) scale(${e}) rotate(${mel(mob?0:3,0,z)}deg)`;
 const a=ent(p,.1,.17);$('#ea').style.opacity=1-a;$('#eb1').style.opacity=a;$('#ea').style.pointerEvents=a>.5?'none':'';$('#eb1').style.pointerEvents=a>.5?'':'none';
 const m=ent(p,.02,.13),fi=ent(p,.86,.93);if(mob)fm.style.transform=`translate(0,${34+mel(y0,y1,z)-376*e-50}px) scale(${mel(1,.6,m)})`;else fm.style.transform=`translate(${mel(x0-(L<1250?235:300),x0-262,m*(1-fi))}px,${mel(H*.34,H*.62,m*(1-fi))}px) scale(${mel(L<1250?.82:1,.7,m*(1-fi))})`;fm.style.opacity=mob?1-m:1-m+fi;
 T.forEach((t,i)=>{const[a,b]=FE[i],o=(i?ent(p,a-.02,a+.025):1)*(i<4?1-ent(p,b,b+.03):1);t.style.opacity=o;t.style.visibility=o<.01?'hidden':'';t.style.transform=`translateY(${i&&p<a+.03?(1-ent(p,a-.02,a+.03))*46:p>b?-ent(p,b,b+.04)*46:0}px)`});
 const n=Math.floor(borne((p-D0)/(D1-D0))*18);seance(n);if(n<18){const q=borne((p-D0)/(D1-D0))*18%1,s=Math.round(90*(1-q));$('#der').textContent=n?`Repos : ${Math.floor(s/60)}:${String(s%60).padStart(2,'0')}`:'Exercice 1 sur 6'}};
// ---- la phrase qui s'allume ----
$('#phrase').innerHTML=$('#phrase').textContent.split(' ').map(m=>`<span>${m}</span>`).join(' ');const MO=$$('#phrase span'),joueMots=p=>MO.forEach((m,i)=>m.style.opacity=.16+.84*borne((p*1.25-.05)*MO.length-i));
// ---- deux rangées d'exercices ----
const RA=[['bench','tract','smithsq','lath','souleve','curlez','mhip','pullh'],['rowb','milit','couchh','dips','goblet','minclp','rameur','planche']].map(l=>l.filter(i=>EX[i]));
RA.forEach((l,i)=>{const r=$('#ra'+(i+1));r.innerHTML=[...l,...l.slice(0,4)].map((id,k)=>`<a class="ex" href="#exercices/${id}" ${k>=l.length?'tabindex="-1" aria-hidden="true"':''}>${exo(id)}<b>${esc(parId[id].n)}</b><span>${parId[id].m}</span></a>`).join('');anime(r)});
const joueRails=p=>{$('#ra1').style.transform=`translateX(${-p*700}px)`;$('#ra2').style.transform=`translateX(${-900+p*700}px)`};
// ---- récupération ----
const CAS=[['Lendemain de jambes',{Quadriceps:1,Fessiers:1,Ischios:1,Mollets:1,Biceps:2,'Épaules':2},"Ta séance jambes d'hier. Le haut du corps, lui, est prêt."],['Après une sortie vélo',{Quadriceps:1,Mollets:1,Dos:2,Pecs:2},'Ta sortie vélo compte aussi : elle a surtout pris dans les quadriceps et les mollets.'],['Après le haut du corps',{Pecs:1,Dos:1,Triceps:1,'Épaules':1,Mollets:2,Ischios:2},'Ta séance haut du corps. Les jambes sont prêtes.']];
let ca=-1;const cv=$('#corps'),dire=m=>{const s=m&&CAS[ca][1][m];$('#mus').innerHTML=m?`<b>${m}</b><p>${s==1?CAS[ca][2].split('.')[0]+'. Mieux vaut attendre encore un peu.':s==2?'Moins travaillé que le reste ces 7 derniers jours. Bonne occasion de rééquilibrer.':"En forme. Rien n'empêche de travailler aujourd'hui."}</p>`:`<b>${CAS[ca][0]}</b><p>${CAS[ca][2]}</p>`};
let fond;const cas=i=>{if(i==ca)return;const de=ca<0?{}:CAS[ca][1],vers=CAS[i][1];ca=i;$$('#cas button').forEach((b,k)=>b.setAttribute('aria-pressed',k==i));dire();clearInterval(fond);const col=t=>{const c={};for(const m of G){const a=de[m],b=vers[m];if(!a&&!b)continue;const A=a==1?REC:a?MOI:[214,210,216],Z=b==1?REC:b?MOI:[214,210,216];c[m]=A.map((v,n)=>v+(Z[n]-v)*t)}return c};
 if(still.matches)return corps(cv,Object.fromEntries(Object.entries(vers).map(([m,s])=>[m,s==1?REC:MOI])),1);let k=0;fond=setInterval(()=>{k++;if(k>=8){clearInterval(fond);corps(cv,Object.fromEntries(Object.entries(vers).map(([m,s])=>[m,s==1?REC:MOI])),1)}else corps(cv,col(doux(k/8)),2)},45)};
$('#cas').innerHTML=CAS.map((c,i)=>`<button data-i="${i}">${c[0]}</button>`).join('');const rc=$('#recuperation');$('#cas').onclick=e=>{const i=e.target.dataset.i;if(!i)return;if(simple())return cas(+i);scrollTo({top:rc.offsetTop+(rc.offsetHeight-innerHeight)*(+i+.5)/3,behavior:'smooth'})};
cv.onclick=e=>dire(touche(cv,e));cas(0);
const joueCorps=p=>{cas(Math.min(2,Math.floor(p*3)));cv.style.transform=`scale(${mel(.94,1.03,p)})`};
// ---- l'assiette ----
const REPAS=[['🥣','Petit-déjeuner','Porridge banane',620],['🍗','Déjeuner','Bol poulet, riz, brocoli',860],['🍎','Collation','Skyr et fruits',310],['🐟','Dîner','Cabillaud, lentilles',790]];
$('#pl').innerHTML=REPAS.map(r=>`<div><i>${r[0]}</i><span><b>${r[1]}</b>${r[2]}</span><em>${r[3]} kcal</em></div>`).join('');
$('#an').innerHTML=`<svg viewBox="0 0 200 200" role="img" aria-label="Exemple de journée : 2 580 kcal"><g fill="none" stroke-width="20" transform="rotate(-90 100 100)" stroke-linecap="round"><circle cx="100" cy="100" r="86" stroke="#ffffff38"/><circle id="ar" cx="100" cy="100" r="86" stroke="#fff" pathLength="100" stroke-dasharray="0 100"/></g><text id="ak" x="100" y="108" text-anchor="middle" font-size="44" font-weight="700" fill="#fff"></text><text x="100" y="132" text-anchor="middle" font-size="15" fill="#fff">kcal</text></svg>`;
const PLs=$$('#pl>div'),joueAss=p=>{let t=0;PLs.forEach((d,i)=>{const k=ent(p,.05+i*.19,.22+i*.19);t+=REPAS[i][3]*k;d.style.opacity=k;d.style.transform=`translate(${(1-k)*90}px,${(1-k)*30}px) rotate(${(1-k)*5}deg)`});$('#ar').setAttribute('stroke-dasharray',t/2580*99+' 100');$('#ar').style.opacity=t?1:0;$('#ak').textContent=fr(t)};
// ---- la fenêtre qui se redresse ----
const fe=$('#fenetre'),joueFen=p=>{const k=ent(p,0,.75);fe.style.transform=`perspective(1600px) rotateX(${(1-k)*34}deg) scale(${mel(.8,1,k)})`};
/*RESTE*/
flame('#salut','salut',{view:'-80 -72 160 136',label:'Braizy te salue'});
// ---- boucle du défilement ----
const SC=[[film,joueFilm],[$('#mots'),joueMots],[$('#rails'),joueRails,1],[rc,joueCorps],[$('#assiette'),joueAss],[$('#ecran'),joueFen],...B.scenes];
let att=0;const lire=()=>{att=0;$('#nav').classList.toggle('bas',scrollY>10);const H=innerHeight;for(const[s,f,libre]of SC){if(s.closest('.vue').hidden)continue;const r=s.getBoundingClientRect();if(r.bottom<-H||r.top>H*1.5)continue;f(libre?borne((H-r.top)/(H+r.height)):borne(-r.top/(r.height-H)))}};
const dem=()=>{if(!att){att=1;requestAnimationFrame(lire)}};
if(simple()){document.documentElement.classList.add('calme');joueFilm(0);addEventListener('resize',()=>joueFilm(0));joueAss(1);joueRails(.5)}else{addEventListener('scroll',dem,{passive:true});addEventListener('resize',dem)}
// ---- apparition douce des blocs ----
const RE=$$('#rails .ap,#ecran .ap,#sports h2,#sports .b,#prive h2,#prive .q>div,#braizy .w>div,#fin .w>*,'+B.revele.join());if(!simple()){const ob=new IntersectionObserver(l=>l.forEach(e=>{if(e.isIntersecting){e.target.classList.add('la');ob.unobserve(e.target)}}),{rootMargin:'0px 0px -12% 0px'});RE.forEach((e,i)=>{e.classList.add('rev');e.style.transitionDelay=(e.parentElement.children.length>1?[...e.parentElement.children].indexOf(e)%4*70:0)+'ms';ob.observe(e)})}
// ---- pages ----
const menu=o=>{$('#liens').classList.toggle('o',o);$('#menu').setAttribute('aria-expanded',o)};$('#menu').onclick=()=>menu(!$('#liens').classList.contains('o'));
let ici='';const aller=()=>{const h=decodeURIComponent(location.hash.slice(1))||'accueil',[a,b,c]=h.split('/'),v=document.getElementById('v-'+a)||$('#v-accueil'),nom=v.id.slice(2),anc=nom!=a&&document.getElementById(a);
 const fais=()=>{$$('.vue').forEach(e=>e.hidden=e!=v);menu(false);$$('#liens a').forEach(l=>l.hash.slice(1)==nom?l.setAttribute('aria-current','page'):l.removeAttribute('aria-current'));document.body.dataset.p=nom;const y=pages[nom]?.ouvre(b,c);if(anc)anc.scrollIntoView({behavior:'instant'});else scrollTo({top:y||0,behavior:'instant'});if(!simple())lire()};
 if(ici&&ici!=h&&document.startViewTransition&&!simple())document.startViewTransition(()=>{
  // l'ancien contenu s'efface là où il était à l'écran, même si la nouvelle page s'ouvre à une autre hauteur
  const haut=()=>$('#ez')?.getBoundingClientRect().top||0,y=haut();fais();document.documentElement.style.setProperty('--ecart',y-haut()+'px')});else fais();ici=h};
addEventListener('hashchange',aller);document.addEventListener('click',e=>{const a=e.target.closest('a[href^="#"]');if(a&&a.hash==location.hash){e.preventDefault();ici='';aller()}});
$('#faq details').open=true;aller();
}
