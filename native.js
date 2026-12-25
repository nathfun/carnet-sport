'use strict';
/* Pont avec l'app iPhone (projet Xcode dans ios/) : Live Activity, Apple Watch, notifications locales.
   Sur le site web (ordi, Safari), ce fichier ne fait rien. */
{
const H = () => window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.carnet;
const on = !!H();
const C = () => window.CARNET;
const post = (type, data) => { try { H().postMessage(Object.assign({ type }, data || {})); } catch (_) { } };

/* ---------- état de la séance envoyé à l'iPhone (puis à la montre) ---------- */
function snapshot() {
  const S = C().S(), D = S.draft;
  if (!D || D.back) return { active: false };
  const cur = D.ex[D.cur];
  if (!cur) return { active: true, session: D.name, start: D.start, exercise: 'Séance', exIndex: 0, exCount: 0, setIndex: 0, setCount: 0, kg: '', reps: '', restFor: 90, restEnd: null, restTotal: 0, done: 0, total: 0, next: '' };
  const j = cur.sets.findIndex(s => !s.ok), set = cur.sets[j >= 0 ? j : cur.sets.length - 1] || {};
  const r = D.rest, nx = D.ex.find((e, k) => k > D.cur && e.state === 'todo');
  const total = D.ex.reduce((a, e) => a + e.sets.length, 0), done = D.ex.reduce((a, e) => a + e.sets.filter(s => s.ok).length, 0);
  return {
    active: true, session: D.name || 'Séance', start: D.start,
    exercise: cur.n, exIndex: D.cur + 1, exCount: D.ex.length,
    setIndex: j >= 0 ? j + 1 : cur.sets.length, setCount: cur.sets.length, exDone: j < 0,
    kg: String(set.kg || ''), reps: String(set.r || (set.t === 'e' && set.hint) || cur.reps || ''),
    restFor: (set.t === 'e' ? Math.min(60, cur.rest || 90) : cur.rest) || 90,
    restEnd: r ? r.since + r.target * 1000 : null, restTotal: r ? r.target : 0,
    done, total, next: nx ? nx.n : '',
    restMsg: `${cur.n}${j >= 0 ? ' · série ' + (j + 1) : ''} : c'est reparti !`
  };
}

/* ---------- rappels de séances prévues (notifications locales, même app fermée) ---------- */
const HOURS = { matin: [8, 0], midi: [12, 15], apm: [17, 0], soir: [19, 0] }, WHEN = { matin: 'ce matin', midi: 'ce midi', apm: 'cet après-midi', soir: 'ce soir' };
function remCfg() { return { before: true, eve: false, flame: true, idle: true, weigh: false, ...(C().S().set.rem || {}) }; }
function reminders() {
  const S = C().S(), V = window.VIEWS, out = [], R = remCfg();
  if (!V || !V.plansAll) return out;
  // Une seule des deux apps envoie les rappels, sinon chacun arriverait en double.
  if ((R.app === 'solo') !== !!window.CARNET_APP?.solo) return out;
  const now = new Date(), y = now.getFullYear(), m = now.getMonth(), d = now.getDate();
  for (let k = 0; k < 14; k++) {
    const day = new Date(y, m, d + k), ps = k === 0 ? (V.plannedToday ? V.plannedToday() : []) : V.plansAll(day.getTime());
    if (k === 0 && S.draft) continue;
    ps.forEach((p, i) => {
      const [hh, mm] = HOURS[p.moment] || [17, 0], at = new Date(y, m, d + k, (p.hour ?? hh) - 1, p.hour==null ? mm : 0).getTime();
      const name = p.kind === 'muscu' ? ((S.program.find(x => x.id === p.sid) || {}).name || 'Séance') : (p.name || (p.kind === 'run' ? 'Course à pied' : 'Vélo'));
      const ic = p.kind === 'muscu' ? '💪' : p.kind === 'run' ? '🏃' : '🚴', key = day.toISOString().slice(0, 10);
      // la veille à 20 h : préparer son sac
      const eve = new Date(y, m, d + k - 1, 20, 0).getTime();
      if (R.eve && eve > Date.now() + 60e3) out.push({ id: `eve-${key}-${i}`, at: eve, title: `${ic} Demain : ${name}`, body: `Prévu ${(WHEN[p.moment] || "demain").replace('ce ', 'demain ').replace('cet ', 'demain ')}. Prépare ton sac ce soir 🎒` });
      if (R.before && at > Date.now() + 60e3) out.push({ id: `plan-${key}-${i}`, at, title: `${ic} C'est jour de ${name}`, body: `Ta séance est prévue ${WHEN[p.moment] || "aujourd'hui"}. Allez, on y va !` });
    });
  }
  const goal = S.set.goal || 1, wk = window.weekCountNow ? window.weekCountNow() : goal;
  if (R.flame && wk < goal && now.getDay() !== 0) {
    // samedi 10 h, puis dernière chance dimanche 17 h
    const sat = new Date(y, m, d + ((6 - now.getDay() + 7) % 7), 10, 0), sun = new Date(y, m, d + ((7 - now.getDay()) % 7), 17, 0);
    if (sat.getTime() > Date.now()) out.push({ id: 'flame', at: sat.getTime(), title: '🔥 Ta flamme est en danger', body: `Encore ${goal - wk} séance${goal - wk > 1 ? 's' : ''} avant dimanche pour la garder.` });
    if (sun.getTime() > Date.now()) out.push({ id: 'flame2', at: sun.getTime(), title: '🔥 Dernière chance pour ta flamme', body: goal - wk === 1 ? 'Une séance aujourd\'hui et ta semaine est validée.' : `Il te manque ${goal - wk} séances cette semaine.` });
  }
  // relance si rien depuis 4 jours (18 h), et si aucune séance n'est prévue avant
  const logs = S.log, last = logs.length ? Math.max(...logs.map(l => +l.start || 0)) : 0;
  if (R.idle && last) { const idle = new Date(last); idle.setHours(18, 0, 0, 0); idle.setDate(idle.getDate() + 4);
    if (idle.getTime() > Date.now() && !out.some(o => o.id.startsWith('plan-') && o.at < idle.getTime())) out.push({ id: 'idle', at: idle.getTime(), title: '👋 Ça fait 4 jours', body: 'Une petite séance, même courte ? Ton corps te dira merci.' }); }
  // pesée le lundi à 8 h
  if (R.weigh) { const mon = new Date(y, m, d + ((8 - now.getDay()) % 7 || 7), 8, 0); out.push({ id: 'weigh', at: mon.getTime(), title: '⚖️ Pesée de la semaine', body: 'Au réveil, avant le petit-déjeuner : c\'est le plus fiable.' }); }
  // collations, protéines et eau (Premium)
  try { out.push(...(window.NUTRI?.fuelReminders?.() || [])); } catch (_) { }
  return out;
}

let screenKey = '', classic = false, brief;
// Présentations iPhone. Les calculs et les mutations restent partagés avec le site.
let pageActions=new Map();
const cleanText=el=>(el?.textContent||'').trim().replace(/\s+/g,' ');
// Les écrans secondaires (Outils, Calendrier, Moi, Analyses, formulaires) restent en page web complète :
// on ne les convertit plus en listes SwiftUI, pour garder dessins, graphiques et calendrier.

function dashboard() {
  const c = C(), S = c.S(), d = S.draft, now = new Date();
  const view = document.body?.dataset?.view || '';
  if (view === 'auth') { const q=x=>document.querySelector(x), card=q('.au-card'), btn=['setup','claim','register','forgot','login'].map(k=>[k,q(`[data-au=${k}]`)]).find(x=>x[1]);
    const val=id=>String(document.getElementById(id)?.value||'');
    const login=document.documentElement.classList.contains('swift-tabs') && !classic && card ? {mode:btn?btn[0]:'noinvite',error:cleanText(q('.au-err')),busy:btn?!!btn[1].disabled:false,local:!!q('[data-au=local]'),
      title:cleanText(card.querySelector('h1')),lead:cleanText(card.querySelector('p.small')),name:val('au-name'),u:val('au-u'),email:val('au-email'),
      sports:[...document.querySelectorAll('[data-au=sport].sel')].map(b=>String(b.dataset.v)),progs:!!q('input[name=au-prog]'),run:!!q('#au-goal'),
      by:val('au-by'),h:val('au-h'),w:val('au-w'),links:[...card.querySelectorAll('[data-au=mode]')].map(b=>({v:String(b.dataset.v),t:cleanText(b)}))} : undefined;
    return {view,login, week:0, goal:1, flame:0, volume:0, agenda:[], recent:[], planned:''}; }
  const agenda = [];
  for (let i=0; i<14; i++) {
    const day = new Date(now.getFullYear(), now.getMonth(), now.getDate()+i);
    for (const p of (i ? window.VIEWS.plansAll(+day) : window.VIEWS.plannedToday())) {
      const plan = S.program.find(x=>x.id===p.sid);
      if (p.kind !== 'muscu' || !plan) continue;
      const at = new Date(day); at.setHours(p.hour ?? ({matin:8,midi:12,apm:17,soir:19})[p.moment] ?? 17);
      agenda.push({pid:String(p.id),name:plan.name,sid:String(plan.id),at:+at,today:!i});
    }
  }
  const start = new Date(now); start.setDate(now.getDate()-(now.getDay()+6)%7); start.setHours(0,0,0,0);
  const recent = [...S.log].sort((a,b)=>b.start-a.start).slice(0,6).map(l=>({id:String(l.id),name:l.name||'Séance',at:+l.start,volume:Math.round(l.vol||0),km:+l.km||0}));
  const current=d?.ex[d.cur], history=current ? c.lastSets(current.id)?.filter(x=>x.t!=='e') : null;
  const previous=history?.map(x=>(x.kg?Number(x.kg)+' kg × ':'')+x.r).join('   ·   ');
  const rootTab = ['home','program','progress','tools','me'].includes(view);
  const tab = document.documentElement.classList.contains("swift-tabs") && rootTab && document.getElementById('sheet')?.hidden && !document.querySelector('.endscreen') ? view : undefined;
  const models=tab==='program' && document.querySelector('.model-stack') ? S.program.map(p=>({
    id:String(p.id),name:p.name||'Sans titre',count:p.ex.length,sets:p.ex.reduce((n,e)=>n+(+e.sets||0),0),
    minutes:Math.round(p.ex.reduce((n,e)=>n+(+e.sets||0)*(45+(+e.rest||60)),0)/60),
    muscles:[...new Set(p.ex.map(e=>c.metaOf(e.id)?.m).filter(Boolean))].join(' · ')
  })) : undefined;
  const journal=tab==='progress' && document.querySelector('.weekcard') ? {
    entries:[...S.log].sort((a,b)=>b.start-a.start).map(l=>({id:String(l.id),name:l.name||'Séance',at:+l.start,volume:Math.round(l.vol||0),km:+l.km||0})),
    recovery:window.PROG.recovery(),review:window.PROG.review([...S.log].filter(l=>l.kind!=='run'&&l.kind!=='bike').sort((a,b)=>b.start-a.start)[0])
  } : undefined;
  const training=current && view==='workout' ? {hint:current.prog||current.stag||'',note:d.note||'',tech:current.tech||[],
    techniques:[...document.querySelectorAll('[data-act=tech]')].map(b=>b.dataset.v),paired:!!current.ss,
    drops:current.sets.map(row=>(row.drops||[]).map(x=>({kg:String(x.kg??''),r:String(x.r??'')}))),
    guide:String(S.guides?.[current.id]||c.metaOf(current.id)?.tip||''),
    deload:current.sets.some(x=>x.deload),muscle:c.metaOf(current.id)?.m||''} : undefined;
  const page=undefined; // plus de conversion automatique : voir plus haut
  let v=undefined; try{ v=v3(); }catch(_){}
  return {v3:v,page,models,journal,training,tab,previous,view:classic || !document.getElementById("sheet")?.hidden || document.querySelector('.endscreen') || d?.back || (view==='workout' && !d?.ex.length) ? 'classic' : view,
    week:window.weekCountNow?.()||0,goal:+S.set.goal||1,flame:c.streak?.().n||0,
    volume:Math.round(S.log.filter(l=>l.start>=+start).reduce((a,l)=>a+(+l.vol||0),0)),
    agenda,recent,planned:agenda.find(x=>x.today)?.sid||'',bpm:d?.pulse?.at(-1)?.[0]>Date.now()-30000?d.pulse.at(-1)[1]:0,
    kcal:d?.activeKcal||0,pr:current?.sets.some(s=>s.pr)||false};
}
/* ===== V3 : données des écrans natifs (SwiftUI). Les écrans natifs lisent tout ici ; ce qui n'est pas
   encore natif s'ouvre dans la vue web. ===== */
const DAYMS=864e5, dShort=t=>new Date(t).toLocaleDateString('fr-FR',{weekday:'short'}).replace('.','');
const kindOf=l=>l.kind==='run'?'run':l.kind==='bike'?'bike':'gym';
function musclesOf(p){ const c=C(); return [...new Set((p.ex||[]).map(e=>c.metaOf(e.id)?.m).filter(Boolean))]; }
function tplInfo(p){
  return {id:String(p.id),name:p.name||'Sans titre',count:p.ex.length,
    minutes:Math.round(p.ex.reduce((n,e)=>n+(+e.sets||3)*(45+(+e.rest||60)),0)/60),
    muscles:musclesOf(p),last:C().S().log.reduce((m,l)=>l.sid&&String(l.sid)===String(p.id)?Math.max(m,+l.start||0):m,0)};
}
function v3(){
  const c=C(), S=c.S(), d=S.draft, now=Date.now(), SY=window.SYNC, u=SY?.on?.()?(SY.cfg().user||{}):{};
  const mon=new Date(); mon.setDate(mon.getDate()-(mon.getDay()+6)%7); mon.setHours(0,0,0,0);
  const logs=S.log;
  const week=[...Array(7)].map((_,i)=>{const a=+mon+i*DAYMS,b=a+DAYMS; const did=logs.some(l=>l.start>=a&&l.start<b);
    return did?1:(now>=a&&now<b?2:0);});
  const wk=logs.filter(l=>l.start>=+mon);
  const plannedSid=(window.VIEWS.plannedToday?.()||[]).find(p=>p.kind==='muscu')?.sid;
  const planned=S.program.find(p=>p.id===plannedSid);
  const upcoming=[]; for(let i=1;i<10&&upcoming.length<3;i++){const day=new Date(); day.setDate(day.getDate()+i); day.setHours(0,0,0,0);
    for(const p of window.VIEWS.plansAll(+day)){const t=p.kind==='muscu'?S.program.find(x=>x.id===p.sid):null;
      upcoming.push({...planItem(p,+day),day:dShort(+day),sub:t?`${t.ex.length} exercices`:(p.note||'')});}}
  const m0=new Date(); m0.setDate(1); m0.setHours(0,0,0,0); const ml=logs.filter(l=>l.start>=+m0);
  const weekly=[...Array(8)].map((_,i)=>{const a=+mon-(7-i)*7*DAYMS,b=a+7*DAYMS;
    return Math.round(logs.filter(l=>l.start>=a&&l.start<b).reduce((n,l)=>n+(+l.vol||0),0));});
  const recent=[...logs].sort((a,b)=>b.start-a.start).slice(0,8).map(l=>({id:String(l.id),name:l.name||'Séance',kind:kindOf(l),at:+l.start,
    sub:kindOf(l)==='gym'?`${Math.round(l.vol||0).toLocaleString('fr-FR')} kg${l.prs?.length?' · '+l.prs.length+' record'+(l.prs.length>1?'s':''):''}`:`${(+l.km||0).toLocaleString('fr-FR',{maximumFractionDigits:1})} km`}));
  const ws=(S.body.weights||[]).filter(w=>w.t>now-120*DAYMS).map(w=>({t:+w.t,kg:+w.kg}));
  const allW=S.body.weights||[], first=allW[0]?.kg, last=allW.at(-1)?.kg;
  const out={
    user:{name:u.name||u.u||'Moi',handle:u.u||'',admin:!!u.admin,since:S.log.length?+[...S.log].sort((a,b)=>a.start-b.start)[0].start:now},
    home:{planned:planned?tplInfo(planned):null,week,flame:c.streak?.().n||0,flameBest:c.bestStreak?.()||null,sessions:window.weekCountNow?.()||0,goal:+S.set.goal||1,
      runKm:Math.round(wk.filter(l=>l.kind==='run').reduce((n,l)=>n+(+l.km||0),0)*10)/10,
      volume:Math.round(wk.reduce((n,l)=>n+(+l.vol||0),0)),upcoming,
      todayPlans:(()=>{ const t0=new Date(); t0.setHours(0,0,0,0); return (window.VIEWS.plansAll?.(+t0)||[]).map(p=>planItem(p,+t0)); })(),
      done:(()=>{ const t0=new Date(); t0.setHours(0,0,0,0); return logs.filter(l=>l.start>=+t0).sort((a,b)=>b.start-a.start).map(l=>{ const k=kindOf(l), min=Math.round(((l.end||l.start)-l.start)/6e4);
        return {id:String(l.id),name:l.name||'Séance',kind:k,at:+l.start,min:Math.max(0,min),km:+l.km||0,sec:+l.sec||0,vol:Math.round(+l.vol||0),prs:(l.prs||[]).length,elev:+l.elev||0,ex:(l.ex||[]).length}; }); })()},
    templates:S.program.filter(p=>p.kind!=='pr').map(tplInfo),
    progress:{month:new Date().toLocaleDateString('fr-FR',{month:'long'}),gym:ml.filter(l=>kindOf(l)==='gym').length,
      run:Math.round(ml.filter(l=>l.kind==='run').reduce((n,l)=>n+(+l.km||0),0)*10)/10,
      bike:Math.round(ml.filter(l=>l.kind==='bike').reduce((n,l)=>n+(+l.km||0),0)),
      minutes:Math.round(ml.reduce((n,l)=>n+((l.end||l.start)-l.start)/6e4,0)),weekly,recent},
    me:{sessions:logs.length,records:logs.filter(l=>l.start>=+m0).reduce((n,l)=>n+(l.prs?.length||0),0),weights:ws,
      weight:last||0,delta:first&&last?Math.round((last-first)*10)/10:0}
  };
  try{ Object.assign(out, v3More()); }catch(_){}
  try{ Object.assign(out, perfViews()); }catch(e){ console.log('perfViews',e); }
  if(d&&d.ex?.length){
    const e=d.ex[d.cur], hist=c.lastSets(e.id)?.filter(x=>x.t!=='e');
    out.workout={id:String(d.id),index:d.cur,total:d.ex.length,name:d.name||'Séance',start:+d.start,
      ex:{id:String(e.id),n:e.n,muscles:[c.metaOf(e.id)?.m].filter(Boolean),reps:String(e.reps||''),rest:+e.rest||90,
        superset:e.ss?(d.ex[d.cur+1]?.n||d.ex[d.cur-1]?.n||''):'',tech:e.tech||[],hint:e.prog||e.stag||''},
      sets:e.sets.map(s=>({t:s.t||'',kg:String(s.kg??''),r:String(parseInt(s.r||s.hint||e.reps)||''),ok:!!s.ok,pr:!!s.pr,
        drops:(s.drops||[]).map(x=>({kg:String(x.kg??''),r:String(x.r??'')}))})),
      previous:hist?.map(x=>(x.kg?Number(x.kg).toLocaleString('fr-FR')+' × ':'')+x.r).join(' · ')||'',
      next:d.ex[d.cur+1]?.n||'', plan:d.ex.map(x=>({n:x.n,done:x.sets.filter(z=>z.ok).length,count:x.sets.length,ss:!!x.ss})),
      coach:(()=>{ try{ return window.COACH?.during(d)||null; }catch(_){ return null; } })(),
      note:d.note||'', ...fiche(e)};

  }
  return out;
}
function fiche(e){
  const c=C(), S=c.S(), m=c.metaOf(e.id)||{}, R=c.REC().get(e.id);
  const L=S.log.slice().reverse().find(x=>(x.ex||[]).some(y=>y.id===e.id));
  const hist=S.log.filter(l=>(l.ex||[]).some(x=>x.id===e.id)).sort((a,b)=>a.start-b.start).slice(-8)
    .map(l=>Math.max(0,...l.ex.filter(x=>x.id===e.id).flatMap(x=>x.sets.filter(s=>s.t!=='e').map(s=>+s.kg||0))));
  const tr=parseInt(e.reps)||10, r25=x=>Math.round(x/2.5)*2.5, sug=R?r25(R.e1/(1+tr/30)):0;
  return {lastDate:L?+L.start:0, tip:String(m.tip||''), equip:String((window.EQUIP||{})[m.eq]||''), guide:String(S.guides?.[e.id]||''),
    rec:R?{kg:+R.kg,r:+(R.r||1),e1:+R.e1}:null, hist, target:tr, sug,
    deload:e.sets.some(x=>x.deload), stag:String(e.stag||'')};
}
function dayKey(t){const d=new Date(t);return d.getFullYear()+'-'+String(d.getMonth()+1).padStart(2,'0')+'-'+String(d.getDate()).padStart(2,'0');}
/* Performances détaillées, comme la version web (tuiles, graphiques, records, dernières sorties). */
function perfViews(){
  const c=C(), S=c.S(), now=new Date(), logs=S.log.slice().sort((a,b)=>a.start-b.start);
  const fr=(v,d=0)=>Number(v||0).toLocaleString('fr-FR',{maximumFractionDigits:d,minimumFractionDigits:0});
  const mm=s=>{ s=Math.round(s||0); return Math.floor(s/60)+':'+String(s%60).padStart(2,'0'); };
  const dS=t=>new Date(t).toLocaleDateString('fr-FR',{day:'numeric',month:'short'});
  const mon=new Date(); mon.setDate(mon.getDate()-(mon.getDay()+6)%7); mon.setHours(0,0,0,0);
  const W=[...Array(12)].map((_,i)=>+mon-(11-i)*7*DAYMS), wl=W.map(w=>{const d=new Date(w); return d.getDate()+'/'+(d.getMonth()+1);});
  const Mb=n=>[...Array(n)].map((_,i)=>{const d=new Date(now.getFullYear(),now.getMonth()-(n-1-i),1); return d;});
  const ml=M=>M.map(d=>d.toLocaleDateString('fr-FR',{month:'short'}).replace('.',''));
  const inW=(l,w)=>l.start>=w&&l.start<w+7*DAYMS, inM=(l,d)=>{const x=new Date(l.start); return x.getFullYear()===d.getFullYear()&&x.getMonth()===d.getMonth();};
  const row=l=>({id:String(l.id),e:kindOf(l)==='run'?'🏃':kindOf(l)==='bike'?'🚴':'🏋️',t:l.name||'Séance',s:dS(l.start)+(l.km?' · '+fr(l.km,1)+' km':'')+(l.sec?' · '+mm(l.sec)+(l.kind==='run'&&l.km?' · '+mm(l.sec/l.km)+'/km':''):'')});
  const out={};
  // course
  { const R=logs.filter(l=>l.kind==='run'&&l.km), M=Mb(8), thisM=R.filter(l=>inM(l,now)), yr=R.filter(l=>new Date(l.start).getFullYear()===now.getFullYear());
    const pace=l=>l.sec/l.km, last5=R.filter(l=>l.km>=3).slice(-5), avg=last5.length?last5.reduce((a,l)=>a+pace(l),0)/last5.length:0;
    const best=(f,min)=>R.filter(l=>l.km>=min&&l.sec).reduce((b,l)=>!b||f(l)<f(b)?l:b,null);
    const f5=best(pace,5), ten=best(l=>l.sec,9.9), lg=R.reduce((b,l)=>!b||l.km>b.km?l:b,null), cl=R.reduce((b,l)=>!b||(l.elev||0)>(b.elev||0)?l:b,null), goal=window.PROFILE.goal?.();
    out.run={empty:!R.length,tiles:[{l:'Ce mois-ci',v:fr(thisM.reduce((a,l)=>a+l.km,0),1)+' km',s:thisM.length+' sortie'+(thisM.length>1?'s':'')},{l:'En '+now.getFullYear(),v:fr(yr.reduce((a,l)=>a+l.km,0))+' km',s:yr.length+' sorties'},
        {l:'Allure récente',v:avg?mm(avg)+'/km':'—',s:'5 dernières'},goal?{l:'Objectif '+mm(goal)+'/km',v:avg&&avg<=goal?'Atteint':avg?'+'+mm(avg-goal):'—',s:avg&&avg<=goal?'bravo':'à gagner par km'}:{l:'Sorties',v:String(R.length),s:'au total'}],
      charts:[{t:'Kilomètres par semaine',v:W.map(w=>R.filter(l=>inW(l,w)).reduce((a,l)=>a+l.km,0)),x:wl,f:'km1',n:'Les 12 dernières semaines.'},
        {t:'Allure moyenne par mois',v:M.map(m=>{const x=R.filter(l=>inM(l,m)&&l.km>=3&&l.sec); return x.length?x.reduce((a,l)=>a+l.sec,0)/x.reduce((a,l)=>a+l.km,0):0;}),x:ml(M),f:'pace',n:'Plus la barre est haute, plus tu étais rapide.',inv:true}],
      recs:[ten&&{e:'🏁',l:'Meilleur 10 km et plus',v:mm(ten.sec/ten.km*10),s:dS(ten.start),id:String(ten.id)},f5&&{e:'⚡',l:'Meilleure allure (5 km et plus)',v:mm(pace(f5))+'/km',s:fr(f5.km,1)+' km · '+dS(f5.start),id:String(f5.id)},
        lg&&{e:'📏',l:'Plus longue sortie',v:fr(lg.km,1)+' km',s:dS(lg.start),id:String(lg.id)},cl&&cl.elev&&{e:'⛰️',l:'Plus de dénivelé',v:cl.elev+' m D+',s:fr(cl.km,1)+' km · '+dS(cl.start),id:String(cl.id)}].filter(Boolean),
      rows:[],last:R.slice(-6).reverse().map(row)}; }
  // vélo
  { const R=logs.filter(l=>l.kind==='bike'&&l.km), M=Mb(8), thisM=R.filter(l=>inM(l,now)), yr=R.filter(l=>new Date(l.start).getFullYear()===now.getFullYear());
    const kmh=l=>l.sec?l.km/l.sec*3600:0, top=f=>R.reduce((b,l)=>!b||f(l)>f(b)?l:b,null), lg=top(l=>l.km), cl=top(l=>l.elev||0), fast=R.filter(l=>l.km>=30&&l.sec).reduce((b,l)=>!b||kmh(l)>kmh(b)?l:b,null);
    const l5=R.slice(-5), v5=l5.reduce((a,l)=>a+(l.sec||0),0)?l5.reduce((a,l)=>a+l.km,0)/l5.reduce((a,l)=>a+(l.sec||0),0)*3600:0;
    out.bike={empty:!R.length,tiles:[{l:'Ce mois-ci',v:fr(thisM.reduce((a,l)=>a+l.km,0))+' km',s:thisM.length+' sortie'+(thisM.length>1?'s':'')},{l:'En '+now.getFullYear(),v:fr(yr.reduce((a,l)=>a+l.km,0))+' km',s:fr(yr.reduce((a,l)=>a+(l.elev||0),0))+' m D+'},
        {l:'Vitesse moy.',v:v5?fr(v5,1)+' km/h':'—',s:'5 dernières'},{l:'Sorties',v:String(R.length),s:'au total'}],
      charts:[{t:'Kilomètres par mois',v:M.map(m=>R.filter(l=>inM(l,m)).reduce((a,l)=>a+l.km,0)),x:ml(M),f:'km0',n:'Les 8 derniers mois.'},
        {t:'Vitesse moyenne par mois',v:M.map(m=>{const x=R.filter(l=>inM(l,m)&&l.sec); return x.length?x.reduce((a,l)=>a+l.km,0)/x.reduce((a,l)=>a+l.sec,0)*3600:0;}),x:ml(M),f:'kmh',n:'En km/h. Le dénivelé fait baisser la moyenne.'},
        {t:'Kilomètres par semaine',v:W.map(w=>R.filter(l=>inW(l,w)).reduce((a,l)=>a+l.km,0)),x:wl,f:'km0',n:''}],
      recs:[lg&&{e:'📏',l:'Plus longue sortie',v:fr(lg.km,1)+' km',s:dS(lg.start),id:String(lg.id)},cl&&cl.elev&&{e:'⛰️',l:'Plus de dénivelé',v:cl.elev+' m D+',s:fr(cl.km)+' km · '+dS(cl.start),id:String(cl.id)},fast&&{e:'⚡',l:'Plus rapide (30 km et plus)',v:fr(kmh(fast),1)+' km/h',s:fr(fast.km)+' km · '+dS(fast.start),id:String(fast.id)}].filter(Boolean),
      rows:[],last:R.slice(-6).reverse().map(row)}; }
  // muscu
  { const L=logs.filter(l=>kindOf(l)==='gym'), M=Mb(6), REC=c.REC(), bw=c.body().w||70, goal=+S.set.goal||0, dur=l=>((l.end||l.start)-l.start)/6e4;
    const recs=[...REC.entries()].map(([id,r])=>({id,...r})).filter(r=>r.n).sort((a,b)=>b.e1-a.e1).slice(0,10);
    const yr=L.filter(s=>new Date(s.start).getFullYear()===now.getFullYear()&&(s.prs||[]).length);
    out.gym={empty:!L.length,tiles:[{l:'Séances',v:String(L.length),s:'au total'},{l:'Soulevé',v:fr(L.reduce((a,l)=>a+(+l.vol||0),0)/1000,1)+' t',s:'au total'},
        {l:'Records',v:String(L.reduce((a,l)=>a+(l.prs?.length||0),0)),s:'battus'},{l:'Durée moy.',v:(L.length?Math.round(L.reduce((a,l)=>a+dur(l),0)/L.length):0)+' min',s:'par séance'}],
      charts:[{t:'Séances par semaine',v:W.map(w=>L.filter(l=>inW(l,w)).length),x:wl,f:'int',n:goal?'Objectif : '+goal+' par semaine.':'',goal},
        {t:'Kilos soulevés par mois',v:M.map(m=>L.filter(l=>inM(l,m)).reduce((a,l)=>a+(+l.vol||0),0)),x:ml(M),f:'t',n:''}],
      recs:[],rows:[],
      frise:yr.slice().reverse().flatMap(s=>s.prs.map(p=>({d:dS(s.start),t:p,id:String((s.ex||[]).find(e=>e.n===p)?.id??'')}))).slice(0,12),last:L.slice(-6).reverse().map(row),exos:exoList()}; }
  // bilan du mois
  { const start=new Date(now.getFullYear(),now.getMonth(),1), prev=new Date(now.getFullYear(),now.getMonth()-1,1), dayN=now.getDate();
    const inRange=(l,a,b)=>l.start>=+a&&l.start<+b, prevEnd=new Date(prev.getFullYear(),prev.getMonth(),Math.min(dayN,28)+1);
    const G=logs.filter(l=>kindOf(l)==='gym'&&inRange(l,start,now)), Gp=logs.filter(l=>kindOf(l)==='gym'&&inRange(l,prev,prevEnd));
    const wk=[...Array(5)].map((_,i)=>G.filter(l=>Math.floor((new Date(l.start).getDate()-1)/7)===i).reduce((a,l)=>a+(+l.vol||0),0));
    const ws=(S.body.weights||[]).filter(w=>w.t>=+start);
    out.month={name:now.toLocaleDateString('fr-FR',{month:'long'}),gym:G.length,gymPrev:Gp.length,vol:Math.round(G.reduce((a,l)=>a+(+l.vol||0),0)),volPrev:Math.round(Gp.reduce((a,l)=>a+(+l.vol||0),0)),
      prs:G.reduce((a,l)=>a+(l.prs?.length||0),0),run:Math.round(logs.filter(l=>l.kind==='run'&&inRange(l,start,now)).reduce((a,l)=>a+(+l.km||0),0)*10)/10,
      bike:Math.round(logs.filter(l=>l.kind==='bike'&&inRange(l,start,now)).reduce((a,l)=>a+(+l.km||0),0)),
      minutes:Math.round(logs.filter(l=>inRange(l,start,now)).reduce((a,l)=>a+((l.end||l.start)-l.start)/6e4,0)),weeks:wk,
      w0:ws[0]?.kg||0,w1:ws.at(-1)?.kg||0};
  }
  // cette semaine
  { const wkL=logs.filter(l=>l.start>=+mon);
    out.week={gym:wkL.filter(l=>kindOf(l)==='gym').length,run:Math.round(wkL.filter(l=>l.kind==='run').reduce((a,l)=>a+(+l.km||0),0)*10)/10,
      bike:Math.round(wkL.filter(l=>l.kind==='bike').reduce((a,l)=>a+(+l.km||0),0)),minutes:Math.round(wkL.reduce((a,l)=>a+((l.end||l.start)-l.start)/6e4,0)),
      vol:Math.round(wkL.reduce((a,l)=>a+(+l.vol||0),0)),goal:+S.set.goal||1};
  }
  // bibliothèque d'exercices
  const lib=[...c.allEx().values()].map(e=>{const m=c.metaOf(e.id)||{}; return {id:String(e.id),n:e.n||'',m:String(m.m||''),eq:String((window.EQUIP||{})[m.eq]||m.eq||''),ok:window.SALLE?.ok(e.id)!==false,z:String(m.z||'')};}).filter(e=>e.n).sort((a,b)=>a.n.localeCompare(b.n,'fr'));
  return {pv:out,lib};
}
async function sendAcct(){ const c=C(), S=c.S(), Y=window.SYNC, on=!!Y?.on?.(), cf=Y?.cfg?.()||{}, u=cf.user||{}, P=window.PROFILE; let st=null;
  if(on){ try{ st=await (await Y.api('/strava/status')).json(); }catch(_){ st={err:true}; } }
  post('acct',{on,name:String(u.name||u.u||''),u:String(u.u||''),admin:!!u.admin,last:+cf.last||0,
    strava:st?{configured:!!st.configured,connected:!!st.connected,name:String(st.name||'').trim(),err:!!st.err,solo:!!st.solo,write:!!st.write,up:!!st.up,auto:!!S.set.stravaEnvoi}:null,
    obj:String(S.set.obj||''),gym:String(S.set.gym||''),spotify:String(S.set.spotify||''),deload:+(window.DELOAD?.cfg?.().every||7),
    cardio:!!(P?.has?.('run')||P?.has?.('bike')),embedded:location.protocol==='file:'}); }
function sendCal(){ const c=C(), S=c.S(), b=c.body(); S.tools ||= {};
  const cal={sex:'h',neat:'moments',sess:6,min:75,int:'moy',goal:'maintien',meals:3,bf:'',...S.tools.cal};
  post('calc',{c:{...cal,bf:+cal.bf||0},b:{w:+b.w||0,h:+b.h||0,age:+b.age||0}}); }
// une séance planifiée, telle que l'app native l'affiche
function planItem(p, day){ const S=C().S(), t=p.kind==='muscu'?S.program.find(x=>x.id===p.sid):null, V=window.VIEWS;
  return {pid:String(p.id),at:+day,name:String(t?.name||p.name||(p.kind==='run'?'Course':p.kind==='bike'?'Vélo':'Séance')),kind:p.kind==='muscu'?'gym':String(p.kind),
    sid:t?String(t.id):'',sub:t?`${t.ex.length} exercices`:'',note:String(p.note||''),moment:String(V.planOps?.MOM?.[p.moment]||''),repeat:p.repeat==='week',
    days:(p.days||[]).map(Number),done:!!V.planDone?.(p,day)}; }
/* ---------- objectifs personnels ---------- */
const GOAL_DIST={'5k':5,'10k':10,'semi':21.1};
function fmtT(s){ s=Math.round(s); const h=Math.floor(s/3600), m=Math.floor(s%3600/60), x=s%60; return h?`${h} h ${String(m).padStart(2,'0')}`:`${m}:${String(x).padStart(2,'0')}`; }
function goalsView(){ const c=C(), S=c.S(), REC=c.REC(), now=Date.now(), b=c.body(), logs=S.log;
  // date estimée : tendance linéaire des 10 derniers points
  const eta=(pts,target,up)=>{ if(pts.length<3) return 0; const P=pts.slice(-10), n=P.length, mx=P.reduce((a,p)=>a+p[0],0)/n, my=P.reduce((a,p)=>a+p[1],0)/n;
    const sl=P.reduce((a,p)=>a+(p[0]-mx)*(p[1]-my),0)/Math.max(1e-9,P.reduce((a,p)=>a+(p[0]-mx)**2,0)); if(up?sl<=0:sl>=0) return 0;
    const t=mx+(target-my)/sl; return t>now&&t<now+3*365*864e5?Math.round(t):0; };
  return (S.set.goals||[]).map(g=>{ let cur=0, start=+g.start||0, pts=[], unit='', title='', curTxt='', tgtTxt='', up=true;
    if(g.type==='lift'){ const nm=c.allEx().get(g.ex)?.n||g.n||'Exercice'; title=`${nm} : ${String(g.target).replace('.',',')} kg`; unit='kg';
      const hist=logs.filter(l=>(l.ex||[]).some(e=>e.id===g.ex)).map(l=>{ const e=l.ex.find(x=>x.id===g.ex); return [l.start,Math.max(0,...(e.sets||[]).filter(s=>s.ok!==false&&s.t!=='e').map(s=>+s.kg||0))]; }).filter(p=>p[1]>0);
      pts=hist; cur=Math.max(0,...hist.map(p=>p[1]), +REC.get(g.ex)?.kg||0); curTxt=String(cur).replace('.',',')+' kg'; tgtTxt=String(g.target).replace('.',',')+' kg'; }
    else if(g.type==='run'){ const d=GOAL_DIST[g.dist]||+g.dist||10; title=`${d===21.1?'Semi':d+' km'} en ${fmtT(g.target)}`; up=false;
      const runs=logs.filter(l=>l.kind==='run'&&l.km>=d*0.95&&l.sec).map(l=>[l.start,l.sec*Math.pow(d/l.km,1.06)]);
      pts=runs; cur=runs.length?Math.min(...runs.map(p=>p[1])):0; curTxt=cur?fmtT(cur):'—'; tgtTxt=fmtT(g.target); }
    else if(g.type==='weight'){ title=`Poids : ${String(g.target).replace('.',',')} kg`; const ws=(S.body.weights||[]).map(w=>[w.t,+w.kg]); pts=ws; cur=ws.length?ws[ws.length-1][1]:+b.w||0; up=+g.target>start; curTxt=String(Math.round(cur*10)/10).replace('.',',')+' kg'; tgtTxt=String(g.target).replace('.',',')+' kg'; }
    const tgt=+g.target, span=tgt-start, pct=!cur?0:span===0?100:Math.max(0,Math.min(100,Math.round((cur-start)/span*100)));
    const done=cur>0&&(up?cur>=tgt:cur<=tgt);
    return {id:String(g.id),type:g.type,title,cur,target:tgt,start,pct:done?100:pct,done,curTxt,tgtTxt,ex:String(g.ex||''),eta:done?0:eta(pts.filter(p=>p[0]>=(+g.created||0)-90*864e5),tgt,up),created:+g.created||0,
      startTxt:g.type==='run'?(start?fmtT(start):''):(String(Math.round(start*10)/10).replace('.',',')+' kg')}; }); }
function goalAdd(o){ const c=C(), S=c.S(); S.set.goals ||= []; const t=String(o.type), id='g_'+Date.now().toString(36); let start=0;
  if(t==='lift'){ if(!o.ex) return; const g={id,type:t,ex:String(o.ex),target:+o.target,created:Date.now()}; S.set.goals.push(g); start=goalsView().find(x=>x.id===id)?.cur||0; g.start=start; }
  else if(t==='run'){ const g={id,type:t,dist:String(o.dist||'10k'),target:+o.target,created:Date.now()}; S.set.goals.push(g); g.start=goalsView().find(x=>x.id===id)?.cur||0; }
  else if(t==='weight'){ S.set.goals.push({id,type:t,target:+o.target,created:Date.now(),start:+c.body().w||0}); }
  c.save(); }

/* ---------- bilans du mois et de l'année (stories) ---------- */
function recap(kind,y,mo){ const c=C(), S=c.S(), all=S.log;
  const a=kind==='year'?new Date(y,0,1):new Date(y,mo,1), z=kind==='year'?new Date(y+1,0,1):new Date(y,mo+1,1);
  const L=all.filter(l=>l.start>=+a&&l.start<+z), gym=L.filter(l=>kindOf(l)==='gym'), run=L.filter(l=>l.kind==='run'), bike=L.filter(l=>l.kind==='bike');
  const hours=Math.round(L.reduce((s,l)=>s+Math.max(0,((l.end||l.start)-l.start)/36e5||(l.sec||0)/3600),0));
  const vol=Math.round(gym.reduce((s,l)=>s+(+l.vol||0),0)), kmR=Math.round(run.reduce((s,l)=>s+(+l.km||0),0)), kmB=Math.round(bike.reduce((s,l)=>s+(+l.km||0),0)), elev=Math.round([...run,...bike].reduce((s,l)=>s+(+l.elev||0),0));
  const sets=new Map(); for(const l of gym) for(const e of l.ex||[]) { const k=e.id, n=(e.sets||[]).filter(s=>s.ok!==false&&s.t!=='e').length; if(n) sets.set(k,(sets.get(k)||0)+n); }
  const fav=[...sets.entries()].sort((p,q)=>q[1]-p[1]).slice(0,3).map(([id,n])=>({n:String(c.allEx().get(id)?.n||id),sets:n,m:String(c.metaOf(id)?.m||'')}));
  const muscles=new Map(); for(const [id,n] of sets){ const m=c.metaOf(id)?.m; if(m) muscles.set(m,(muscles.get(m)||0)+n); }
  const topMuscle=[...muscles.entries()].sort((p,q)=>q[1]-p[1])[0]?.[0]||'';
  const prs=gym.flatMap(l=>(l.prs||[]).map(p=>String(p))); const longRun=run.reduce((m,l)=>Math.max(m,+l.km||0),0), longBike=bike.reduce((m,l)=>Math.max(m,+l.km||0),0);
  const months=kind==='year'?[...Array(12)].map((_,i)=>L.filter(l=>new Date(l.start).getMonth()===i).length):[];
  const bestMonth=months.length?months.indexOf(Math.max(...months)):-1;
  const days=['dimanche','lundi','mardi','mercredi','jeudi','vendredi','samedi'], wd=[0,0,0,0,0,0,0]; for(const l of L) wd[new Date(l.start).getDay()]++;
  const hrs=[0,0,0,0]; for(const l of L){ const h=new Date(l.start).getHours(); hrs[h<11?0:h<14?1:h<18?2:3]++; }
  const moment=['le matin','le midi',"l'après-midi",'le soir'][hrs.indexOf(Math.max(...hrs))];
  // plus longue série de semaines validées dans la période
  const goal=+S.set.goal||1, W=7*864e5, mon=t=>{ const d=new Date(t); d.setHours(0,0,0,0); d.setDate(d.getDate()-(d.getDay()+6)%7); return +d; }, wc=new Map(); for(const l of L) wc.set(mon(l.start),(wc.get(mon(l.start))||0)+1);
  let best=0,cur=0; for(let w=mon(+a); w<+z; w=mon(w+W+DAYMS/2)){ if((wc.get(w)||0)>=goal){ cur++; best=Math.max(best,cur); } else cur=0; }
  const actDays=new Set(L.map(l=>new Date(l.start).toDateString())).size;
  const total=L.length, share=k=>total?(k/total):0;
  const profile=!total?{t:'En préparation',e:'🌱',d:"Ta prochaine période sera la bonne."}:share(gym.length)>0.75?{t:'Bête de salle',e:'🦍',d:'La fonte, c\'est ton terrain de jeu.'}:share(run.length+bike.length)>0.75?{t:"Machine d'endurance",e:'🫀',d:'Les kilomètres ne te font pas peur.'}:best>=8?{t:'Régularité absolue',e:'🔥',d:'Semaine après semaine, tu ne lâches rien.'}:{t:'Couteau suisse',e:'🧰',d:'Muscu, course, vélo : tu touches à tout.'};
  const label=kind==='year'?String(y):a.toLocaleDateString('fr-FR',{month:'long',year:'numeric'});
  return {kind,y,m:mo,label,total,gym:gym.length,run:run.length,bike:bike.length,hours,vol,kmR,kmB,elev,fav,topMuscle,prs:prs.slice(0,8),prCount:prs.length,longRun:Math.round(longRun*10)/10,longBike:Math.round(longBike),
    months,bestMonth,bestMonthName:bestMonth>=0?new Date(y,bestMonth,1).toLocaleDateString('fr-FR',{month:'long'}):'',bestDay:total?days[wd.indexOf(Math.max(...wd))]:'',moment:total?moment:'',streak:best,actDays,profile}; }
function recapsAvail(){ const now=new Date(), y=now.getFullYear(), m=now.getMonth(), d=now.getDate(), S=C().S(), first=S.log.length?Math.min(...S.log.map(l=>+l.start||Date.now())):Date.now(), out=[];
  // l'année : seulement du 1er décembre au 15 janvier
  if(m===11) out.push({kind:'year',y,m:0,label:'Ton année '+y,hot:true}); else if(m===0&&d<=15) out.push({kind:'year',y:y-1,m:0,label:'Ton année '+(y-1),hot:true});
  // le mois précédent, mis en avant les 7 premiers jours
  const t=new Date(y,m-1,1); if(+new Date(y,m,1)>first) out.push({kind:'month',y:t.getFullYear(),m:t.getMonth(),label:t.toLocaleDateString('fr-FR',{month:'long',year:'numeric'}),hot:d<=7});
  return out; }
// exercices qui ont un GIF, une photo ou une vidéo
async function sendMediaList(){ try{ await C().media.ready(); const ids=new Set();
  await C().media.tx(st=>{ const q=st.raw.index('ex').openKeyCursor(); q.onsuccess=()=>{ const cur=q.result; if(cur){ ids.add(String(cur.key)); cur.continue(); } }; },true);
  post('medialist',{ids:[...ids].filter(x=>x!=='body'&&!x.startsWith('act:'))}); }catch(_){ post('medialist',{ids:[]}); } }
// fiche complète d'un exercice pour la bibliothèque native
function exInfo(id){ const c=C(), S=c.S(), m=c.metaOf(id)||{}, R=c.REC().get(id), h=exHistN(id), last=h.at(-1);
  const kind={s:'Force',c:'Polyarticulaire',i:'Isolation',a:'Abdos',d:'Cardio',e:'Étirement'}[m.k]||'';
  return {id:String(id),n:String(m.n||c.allEx().get(id)?.n||''),m:String(m.m||''),eq:String((window.EQUIP||{})[m.eq]||''),kind,
    scheme:m.sets?`${m.sets} × ${m.reps}`:'',rest:+m.rest||0,tip:String(m.tip||''),guide:String(S.guides?.[id]||''),q:String(m.q||m.n||''),
    rec:R?{kg:+R.kg||0,r:+R.r||1,e1:Math.round((+R.e1||0)*10)/10,t:+R.t||0}:null,count:h.length,
    last:last?{t:+last.l.start,sets:last.sets.map(z=>({kg:+z.kg||0,r:+z.r||0,w:z.t==='e'}))}:null,spark:h.slice(-12).map(x=>x.best.kg),
    inProgram:S.program.filter(p=>(p.ex||[]).some(e=>e.id===id)).map(p=>String(p.name||''))}; }
// historique d'un exercice de muscu (comme « Par exercice » sur la version web)
function exHistN(id){ const S=C().S(); return S.log.filter(l=>kindOf(l)==='gym'&&(l.ex||[]).some(e=>e.id===id)).sort((a,b)=>a.start-b.start).map(l=>{ const e=l.ex.find(x=>x.id===id), sets=(e.sets||[]).filter(z=>z.ok!==false), w=sets.filter(x=>x.t!=='e');
  const best=w.reduce((b,x)=>(+x.kg>b.kg||(+x.kg===b.kg&&+x.r>b.r))?{kg:+x.kg||0,r:+x.r||0}:b,{kg:0,r:0}); return {l,e,sets,best,vol:w.reduce((a,x)=>a+(+x.kg||0)*(+x.r||0),0)}; }); }
function exoList(){ const c=C(), S=c.S(), REC=c.REC(), ids=[...new Set(S.log.filter(l=>kindOf(l)==='gym').flatMap(l=>(l.ex||[]).map(e=>e.id)))];
  return ids.map(id=>{ const h=exHistN(id); if(!h.length) return null; const R=REC.get(id), last=h.at(-1);
    return {id:String(id),n:String(last.e.n||c.allEx().get(id)?.n||''),m:String(c.metaOf(id)?.m||''),at:+last.l.start,count:h.length,rec:R?`${String(Math.round(R.kg*10)/10).replace('.',',')} kg × ${R.r||1}`:'',e1:R?Math.round(R.e1*10)/10:0,spark:h.slice(-12).map(x=>x.best.kg)}; })
    .filter(Boolean).sort((a,b)=>b.at-a.at); }
function exoDetail(id){ const c=C(), h=exHistN(id); if(!h.length) return {id:String(id),n:'',hist:[]}; const R=c.REC().get(id), bw=+c.body().w||0;
  const best=h.reduce((b,x)=>x.best.kg>b.best.kg?x:b,h[0]);
  return {id:String(id),n:String(h.at(-1).e.n||c.allEx().get(id)?.n||''),since:+h[0].l.start,best:best.best,delta:Math.round((best.best.kg-h[0].best.kg)*10)/10,
    rec:R?{kg:+R.kg||0,r:+R.r||1,t:+R.t||0,e1:Math.round((+R.e1||0)*10)/10,bw:bw?Math.round(R.kg/bw*100)/100:0}:null,
    pts:h.map(x=>({t:+x.l.start,kg:x.best.kg,r:x.best.r})),
    hist:h.slice().reverse().map(x=>({t:+x.l.start,lid:String(x.l.id),vol:Math.round(x.vol),sets:x.sets.map(z=>({kg:+z.kg||0,r:+z.r||0,w:z.t==='e'}))}))}; }
// comparaison d'une course ou d'une sortie vélo avec les précédentes (comme la version web)
function cmpOf(l){ const S=C().S(), run=l.kind==='run', val=x=>run?(x.pace||x.sec/x.km):(x.kmh||x.km/(x.sec/3600));
  const same=S.log.filter(x=>x.kind===l.kind&&x.km&&x.sec), before=same.filter(x=>x.start<l.start), H=[...before.slice(-11),l];
  const goal=run?(+window.PROFILE?.goal?.()||0):0, v=val(l), notes=[], mm=s=>Math.floor(s/60)+':'+String(Math.round(s%60)).padStart(2,'0'), f1=x=>(Math.round(x*10)/10).toString().replace('.',',');
  const p5=before.slice(-5).map(val).filter(isFinite), avg=p5.length?p5.reduce((a,b)=>a+b,0)/p5.length:null;
  if(run){ if(goal) notes.push([v<=goal?'🎯':'🏃',v<=goal?'Objectif '+mm(goal)+'/km atteint !':Math.round(v-goal)+' s/km de plus que ton objectif '+mm(goal)+'.']);
    if(avg) notes.push(Math.abs(avg-v)<1?['➡️','Même allure que la moyenne de tes 5 dernières courses ('+mm(avg)+'/km).']:[v<avg?'📈':'📉',(v<avg?'Plus rapide':'Plus lent')+' que tes 5 dernières courses ('+mm(avg)+'/km) de '+Math.round(Math.abs(avg-v))+' s/km.']);
    if(l.km>=3){ const t=Math.round(l.sec*Math.pow(10/l.km,1.06)), h=Math.floor(t/3600); notes.push(['🔮','À ce rythme, ton 10 km théorique serait d\'environ '+(h?h+' h '+String(Math.floor(t%3600/60)).padStart(2,'0'):Math.floor(t/60)+' min '+String(t%60).padStart(2,'0')+' s')+'.']); } }
  else { if(avg) notes.push([v>avg?'📈':'📉',(v>avg?'Plus rapide':'Plus lent')+' que tes 5 dernières sorties ('+f1(avg)+' km/h).']);
    if(l.elev&&l.km) notes.push(['⛰️',Math.round(l.elev/l.km)+' m de D+ par km'+(l.elev/l.km>12?' : une vraie sortie de grimpeur !':'.')]); }
  const sim=before.filter(x=>Math.abs(x.km-l.km)/l.km<0.15); if(sim.length){ const r=1+sim.filter(x=>run?val(x)<v-0.5:val(x)>v+0.05).length; notes.push(['🏅',(r===1?'Ta meilleure':r+'ᵉ meilleure')+' sur '+(sim.length+1)+' sorties de distance proche (±15 %).']); }
  const longest=Math.max(0,...before.map(x=>x.km)); if(before.length&&l.km>longest) notes.push(['🚀','Ta plus longue '+(run?'course':'sortie')+' : '+f1(l.km)+' km.']);
  return {run,goal,avg:avg||0,notes,rows:H.filter(x=>isFinite(val(x))).map(x=>({t:+x.start,v:Math.round(val(x)*100)/100,km:Math.round(x.km*10)/10,me:x===l}))};
}
function v3More(){
  const c=C(), S=c.S(), now=Date.now(), logs=S.log;
  // calendrier : séances faites (400 j) et prévues (60 j)
  const days={};
  for(const l of logs){ if(l.start<now-400*DAYMS) continue; const k=dayKey(l.start); (days[k] ||= {k:[],n:[],p:[],i:[],s:[]}); days[k].k.push(kindOf(l)); days[k].n.push(l.name||'Séance'); days[k].i.push(String(l.id)); days[k].s.push(kindOf(l)==='gym'?`${Math.round(l.vol||0).toLocaleString('fr-FR')} kg`:`${(+l.km||0).toLocaleString('fr-FR',{maximumFractionDigits:1})} km`); }
  for(let i=0;i<60;i++){ const day=new Date(); day.setDate(day.getDate()+i); day.setHours(0,0,0,0);
    for(const p of window.VIEWS.plansAll(+day)){ const t=p.kind==='muscu'?S.program.find(x=>x.id===p.sid):null; const k=dayKey(+day);
      (days[k] ||= {k:[],n:[],p:[],i:[],s:[]}); days[k].p.push((t?.name||p.name||(p.kind==='run'?'Course':p.kind==='bike'?'Vélo':'Séance'))+'|'+(p.kind==='muscu'?'gym':p.kind)); (days[k].pp ||= []).push(planItem(p,+day)); } }
  // performances
  const mon=new Date(); mon.setDate(mon.getDate()-(mon.getDay()+6)%7); mon.setHours(0,0,0,0);
  const weeks=(f,v)=>[...Array(12)].map((_,i)=>{const a=+mon-(11-i)*7*DAYMS,b=a+7*DAYMS; return logs.filter(l=>l.start>=a&&l.start<b&&f(l)).reduce((n,l)=>n+v(l),0);});
  const gym=logs.filter(l=>kindOf(l)==='gym'), run=logs.filter(l=>l.kind==='run'), bike=logs.filter(l=>l.kind==='bike');
  const months=[...Array(6)].map((_,i)=>{const d=new Date(); d.setDate(1); d.setHours(0,0,0,0); d.setMonth(d.getMonth()-(5-i)); const e=new Date(d); e.setMonth(e.getMonth()+1);
    return {m:d.toLocaleDateString('fr-FR',{month:'short'}),t:Math.round(gym.filter(l=>l.start>=+d&&l.start<+e).reduce((n,l)=>n+(+l.vol||0),0))};});
  const REC=c.REC(), recs=[...REC.entries()].map(([id,r])=>({id:String(id),n:r.n||c.allEx().get(id)?.n||'',kg:+r.kg||0,r:+(r.r||1),e1:+r.e1||0,eq:String(c.metaOf(id)?.eq||'B')})).filter(r=>r.n);
  const exCount={}; for(const l of gym) for(const x of (l.ex||[])) exCount[x.id]=(exCount[x.id]||0)+1;
  const exList=Object.entries(exCount).sort((a,b)=>b[1]-a[1]).slice(0,8).map(([id])=>{ const r=REC.get(id)||REC.get(+id);
    const hist=gym.filter(l=>(l.ex||[]).some(x=>String(x.id)===id)).sort((a,b)=>a.start-b.start).slice(-8).map(l=>Math.max(0,...l.ex.filter(x=>String(x.id)===id).flatMap(x=>x.sets.filter(s=>s.t!=='e').map(s=>+s.kg||0))));
    return {id,n:c.allEx().get(id)?.n||r?.n||id,rec:r?(+r.kg)+' kg × '+(r.r||1):'',hist};});
  const dur=l=>((l.end||l.start)-l.start)/6e4;
  const perf={gym:{count:gym.length,tons:Math.round(gym.reduce((n,l)=>n+(+l.vol||0),0)),records:gym.reduce((n,l)=>n+(l.prs?.length||0),0),
      avg:gym.length?Math.round(gym.reduce((n,l)=>n+dur(l),0)/gym.length):0,weeks:weeks(l=>kindOf(l)==='gym',()=>1),months,e1:[...recs].sort((a,b)=>b.e1-a.e1).slice(0,6),ex:exList},
    run:{count:run.length,km:Math.round(run.reduce((n,l)=>n+(+l.km||0),0)*10)/10,longest:Math.round(Math.max(0,...run.map(l=>+l.km||0))*10)/10,
      pace:Math.min(...run.filter(l=>l.pace>0).map(l=>+l.pace),99999),weeks:weeks(l=>l.kind==='run',l=>+l.km||0)},
    bike:{count:bike.length,km:Math.round(bike.reduce((n,l)=>n+(+l.km||0),0)),longest:Math.round(Math.max(0,...bike.map(l=>+l.km||0))),
      weeks:weeks(l=>l.kind==='bike',l=>+l.km||0)}};
  if(perf.run.pace>=99999) perf.run.pace=0;
  // réglages (lecture)
  const P=window.PROFILE, sp={gym:'Muscu',run:'Course',bike:'Vélo'};
  const settings={sports:P.sports().map(k=>sp[k]||k).join(', '),pace:P.goalTxt?.()||'',fcmax:+P.fcmax?.()||0,ftp:+S.set.ftp||0,rem:remCfg(),perWeek:+S.set.goal||1,exRest:+S.set.exRest||90,
    theme:String(S.set.theme||'verre'),objective:String(S.tools?.cal?.goal||'')};
  // modèles détaillés
  const models=S.program.filter(p=>p.kind!=='pr').map(p=>({id:String(p.id),ex:p.ex.map(e=>({id:String(e.id),n:c.allEx().get(e.id)?.n||e.n||'',sets:+e.sets||3,reps:String(e.reps||''),rest:+e.rest||90,ss:!!e.ss,m:[c.metaOf(e.id)?.m].filter(Boolean)})),
    last:+(S.log.filter(l=>l.sid===p.id).sort((a,b)=>b.start-a.start)[0]?.start||0)}));
  let nutri=null; try{ nutri=window.NUTRI?.full?.()||null; }catch(_){}
  const bw=(S.body.weights||[]).map(w=>({t:+w.t,kg:+w.kg})), meas=(S.body.meas||[]).map(m=>({t:+m.t,bras:+m.bras||0,taille:+m.taille||0,cuisses:+m.cuisses||0,poitrine:+m.poitrine||0}));
  return {cal:days,perf,records:recs,settings,models,nutri,badges:window.V3_BADGES?.()||null,goals:goalsView(),recaps:recapsAvail(),body:{weights:bw,meas,logs:logs.map(l=>+l.start),comp:(S.body.comp||[]).slice(-120).map(r=>({t:+r.t,fat:+r.fat||0,lean:+r.lean||0,bmi:+r.bmi||0}))}};
}
async function sendPhotos(){
  try{ await C().media.ready(); const L=(await C().media.list('body')).sort((a,b)=>(a.t||a.k)-(b.t||b.k)); const out=[];
    for(const m of L){ try{ const bmp=await createImageBitmap(m.blob), sc=Math.min(1,900/Math.max(bmp.width,bmp.height)), cv=document.createElement('canvas');
      cv.width=Math.round(bmp.width*sc); cv.height=Math.round(bmp.height*sc); cv.getContext('2d').drawImage(bmp,0,0,cv.width,cv.height);
      out.push({k:String(m.k),t:+(m.t||m.k)||0,data:cv.toDataURL('image/jpeg',.82)}); }catch(_){} }
    post('photos',{list:out});
  }catch(_){ post('photos',{list:[]}); }
}
const TECHS=['Dégressive','Partielles','Tempo','Unilatéral','Forcées','Négatives','Explosives','Pause','Rest-pause','Isométrie'];
let mediaSent='';
async function sendMedia(id){
  try{ await C().media.ready(); const list=await C().media.list(id); const m=list[0]; if(!m){post('media',{id,data:''});return;}
    const r=new FileReader(); r.onload=()=>post('media',{id,mime:String(m.type||''),data:String(r.result)}); r.readAsDataURL(m.blob);
  }catch(_){post('media',{id,data:''});}
}
function refreshScreen() {
  if (!on || !C() || !window.VIEWS?.plannedToday) return;
  const screen=dashboard(), key=JSON.stringify(screen);
  const slot=screen.agenda[0];
  { const v=screen.v3, h=v?.home, tp=(h?.todayPlans||[]).find(p=>!p.done), pl=h?.planned, done=h?.done?.[0];
    brief={next:slot?.name||'Mes séances',at:slot?.at,flame:+(h?.flame??screen.flame)||0,volume:screen.volume,
      kind:done?done.kind:(pl?'gym':(tp?.kind||'')),today:done?String(done.name):(pl?String(pl.name):(tp?String(tp.name):'')),
      sub:done?'Fait ✓':(pl?`${pl.count} exercices · ${pl.minutes} min`:(tp?(tp.moment||'Prévu'):'Jour de repos')),state:done?'done':(pl||tp?'todo':'rest'),
      week:(h?.week||[]).map(Number),sessions:+(h?.sessions||0),goal:+(h?.goal||0),sid:pl?String(pl.id||''):''}; }
  if (key!==screenKey) { screenKey=key; post('screen',{screen}); }
}
/* La fin de séance est un écran SwiftUI (V3EndSheet) : on retire l'ancien écran web et on prévient l'app. */
function endNative(){ const o=document.querySelector('.endscreen'); if(!o) return; o.remove(); const l=C().S().log.at(-1); if(l) post('ended',{id:String(l.id)}); }
function indoorFinish(d,end,distance) {
  const c=C(),S=c.S(),kind=d.sid==='indoor-run'?'run':'bike';
  const km=Math.max(0,Number(distance)||0),sec=Math.max(1,Math.round((end-d.start)/1000));
  const l={id:d.id,name:d.name,kind,km,sec,start:d.start,end,ex:[],elev:0,vol:0,hide:true,src:'indoor',pulse:d.pulse||[],activeKcal:d.activeKcal};
  if(km && kind==='run') l.pace=Math.round(sec/km);
  if(km && kind==='bike') l.kmh=Math.round(km*36000/sec)/10;
  if(l.pulse.length) l.hr=Math.round(l.pulse.reduce((n,x)=>n+x[1],0)/l.pulse.length);
  S.log.push(l); S.draft=null; c.save(); c.go('progress');
}

function command(m) {
  const c=C(), S=c.S(), d=S.draft;
  if(m.op==='palette'){ document.documentElement.dataset.palette=m.value;return; }
  if(m.op==='loginView' && window.AUTH?.gate()){
    if(m.value==='classic')classic=true;
    else if(m.value==='local')document.querySelector('[data-au=local]')?.click();
    refreshScreen();return;
  }
  /* Connexion et création de compte dans l'app : elle a reçu un jeton du serveur ; on ouvre la session côté web. */
  if(m.op==='gtoken'){ (async()=>{ const Y=window.SYNC, tok=String(m.value||''); if(!Y||!/^[0-9a-f]{64}$/.test(tok)) return post('gres',{ok:false,err:'Jeton invalide'});
      try{ const r=await Y.request('/me',{headers:{Authorization:'Bearer '+tok},cache:'no-store'}); const u=await r.json(); if(!r.ok||!u.u) throw new Error(u.error||'Connexion refusée');
        await window.AUTH.enter({token:tok,user:u}); post('gres',{ok:true}); refreshScreen(); }catch(e){ post('gres',{ok:false,err:String(e?.message||'Erreur')}); } })(); return; }
  if (!c || window.AUTH?.gate()) return;
  if(m.op==='setup') {
    const days=m.days.filter(n=>Number.isInteger(n)&&n>=0&&n<=6);
    if(!days.length || !['prise','maintien','perte'].includes(m.value)) return;
    S.set.goal=days.length;
    S.tools ||= {}; S.tools.cal ||= {}; S.tools.cal.goal=m.value;
    S.plans=(S.plans||[]).filter(p=>!p.quickSetup);
    const templates=S.program.filter(p=>p.kind!=='pr'&&p.ex?.length);
    if(templates.length) days.forEach((n,i)=>{
      S.plans.push({id:'routine_'+n,kind:'muscu',sid:templates[i%templates.length].id,name:'',days:[n],repeat:'week',from:new Date().setHours(0,0,0,0),moment:m.hour<11?'matin':m.hour<14?'midi':m.hour<18?'apm':'soir',hour:m.hour,quickSetup:true});
    });
    c.save(); c.render(); sync(); return;
  }
  if(m.op==='closeForm'){c.closeSheet();sync();return;}
  if(m.op==='pageTap'||m.op==='pageInput'){
    const el=pageActions.get(m.value);
    if(!el?.isConnected || !!el.closest('#sheet')===document.getElementById('sheet')?.hidden || el.disabled)return;
    if(el.closest('.endscreen') && el.matches('[data-es]')) classic=false;
    if(m.op==='pageInput' && el.matches('textarea,input,select')) {
      const value=String(m.text||'');
      if(el.dataset.prof)el.setAttribute('data-pending','1');
      el.value=el.type==='number'?value.replace(',','.'):value;
      el.dispatchEvent(new Event('input',{bubbles:true}));
      if(el.isConnected && el.tagName==='SELECT')el.dispatchEvent(new Event('change',{bubbles:true}));
    } else if(m.op==='pageTap' && el.matches('button')){
      if(el.type==='submit' && el.form && !el.form.checkValidity())c.toast('Vérifie les champs obligatoires et les valeurs numériques.');
      else {
        if(el.matches('[data-act=saveset]')){
          for(const input of document.querySelectorAll('#app [data-prof][data-pending]')){
            input.dispatchEvent(new Event('change',{bubbles:true}));delete input.dataset.pending;
          }
        }
        el.click();
      }
    }
    sync();return;
  }
  if(m.op==='exercise' && c.allEx().has(m.value)){classic=false;window.DESK.openEx(m.value);sync();return;}
  if(m.op==='section'){
    if(m.value==='body'){c.go('me');sync();return;}
    const el=[...document.querySelectorAll('#app [data-pl=sub],#app [data-jr=tab]')].find(x=>x.dataset.v===m.value);
    el?.click(); sync();return;
  }
  if(m.op==='model'){
    if(!document.querySelector('.model-stack'))return;
    if(m.action==='schedule' && S.program.some(p=>String(p.id)===m.value)) c.planNew(m.value);
    else if(m.action==='open' && S.program.some(p=>String(p.id)===m.value)) {window.VIEWS.modelsOpen(m.value);c.render();}
    else if(m.action==='new')document.querySelector('[data-md=new]')?.click();
    else if(m.action==='generate')document.querySelector('[data-gn=start]')?.click();

    sync();return;
  }
  if (m.op==='calendar') {
    classic=false; window.VIEWS.calendarAt(m.at,m.value); c.go('program');
    if(m.value) requestAnimationFrame(()=>document.getElementById('sdet')?.scrollIntoView());
    sync(); return;
  }
  if (m.op==='classic') { classic=true; refreshScreen(); return; }
  classic=false;
  if(m.op==='open'){ const [k,v]=String(m.value).split(':'); const V=window.VIEWS;
    if(k==='tool') press({act:'tool',k:v});
    else if(k==='program'){ V.seancesSub(v||'modeles'); V.modelsOpen?.(null); c.go('program'); }
    else if(k==='progress'){ c.openSection('progress'); if(v) setTimeout(()=>document.querySelector(`[data-jr=tab][data-v="${CSS.escape(v)}"]`)?.click(),0); }
    else if(k==='settings'){ V.settingsGoto(v||'reglages'); c.go('settings'); }
    else if(k==='acct'){ command({op:'acctdo',value:v}); return; }
    else if(['me','compare','succes','tools','home'].includes(k)) c.openSection(k);
    sync(); return; }
  if(m.op==='guide' && d){ const e=d.ex[d.cur]; if(e){ S.guides ||= {}; S.guides[e.id]=String(m.value).slice(0,500); c.save(); } sync(); return; }
  if(m.op==='detail'){ c.openSection('progress'); setTimeout(()=>{ const b=document.createElement('button'); b.dataset.jr='detail'; b.dataset.v=String(m.value); b.hidden=true; document.getElementById('app')?.append(b); b.click(); b.remove(); },0); return; }
  if(m.op==='setpref'){ const v=m.value, k=String(m.key||'');
    if(k==='goal'){ const n=parseInt(v); if(n>=1&&n<=14) S.set.goal=n; }
    else if(k==='exRest'){ const n=parseInt(v); if(n>=15&&n<=600) S.set.exRest=n; }
    else if(k==='fcmax'){ const n=parseInt(v); if(n>120&&n<230){ S.set.fcmax=n; if(S.set.zones) delete S.set.zones.hr; } }
    else if(['obj','gym','spotify'].includes(k)){ const t=String(v||'').trim().slice(0,200); if(k==='spotify'&&t&&!/^https:\/\/open\.spotify\.com\//.test(t)){ c.toast('Lien Spotify invalide'); } else { if(t) S.set[k]=t; else delete S.set[k]; } }
    else if(k==='rem'){ const o=m.rem; S.set.rem={...remCfg(),...(typeof o==='object'&&o?o:{})}; lastRem=''; }
    else if(k==='ftp'){ const n=parseInt(v); if(n>=80&&n<=600) S.set.ftp=n; else delete S.set.ftp; }
    else if(k==='goalPace'){ const n=parseInt(v); if(n>=150&&n<=600) S.set.goalPace=n; else delete S.set.goalPace; }
    else if(k==='sports'){ const L=String(v).split(',').filter(x=>['gym','run','bike'].includes(x)); if(L.length) S.set.sports=L; }
    c.save(); c.render(); sync(); return; }
  if(m.op==='tpl'){ const p=S.program.find(x=>String(x.id)===String(m.value)); if(!p){ sync(); return; } const a=m.action, i=+m.i;
    if(a==='move' && Number.isInteger(i) && Number.isInteger(+m.j)){ const [x]=p.ex.splice(i,1); if(x) p.ex.splice(Math.max(0,Math.min(p.ex.length,+m.j)),0,x); }
    else if(a==='del' && p.ex[i]) p.ex.splice(i,1);
    else if(a==='set' && p.ex[i]){ const e=p.ex[i]; if(m.field==='sets'){ const n=parseInt(m.v); if(n>=1&&n<=12) e.sets=n; } else if(m.field==='reps'){ e.reps=String(m.v).slice(0,12); } else if(m.field==='rest'){ const n=parseInt(m.v); if(n>=0&&n<=900) e.rest=n; } }
    else if(a==='rename'){ const t=String(m.v||'').trim().slice(0,40); if(t) p.name=t; }
    else if(a==='add'){ press({act:'pickex',id:String(m.v),target:'program',si:String(S.program.indexOf(p))}); }
    c.save(); c.render(); sync(); return; }
  // texte et photos pour le fil d'actu (la note privée reste à part)
  if(m.op==='actpub'){ const l=S.log.find(x=>String(x.id)===String(m.value)); if(l){ const txt=String(m.txt||'').trim().slice(0,500), ph=(Array.isArray(m.ph)?m.ph:[]).map(String).filter(x=>/^[0-9a-f]{24}$/.test(x)).slice(0,4), nm=String(m.name||'').trim().slice(0,80); if(nm) l.name=nm; if(txt||ph.length) l.pub={txt,ph}; else delete l.pub; l.hide=!!m.hide; if(!l.hide) delete l.hide; c.save(); c.render(); sync(); window.SYNC?.run?.(); } command({op:'analysis',value:m.value}); return; }
  if(m.op==='exo'){ post('exo',exoDetail(String(m.value))); return; }
  if(m.op==='analysis'){ const l=S.log.find(x=>String(x.id)===String(m.value)); if(!l){ post('analysis',{id:String(m.value)}); return; }
    if((l.kind==='run'||l.kind==='bike') && window.ACT?.detail){ (async()=>{ const D=await window.ACT.detail(l); if(!D||!D.s||!(D.s.t||[]).length){ post('noroute',{id:String(l.id),off:!navigator.onLine}); return; }
      const s=D.s, n=(s.t||[]).length, step=Math.max(1,Math.ceil(n/900)), ok=a=>Array.isArray(a)&&a.length===n;
      const pick=a=>ok(a)?a.filter((_,i)=>i%step===0).map(v=>v==null||!isFinite(+v)?-1:+v):[];
      const ll=ok(s.ll)?s.ll.filter((_,i)=>i%step===0).map(p=>Array.isArray(p)&&p.length>=2?[+p[0],+p[1]]:[0,0]):[];
      // temps passé par zone, calculé sur toutes les données
      const Z=window.PROFILE?.zones?.()||{hr:[130,162,178,194]}, run=l.kind==='run';
      const zt=(val,b,k)=>{ if(!ok(s.t)) return null; const out=Array(k).fill(0); let any=0; for(let i=1;i<n;i++){ const v=val(i); if(v==null||!isFinite(v)) continue; any=1; const dt=Math.min(30,s.t[i]-s.t[i-1]); let z=b.findIndex(x=>v<=x); if(z<0) z=k-1; out[z]+=dt; } return any?out:null; };
      const zones=[];
      const hrT=ok(s.hr)?zt(i=>s.hr[i]>40?s.hr[i]:null,Z.hr,5):null;
      if(hrT) zones.push({k:'hr',sec:hrT,b:Z.hr,src:Z.src==='strava'?'Zones de ton compte Strava.':'Zones calculées sur ta FC max ('+(window.PROFILE?.fcmax?.()||'')+' bpm).'});
      if(run&&Z.pace&&ok(s.v)){ const pt=zt(i=>s.v[i]>1.2?-1000/s.v[i]:null,Z.pace.map(x=>-x),6); if(pt) zones.push({k:'pace',sec:pt,b:Z.pace,src:(Z.paceT?'Zones estimées sur ta meilleure course de l\'année (seuil vers '+Math.floor(Z.paceT/60)+':'+String(Z.paceT%60).padStart(2,'0')+' /km). ':'')+'Allure réelle, sans correction de la pente.'}); }
      const W=ok(s.w)?s.w:null, ftp=+S.set.ftp||0;
      if(!run&&W&&ftp){ const pw=zt(i=>W[i]==null?null:+W[i],[.55,.75,.9,1.05,1.2].map(f=>Math.round(f*ftp)),6); if(pw) zones.push({k:'power',sec:pw,b:[.55,.75,.9,1.05,1.2].map(f=>Math.round(f*ftp)),src:'Zones de Coggan sur ta FTP ('+ftp+' W, modifiable dans Réglages).'}); }
      post('route',{id:String(l.id),run,ll,t:pick(s.t),d:pick(s.d),v:pick(s.v),hr:pick(s.hr),alt:pick(s.alt),w:W?pick(W):[],
        dist:+D.dist||0,moving:+D.moving||0,elev:+D.elev||0,hrAvg:+D.hrAvg||0,hrMax:+D.hrMax||0,cad:+D.cad||0,vMax:+D.vMax||0,watts:+D.watts||0,ftp,zones,cal:+D.cal||0,elapsed:+D.elapsed||0,goal:run?+window.PROFILE?.goal?.()||0:0,
        splits:(D.splits||[]).map(x=>({km:+x.km||0,sec:+x.sec||0,hr:+x.hr||0,elev:+(x.elev||x.dz||0)})),
        efforts:(D.efforts||[]).filter(e=>e.sec).map(e=>({n:String(e.name||''),sec:+e.sec,dist:+e.dist||0,pr:e.pr===1||e.pr_rank===1}))});
    })(); }
    const dur=Math.round(((l.end||l.start)-l.start)/6e4);
    post('analysis',{id:String(l.id),name:l.name||'Séance',kind:kindOf(l),start:+l.start,minutes:dur,km:+l.km||0,sec:+l.sec||0,elev:+l.elev||0,hr:+(l.hr||l.avgHr||0),
      cmp:(l.kind==='run'||l.kind==='bike')&&l.km&&l.sec?cmpOf(l):null,kcal:+(l.kcal||0),vol:Math.round(+l.vol||0),prs:(l.prs||[]).map(String),feel:String(l.feel||''),note:String(l.note||''),hide:!!l.hide,pub:{txt:String(l.pub?.txt||''),ph:(l.pub?.ph||[]).map(String)},
      ex:(l.ex||[]).map(x=>({n:x.n||c.allEx().get(x.id)?.n||'',sets:(x.sets||[]).filter(z=>z.ok!==false).map(z=>({t:z.t||'',kg:+z.kg||0,r:+(z.r||0)})),
        vol:Math.round((x.sets||[]).filter(z=>z.t!=='e').reduce((a,z)=>a+(+z.kg||0)*(+z.r||0),0))}))}); return; }
  if(m.op==='history'){ const L=S.log.slice().sort((a,b)=>b.start-a.start).slice(0,400).map(l=>({id:String(l.id),name:l.name||'Séance',kind:kindOf(l),at:+l.start,
      sub:kindOf(l)==='gym'?`${Math.round(l.vol||0).toLocaleString('fr-FR')} kg · ${Math.round(((l.end||l.start)-l.start)/6e4)} min${l.prs?.length?' · '+l.prs.length+' PR':''}`:`${(+l.km||0).toLocaleString('fr-FR',{maximumFractionDigits:1})} km${l.sec?' · '+Math.round(l.sec/60)+' min':''}`}));
    post('history',{list:L}); return; }
  /* Nutrition V3 : une question, une réponse (voir API dans nutri2.js). */
  if(m.op==='nut'){ const rid=String(m.rid||''), fn=String(m.fn||''); try{ const M=fn.startsWith('solo')?window.SOLO:fn.startsWith('strava')?window.STRAVA:fn.startsWith('ami')?window.AMI:fn.startsWith('salle')?window.SALLE:fn.startsWith('coachia')?window.COACHIA:fn.startsWith('coach')?window.COACH:fn.startsWith('forme')?window.FORME:window.NUTRI, no=e=>post('nut',{rid,ok:false,data:null,err:String(e?.message||'Erreur')}), yes=data=>{ post('nut',{rid,ok:true,data}); if(M.writes(fn)) sync(); }, data=M.call(fn,m.a);
    if(typeof data?.then==='function') data.then(yes).catch(no); else yes(data); }catch(e){ post('nut',{rid,ok:false,data:null,err:String(e?.message||'Erreur')}); } return; }
  if(m.op==='nsearch'){ post('nsearch',{list:window.NUTRI?.search?.(m.value)||[]}); return; }
  if(m.op==='eat'){ const g=Math.round(+m.g); if(g>0&&g<3000) window.NUTRI?.add?.(String(m.value),g); c.render(); sync(); return; }
  if(m.op==='addphoto'){ (async()=>{ try{ const b=await (await fetch(String(m.value))).blob(); await c.media.ready(); await c.media.tx(st=>st.add({ex:'body',private:true,blob:b,type:b.type||'image/jpeg',t:Date.now()})); c.toast('Photo ajoutée'); c.render(); sendPhotos(); }catch(_){ c.toast('Photo non enregistrée'); } })(); return; }
  if(m.op==='delphoto'){ (async()=>{ try{ await c.media.ready(); const k=isNaN(+m.value)?m.value:+m.value; await c.media.tx(st=>st.delete(k)); c.render(); sendPhotos(); }catch(_){} })(); return; }
  if(m.op==='tech2' && d){ const e=d.ex[d.cur], v=String(m.value); if(e && TECHS.includes(v)){ e.tech=e.tech||[]; e.tech=e.tech.includes(v)?e.tech.filter(x=>x!==v):[...e.tech,v]; c.save(); c.render(); } sync(); return; }
  if(m.op==='addex2' && d){ press({act:'pickex',id:String(m.value),target:'draft',si:''}); setTimeout(sync,50); return; }
  if(m.op==='meas'){ const dk=t=>new Date(t).toDateString(), t=+m.t||Date.now(), orig=+m.orig||0, kg=+m.kg||0, K=['bras','taille','cuisses','poitrine'];
    const mm={t}; let any=false; for(const k of K){ const x=+m[k]||0; if(x>0){ mm[k]=x; any=true; } }
    S.body.weights=S.body.weights||[]; S.body.meas=S.body.meas||[];
    if(m.del){ S.body.weights=S.body.weights.filter(w=>dk(w.t)!==dk(orig||t)); S.body.meas=S.body.meas.filter(x=>dk(x.t)!==dk(orig||t)); }
    else {
      if(orig){ S.body.weights=S.body.weights.filter(w=>dk(w.t)!==dk(orig)); S.body.meas=S.body.meas.filter(x=>dk(x.t)!==dk(orig)); }
      if(kg>20&&kg<400){ S.body.weights=S.body.weights.filter(w=>dk(w.t)!==dk(t)); S.body.weights.push({t,kg}); S.body.weights.sort((a,b)=>a.t-b.t); }
      if(any){ S.body.meas=S.body.meas.filter(x=>dk(x.t)!==dk(t)); S.body.meas.push(mm); S.body.meas.sort((a,b)=>a.t-b.t); }
    }
    c.save(); c.render(); sync(); return; }
  if(m.op==='photos'){ sendPhotos(); return; }
  if(m.op==='sip'){ const k=dayKey(Date.now()); S.water ||= {}; S.water[k]=Math.max(0,(S.water[k]||0)+(+m.value>0?1:-1)); c.save(); sync(); return; }
  if(m.op==='media'){ sendMedia(String(m.value)); return; }
  if(m.op==='acct'){ sendAcct(); return; }
  if(m.op==='acctdo'){ (async()=>{ const Y=window.SYNC, cf=Y?.cfg?.()||{}, a=String(m.value); if(!Y) return;
      try{
        if(a==='save'){ await Y.run({loud:true}); }
        else if(a==='spull'){ cf.strava=true; Y.saveCfg(); await Y.run({loud:true}); }
        else if(a==='sunlink'){ await Y.post('/strava/unlink'); cf.strava=false; Y.saveCfg(); c.toast('Strava déconnecté'); }
        else if(a==='slink'){ const j=await Y.post('/strava/link'); if(j.url){ location.href=j.url; return; } }
        else if(a==='swrite'){ const j=await Y.post('/strava/link',{write:true}); if(j.url){ S.set.stravaEnvoi=true; S.set.stravaDepuis=Date.now(); c.save(); location.href=j.url; return; } }
        else if(a==='invite'){ press({sync:'invite'}); }
        else if(a==='login'){ Y.setLocal(false); c.render(); sync(); return; }
        else if(a==='logout'){ await Y.run(); try{ await Y.api('/auth/logout',{method:'POST'}); }catch(_){} await Y.wipe(); return; }
        else if(a==='guide'){ press({act:'goto',v:'guide'}); sync(); return; }
        else if(a==='ics'){ press({ex:'ics'}); }
        else if(String(a).startsWith('deload')){ const n=+a.slice(6); if(window.DELOAD&&[6,7,8].includes(n)){ window.DELOAD.cfg().every=n; c.save(); } }
      }catch(e){ c.toast('Serveur injoignable pour le moment'); }
      sendAcct(); })(); return; }
  if(m.op==='calget'){ sendCal(); return; }
  if(m.op==='calset'){ S.tools ||= {}; const o=m.c||{}, cal={sex:'h',neat:'moments',sess:6,min:75,int:'moy',goal:'maintien',meals:3,bf:'',...S.tools.cal};
    for(const k of ['sex','neat','int','goal']) if(typeof o[k]==='string') cal[k]=o[k];
    for(const [k,a,b] of [['sess',0,14],['min',10,240],['meals',1,7]]) if(o[k]!=null) cal[k]=Math.min(b,Math.max(a,Math.round(+o[k])));
    if(o.bf!=null) cal.bf=+o.bf>0?Math.min(60,+o.bf):'';
    S.tools.cal=cal; if(o.age) S.body.birth=new Date().getFullYear()-Math.min(90,Math.max(10,+o.age)); if(o.h) S.body.h=Math.min(230,Math.max(120,+o.h));
    c.save(); sendCal(); sync(); return; }
  if(m.op==='coach'){ post('coach',{quick:(c.QUICK?.()||[]).map(String),q:String(S.coachQ||'')}); return; }
  if(m.op==='coachprompt'){ const q=String(m.value||'').trim(); S.coachQ=q; c.save(); post('coachprompt',{p:String(c.coachPrompt?.(q||(c.QUICK?.()||[''])[0])||''),open:!!m.open}); return; }
  if(m.op==='plannew'){ const p=window.VIEWS.planOps?.create(m.p||{}); if(p) c.toast('Séance ajoutée à ton agenda'); else c.toast('Choisis au moins un jour'); c.render(); sync(); return; }
  if(m.op==='plandel'){ window.VIEWS.planOps?.del(String(m.value)); c.render(); sync(); return; }
  if(m.op==='planskip'){ window.VIEWS.planOps?.skip(String(m.value),+m.at||Date.now()); c.render(); sync(); return; }
  if(m.op==='plandone'){ window.VIEWS.planOps?.done(String(m.value),+m.at||Date.now()); c.toast('C\'est noté !'); c.render(); sync(); return; }
  if(m.op==='tplnew'){ const id='s_'+Date.now().toString(36), name=String(m.value||'').trim().slice(0,40)||'Nouvelle séance'; S.program.push({id,name,sub:'',kind:'',ex:[]}); c.save(); c.render(); sync(); post('tplnew',{id}); return; }
  if(m.op==='gendef'){ post('gendef',window.GEN?.native?.def()||{}); return; }
  if(m.op==='gen'){ post('genout',window.GEN?.native?.gen(m.o||{})||{}); return; }
  if(m.op==='genapply'){ window.GEN?.native?.apply(String(m.value||'add'),!!m.plan); c.render(); sync(); post('genapplied',{ok:true}); return; }
  if(m.op==='backup'){ (async()=>{ try{ const {text,count}=await c.backupText(!!m.media), N=2e6, n=Math.ceil(text.length/N)||1, id=Date.now();
      for(let i=0;i<n;i++) post('backupchunk',{id,i,n,count,s:text.slice(i*N,(i+1)*N)}); }catch(e){ post('backupchunk',{id:0,i:0,n:0,count:0,s:'',err:true}); } })(); return; }
  if(m.op==='restorechunk'){ (window.__rst ||= {})[+m.i]=String(m.s||''); if(Object.keys(window.__rst).length<+m.n) return;
    const txt=Array.from({length:+m.n},(_,i)=>window.__rst[i]||'').join(''); window.__rst={};
    (async()=>{ try{ const k=await c.restoreText(txt); c.render(); sync(); post('restored',{ok:true,media:k,log:S.log.length}); }catch(_){ post('restored',{ok:false,media:0,log:0}); } })(); return; }
  /* Social (V2) : passerelle vers le serveur, réservée aux routes /social et /notifs. */
  /* Après suppression du compte : on efface tout sur l'appareil. */
  if(m.op==='wipeall'){ (async()=>{ try{ await window.SYNC?.wipe?.(); }catch(_){} })(); return; }
  if(m.op==='soc'){ (async()=>{ const Y=window.SYNC, rid=String(m.rid||''), path=String(m.path||''), meth=['GET','POST'].includes(m.method)?m.method:'GET';
      const out=(ok,data,err='')=>post('soc',{rid,ok,data:data??null,err});
      if(!(/^\/(social|notifs)(\/|$|\?)/.test(path)||/^\/me(\/(export|delete|premium))?$/.test(path))||path.includes('..')) return out(false,null,'route refusée');
      if(!Y?.on?.()) return out(false,null,'Connecte-toi à ton compte pour utiliser le social.');
      try{ const r=await Y.api(path,meth==='POST'?{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(m.body||{})}:{});
        let j=null; try{ j=await r.json(); }catch(_){}
        if(!r.ok) return out(false,null,(j&&j.error)||('Erreur '+r.status)); out(true,j);
      }catch(e){ out(false,null,String(e?.message||'Serveur injoignable')); }
    })(); return; }
  if(m.op==='acctx'){ (async()=>{ const Y=window.SYNC, a=String(m.value||''), res=(ok,msg,extra={})=>post('acctres',{a,ok,msg,...extra});
      if(!Y?.on?.()) return res(false,'Connecte-toi d\'abord à ton compte.');
      try{
        if(a==='invite'){ const j=await Y.post('/invite'); if(j.inviteOnly)return res(true,'',{text:`Tu fais partie des premiers à essayer Braize, mon app de sport 💪\n\n1. Installe TestFlight (l'app d'Apple pour les versions privées), puis mon app avec le lien que je t'envoie.\n2. Ouvre l'app et crée ton compte.\n\nTout est inclus. Si quelque chose ne va pas : Réglages, puis « Signaler un problème ».`,url:''}); return res(true,'',{text:`Viens t'entraîner avec moi sur Braize 💪 Muscu, course et vélo au même endroit. Crée ton compte avec ce lien (valable une seule fois) : ${j.url}`,url:String(j.url||'')}); }
        if(a==='pw'){ await Y.post('/me',{old:String(m.old||''),pass:String(m.pass||'')}); return res(true,'Mot de passe changé'); }
        if(a==='adlist'){ const L=await (await Y.api('/admin/users')).json(); return res(true,'',{users:(L||[]).map(x=>({name:String(x.name||''),u:String(x.u||''),admin:!!x.admin}))}); }
        /* Page administrateur : une page de comptes à la fois. Un serveur pas encore à jour ne connaît que la liste complète : on la filtre ici. */
        if(a==='adpage'){ const q=String(m.q||''), skip=+m.skip||0, one=x=>({name:String(x.name||''),u:String(x.u||''),admin:!!x.admin,created:+x.created||0,via:String(x.via||'')});
          const r=await Y.api('/admin/accounts?q='+encodeURIComponent(q)+'&skip='+skip); let j;
          if(r.status===404){ const r2=await Y.api('/admin/users'); if(!r2.ok) return res(false,'Liste indisponible.',{q,skip}); const L=(await r2.json()).sort((x,y)=>(y.created||0)-(x.created||0)), s=q.trim().toLowerCase().replace(/^@/,''), F=L.filter(x=>x.u.includes(s)||String(x.name).toLowerCase().includes(s));
            j={total:L.length,recent:L.filter(x=>(x.created||0)>Date.now()-7*864e5).length,found:F.length,users:F.slice(skip,skip+30)}; }
          else { j=await r.json().catch(()=>({})); if(!r.ok) return res(false,j.error||'Liste indisponible.',{q,skip}); }
          return res(true,'',{q,skip,total:j.total,recent:j.recent,found:j.found,users:j.users.map(one)}); }
        if(a==='adcreate'){ const j=await Y.post('/admin/users',{name:String(m.name||''),u:String(m.u||''),pass:String(m.pass||'')}); return res(true,'Profil @'+j.u+' créé'); }
        if(a==='adreset'){ await Y.post('/admin/reset',{u:String(m.u||''),pass:String(m.pass||'')}); return res(true,'Mot de passe de @'+String(m.u||'').toLowerCase()+' changé'); }
      }catch(e){ return res(false,String(e?.message||'Serveur injoignable')); }
    })(); return; }
  if(m.op==='tourdone'){ S.set.guideSeen=true; c.save(); sync(); return; }
  if(m.op==='goaladd'){ goalAdd(m.g||{}); c.render(); sync(); return; }
  if(m.op==='goaldel'){ S.set.goals=(S.set.goals||[]).filter(g=>String(g.id)!==String(m.value)); c.save(); c.render(); sync(); return; }
  if(m.op==='recap'){ post('recap',recap(String(m.kind||'month'),+m.y||new Date().getFullYear(),+m.m||0)); return; }
  if(m.op==='medialist'){ sendMediaList(); return; }
  if(m.op==='exinfo'){ post('exinfo',exInfo(String(m.value))); return; }
  if(m.op==='setguide'){ S.guides ||= {}; const t=String(m.text||'').slice(0,500); if(t) S.guides[String(m.value)]=t; else delete S.guides[String(m.value)]; c.save(); post('exinfo',exInfo(String(m.value))); return; }
  if(m.op==='addmedia'){ (async()=>{ try{ const id=String(m.value), b=await (await fetch(String(m.data))).blob(); await c.media.ready();
      const old=await c.media.list(id); await c.media.tx(st=>{ for(const o of old) st.delete(o.id??o.k); st.add({ex:id,blob:b,type:b.type||String(m.type||'image/gif')}); });
      c.toast('Démo ajoutée'); c.render(); sendMedia(id); sendMediaList(); }catch(_){ c.toast("Impossible d'ajouter ce fichier"); } })(); return; }
  // tous les GIF, photos et vidéos d'exercices (jamais les photos du corps ni les tracés des sorties)
  if(m.op==='delallmedia'){ (async()=>{ try{ await c.media.ready(); let ids=[];
      await c.media.tx(st=>{ const q=st.getAll(); q.onsuccess=()=>{ for(const o of q.result||[]){ const ex=String(o.ex||''); if(!ex||ex==='body'||ex.startsWith('act:')||o.private) continue; ids.push(ex); st.delete(o.k); } }; });
      ids=[...new Set(ids)]; for(const id of ids) post('media',{id,data:''}); sendMediaList(); c.render(); window.SYNC?.run?.(); c.toast(ids.length?'GIF et photos supprimés':'Rien à supprimer'); }catch(_){ c.toast('Suppression impossible, réessaie'); } })(); return; }
  if(m.op==='delmedia'){ (async()=>{ try{ const id=String(m.value); await c.media.ready(); const old=await c.media.list(id); await c.media.tx(st=>{ for(const o of old) st.delete(o.id??o.k); }); post('media',{id,data:''}); sendMediaList(); }catch(_){} })(); return; }

  if(m.op==='goex' && d && Number.isInteger(+m.value) && +m.value>=0 && +m.value<d.ex.length){ d.cur=+m.value; c.save(); c.render(); sync(); return; }
  if (m.op==='start') {
    const p=S.program.find(x=>String(x.id)===m.value);
    if (p && !d) c.start(p.id); else if(d) c.go('workout');
  } else if (m.op==='view') { c.openSection(m.value); }
  else if (m.op==='detail') { window.VIEWS.anaOpen(m.value); c.go('ana'); }
  else if (m.op==='nutrition') press({act:'tool',k:'nutri'});
  else if (m.op==='body') { c.go('me'); }
  else if (m.op==='appearance') { window.VIEWS.settingsGoto('apparence'); c.go('settings'); }
  else if (m.op==='settings') {
    window.VIEWS.settingsGoto('reglages'); c.go('settings');
    if(['account','backup'].includes(m.value)) {classic=true;refreshScreen();}
    if(['account','backup'].includes(m.value)) requestAnimationFrame(()=>document.getElementById('prefs-'+m.value)?.scrollIntoView());
  }
  else if (d && d.id===m.id && d.cur===m.index) {
    const cur=d.ex[d.cur], row=cur.sets[m.row];
    if(['validate','edit'].includes(m.op) && (!(Number(m.kg)>=0 && Number(m.kg)<=5000) || !Number.isInteger(+m.reps) || +m.reps<1 || +m.reps>9999))return;
    if(m.op==='draftField'){
      if(!row || row.ok || cur.n!==m.name || !/^\d*\.?\d*$/.test(m.kg) || !/^\d*$/.test(m.reps) || +m.kg>5000 || +m.reps>9999)return;
      row.kg=m.kg; row.r=m.reps;
      for(const field of ['kg','r']){
        const input=document.querySelector(`input[data-f="${field}"][data-j="${m.row}"]`);
        if(input)input.value=row[field];
      }
      c.save(); return;
    }
    if(m.op==='validate' && row && !row.ok && cur.n===m.name) {
      row.kg=m.kg; row.r=m.reps;
      press({act:'ck',j:String(m.row)});
      post('feedback',{record:!!row.pr});
    } else if (m.op==='finish' && ['indoor-run','indoor-bike'].includes(d.sid)) indoorFinish(d,Date.now(),m.kg);
    else if (m.op==='finish') { c.finish(); endNative(); }
    else if (m.op==='abort') c.discardDraft();
    else if (m.op==='edit' && row?.ok && cur.n===m.name) {
      row.kg=m.kg; row.r=m.reps;
      const best=c.REC().get(cur.id);
      row.pr=!!(best && row.t!=='e' && Number(row.kg)>best.kg);
      c.save(); c.render(); post('feedback',{record:row.pr});
    }
    else if(m.op==='drops' && row?.t==='d' && cur.n===m.name && Array.isArray(m.drops) &&
      m.drops.every(x=>Number(x.kg)>=0 && Number(x.kg)<=5000 && Number.isInteger(+x.r) && +x.r>=0 && +x.r<=9999)){
      row.drops=m.drops.map(x=>({kg:String(x.kg),r:String(x.r)}));c.save();c.render();
    }
    else if(m.op==='note'){d.note=m.value;c.save();const field=document.querySelector('[data-f=note]');if(field)field.value=m.value;}
    else if(m.op==='tech' && [...document.querySelectorAll('[data-act=tech]')].some(b=>b.dataset.v===m.value)) press({act:'tech',v:m.value});
    else if(['stype','delset','undo'].includes(m.op) && row && cur.n===m.name && (m.op!=='undo'||row.ok)){
      press({act:m.op==='undo'?'ck':m.op,j:String(m.row)});
    }
    else if (['addex','techmore','superset','gprev','gnext','plus15','stoprest','addset','skip'].includes(m.op)) press({act:m.op});
  }
  sync();
}
document.addEventListener('click',ev=>{
  if(ev.target.closest('[data-pref-native]')) post('preferences');
  if (ev.target.closest('[data-view]')) { classic=false; queueMicrotask(refreshScreen); }
});

window.__onSaved = e => { window.STRAVA?.saved(e); if(e && (e.ex||[]).length && e.start) post('workoutSaved',{start:+e.start,end:+(e.end||Date.now()),kg:+(C().body().w||70)}); };
/* Les paquets envoyés par l'app passent l'un après l'autre. */
let healthTurn=Promise.resolve();
const health=p=>(healthTurn=healthTurn.then(()=>healthRun(p)).catch(()=>{}));
/* Valeur la plus proche dans une liste [temps, valeur] triée, si elle date de moins de `gap` ms. */
function follow(list,gap) { let j=0; return t=>{ while(j+1<list.length && list[j+1][0]<=t) j++; const a=list[j], b=list[j+1]; if(!a) return NaN; const x=b && Math.abs(b[0]-t)<Math.abs(a[0]-t)?b:a; return Math.abs(x[0]-t)<gap?x[1]:NaN; }; }
/* Une sortie d'Apple Santé donne la même analyse qu'une sortie complète : carte, temps au km, meilleurs efforts, cardio, cadence, puissance.
   Sans GPS (tapis, home-trainer), la distance mesurée par la montre remplace le tracé. */
function healthDetail(a,name) {
  const sort=L=>(L||[]).slice().sort((x,y)=>x[0]-y[0]), hr=follow(sort(a.beats),20000), cad=follow(sort(a.cad),20000), w=follow(sort(a.watts),15000);
  const more=t=>({hr:hr(t)||0,cad:cad(t),w:w(t)}), C0=sort(a.coords), D=sort(a.steps); let pts=[];
  if(C0.length>=10) pts=C0.map(([t,lat,lon,ele])=>({t,lat,lon,ele,...more(t)}));
  else if(D.length>=10) { // mesures parfois espacées d'une minute : on complète toutes les 5 s
    let sum=0, last=a.start; pts=[{t:last,dist:0,...more(last)}];
    for(const [t,m] of D){ if(t<=last){ sum+=m; continue; } const k=t-last>1e4&&t-last<=9e4?Math.ceil((t-last)/5000):1; for(let i=1;i<=k;i++){ const x=last+(t-last)*i/k; pts.push({t:x,dist:sum+m*i/k,...more(x)}); } sum+=m; last=t; } }
  if(!pts.length) return null;
  try { return window.FILEIMP.build({pts,type:a.kind==='run'?'running':'cycling',sess:{asc:a.elev,cal:a.cal}},name).detail; } catch (_) { return null; }
}
async function healthRun({entries=[],weights=[],comp=[],owner,share=false}) {
  const c=C(), S=c.S();
  if (String(S._owner||'')!==owner || window.AUTH?.gate()) return;
  // Braize Solo ne pose pas la question : une nouvelle sortie suit le dernier choix fait dans Braize.
  if (window.CARNET_APP?.solo) { const last=S.log.filter(l=>l.health).at(-1); share=!!last && !last.hide; }
  let added=0, measured=0, failed=0, found=0; const done=[];
  try {
    await c.media.ready();
    for (const a of entries) {
      if (c.S()!==S || String(S._owner||'')!==owner) return;
      const old=S.log.find(l=>l.id===a.id), rich=(a.coords||[]).length>=10||(a.steps||[]).length>=10;
      // déjà là : on complète seulement si le tracé est arrivé après coup
      const fill=old && old.src==='health' && rich;
      // sortie reprise d'une autre app, sans son détail ici : Santé apporte la carte et les courbes, le résumé ne change pas
      const twin=rich && (a.target ? S.log.find(l=>String(l.id)===String(a.target)) : !old && S.log.find(l=>l.kind===a.kind && Math.abs(l.start-a.start)<120000 && !String(l.id).startsWith('imp_')));
      if (twin && !(await window.FILEIMP.detailOf(twin.id).catch(()=>null))) {
        const d=healthDetail(a,twin.name);
        if (d) {
          Object.assign(d,{id:String(twin.id),name:twin.name,moving:+twin.sec||d.moving});
          const ok=await c.media.tx(st=>st.add({ex:'act:'+twin.id,blob:new Blob([JSON.stringify(d)],{type:'application/json'}),type:'application/json',t:Date.now()}));
          if (ok) { done.push(a.id); found++; } else failed++;
          if (a.target) command({op:'analysis',value:String(twin.id)});
          continue;
        }
      }
      // demandée pour une sortie précise : on la remontre, on n'en crée jamais une autre
      if (a.target) { command({op:'analysis',value:String(a.target)}); continue; }
      if (!fill && (old || S._ldel?.includes(a.id) || S.log.some(l=>l.kind===a.kind && Math.abs(l.start-a.start)<120000))) { done.push(a.id); continue; }
      const run=a.kind==='run', hour=new Date(a.start).getHours(), km=Math.round(a.dist/10)/100;
      const name=old?.name||(run?'Course à pied ':'Sortie vélo ')+(hour<12?'le matin':hour<18?"l'après-midi":'en soirée');
      const rates=a.beats.map(b=>b[1]).filter(h=>h>0);
      const entry=old||{id:a.id,start:a.start,end:a.end,kind:a.kind,km,sec:Math.round(a.sec),name,vol:0,ex:[],
        src:'health',health:true,elev:Math.round(a.elev),activeKcal:Math.round(a.cal)};
      if (!old && !share) entry.hide=true; // masquée aux amis, jamais à soi-même
      if (rates.length) {
        entry.hr=Math.round(rates.reduce((x,y)=>x+y,0)/rates.length);
        entry.hrMax=Math.round(Math.max(...rates));
        const sk=Math.max(1,Math.ceil(a.beats.length/900));
        entry.pulse=a.beats.filter((_,i)=>i%sk===0).map(([t,h])=>[t,Math.round(h),0]);
      }
      const detail=healthDetail(a,name);
      if (detail) {
        Object.assign(detail,{id:a.id,name,moving:entry.sec,hrAvg:entry.hr,hrMax:entry.hrMax});
        const ok=await c.media.tx(st=>st.add({ex:'act:'+a.id,blob:new Blob([JSON.stringify(detail)],{type:'application/json'}),type:'application/json',t:Date.now()}));
        if(ok) entry.src='file'; else failed++;
        if(!entry.km) entry.km=Math.round(detail.dist/10)/100;
        if(!entry.elev) entry.elev=detail.elev;
      }
      if(entry.km && a.sec) {
        if(run) entry.pace=Math.round(a.sec/entry.km);
        else entry.kmh=Math.round(entry.km*36000/a.sec)/10;
      }
      if(!old) S.log.push(entry); added++;
      // sans tracé et toute récente : la montre peut encore l'envoyer, on repassera
      if(detail || Date.now()-a.end>864e5) done.push(a.id);
    }
    const ws=S.body.weights ||= [];
    for (const w of weights) if(w.kg>0 && !ws.some(x=>Math.abs(x.t-w.t)<1000)) {
      ws.push({t:w.t,kg:Math.round(w.kg*100)/100,health:true}); measured++;
    }
    const cs=S.body.comp ||= []; let comped=0;
    for (const r of comp) if(r.fat>0 && !cs.some(x=>Math.abs(x.t-r.t)<1000)) { cs.push({t:r.t,fat:+r.fat,lean:+r.lean||0,bmi:+r.bmi||0,kg:+r.kg||0}); comped++; }
    if(comped) cs.sort((a,b)=>a.t-b.t);
    if(measured && ws.some(w=>w.health)) {
      for(let i=ws.length-1;i>=0;i--) if(ws[i].initial) ws.splice(i,1);
    }
    if(found && !S.draft) c.render();
    if(added||measured||comped) {
      ws.sort((a,b)=>a.t-b.t); S.log.sort((a,b)=>a.start-b.start);
      if(!c.save()) throw Error('Espace de stockage insuffisant');
      if(!S.draft) c.render();
    }
    post('importResult',{owner,done,message:failed?'Certains tracés n’ont pas pu être enregistrés.':''});
  } catch(e) { post('importResult',{message:'Import interrompu. '+e.message}); }
}

/* meilleure série de la dernière fois, rappelée sur la montre ; gardée en mémoire tant que le journal ne change pas */
let lastMemo = { k: null, m: new Map() };
function lastBest(id) {
  const c = C(), L = c.S().log, k = L.length + '|' + (L.at(-1)?.id || '');
  if (lastMemo.k !== k) lastMemo = { k, m: new Map() };
  if (!lastMemo.m.has(id)) {
    const b = (c.lastSets?.(id) || []).filter(x => x.t !== 'e' && x.ok !== false && parseInt(x.r) > 0).sort((a, b) => (+b.kg || 0) - (+a.kg || 0) || (+b.r || 0) - (+a.r || 0))[0];
    lastMemo.m.set(id, b ? (+b.kg ? String(+b.kg).replace('.', ',') + ' × ' + parseInt(b.r) : parseInt(b.r) + ' rép.') : '');
  }
  return lastMemo.m.get(id);
}
function compact(p, live) {
  return {
    sid: String(live ? p.sid || '' : p.id), name: p.name || 'Séance',
    exRest: Number(C().S().set.exRest) || 90,
    ex: p.ex.map(e => ({
      id: String(e.id), n: e.n, reps: String(e.reps || ''), rest: +e.rest || 90,
      skipped: e.state === 'skip',
      sets: e.sets.map(s => ({
        kg: String(s.kg ?? ''), r: String(parseInt(s.r || s.hint || e.reps) || 10),
        t: s.t || '', ok: !!s.ok, ...(s.ok && s.at ? { at: s.at } : {})
      })),
      last: lastBest(e.id)
    }))
  };
}
let signature, plans, sequence = 0;
function wristState() {
  if (window.AUTH?.gate()) return {active:false,plans:[]};
  const S = C().S(), d = S.draft;
  const sig = JSON.stringify([S._owner, S.program, S.log.at(-1)?.id, S.set.exRest, S.log.length,S.log.at(-1)?.vol,S.log.at(-1)?.feel,window.DELOAD?.active()]);
  if (sig !== signature) {
    plans = S.program.filter(p => p.ex?.length).map(p => compact({...p, ex:p.ex.map(C().prepareExercise(p))}, false));
    signature = sig;
  }
  const state = snapshot();
  if (state.active && d.ex[d.cur]) {
    const e=d.ex[d.cur], row=e.sets.find(x=>!x.ok);
    if(row) state.reps=String(parseInt(row.r || row.hint || e.reps) || 10);
  }
  state.discarded=S.discarded?.at(-1);
  state.owner = String(S._owner || '');
  state.plans = plans;
  state.brief=brief;
  try { state.fuel = window.NUTRI?.wrist?.() || undefined; } catch (_) { }
  if (state.active) {
    state.workoutID = d.id;
    state.current = compact(d, true);
    const el = document.getElementById('watchPulse'), last = d.pulse?.at(-1);
    if (el) el.textContent = [last && Date.now()-last[0]<30000 ? '♥ '+last[1]+' bpm' : '', d.activeKcal ? d.activeKcal+' kcal' : ''].filter(Boolean).join(' · ');
  }
  return state;
}
function transmit(state, confirmed = []) {
  sequence = Math.max(Date.now(), sequence + 1);
  post('state', {state: {...state, confirmed, sentAt: sequence}});
}

// Les messages peuvent arriver plusieurs fois, y compris après la fin de la séance.
function receive(events) {
  if (window.AUTH?.gate()) return;
  const c = C(), S = c.S(), ack = [];
  let redraw = false, started = false;
  for (const m of events) {
    if (m.owner !== String(S._owner || '')) break;
    // Eau et collations : sans rapport avec une séance, et valables même si la montre les envoie plus tard.
    if (m.action === 'fuel') {
      const done = (S.wristFuel ||= []);
      if (!done.includes(m.key) && Date.now() - m.at < 2 * 864e5) {
        try { window.NUTRI.call('fuelact', {a:m.what, k:m.k, n:m.n, day:m.day, at:m.at}); redraw = true; } catch (_) { }
        done.push(m.key); done.splice(0, Math.max(0, done.length - 80));
      }
      ack.push(m.key);
      continue;
    }
    let d = S.draft;
    const logged = S.log.find(l => l.id === m.id);
    if (logged) {
      // Un lot en retard peut contenir des séries déjà faites avant la fin sur iPhone.
      if(m.action==='validate' && logged.watchLayout && m.at<=logged.end) {
        const layout=logged.watchLayout[m.index];
        if(layout && layout.n===m.exercise && Number.isInteger(m.row) && m.row>=0 && m.row<layout.types.length) {
          let e=logged.ex.find(x=>x.watchIndex===m.index);
          if(!e) {
            e={id:layout.id,n:layout.n,watchIndex:m.index,sets:[]};
            logged.ex.push(e); logged.ex.sort((x,y)=>x.watchIndex-y.watchIndex);
          }
          if(!e.sets.some(s=>s.watchRow===m.row)) {
            const row={watchRow:m.row,kg:Number(m.kg)||0,r:parseInt(m.reps)||0,t:layout.types[m.row]};
            e.sets.push(row); e.sets.sort((x,y)=>x.watchRow-y.watchRow);
            if(row.t!=='e') logged.vol+=row.kg*row.r;
            c.refreshRec(); redraw=true;
          }
        }
      }
      if (m.action === 'pulse' && m.at <= logged.end) {
        addPulse(logged,m);
        if(m.kcal) logged.activeKcal=Math.max(m.kcal,logged.activeKcal||0);
      }
      ack.push(m.key);
      continue;
    }
    if(S._ldel?.includes(m.id) || S.discarded?.includes(m.id)) { ack.push(m.key); continue; }
    if (m.action === 'start' && !d && m.plan?.ex.length) {
      const p = m.plan;
      d = S.draft = {id:m.id, name:p.name, sid:p.sid, start:m.at, cur:0, rest:null, note:'', back:false,
        ex:p.ex.map(e => ({...e, state:'todo', q:e.n + ' technique'}))};
      started = true;
    }
    if (!d || d.id !== m.id) {
      if (m.action === 'start') { c.toast('Termine la séance iPhone pour importer celle de la montre'); break; }
      // Une séance abandonnée sur le téléphone ne doit pas être recréée.
      ack.push(m.key);
      continue;
    }
    if (m.action === 'pulse') {
      if (m.kcal) d.activeKcal=Math.max(m.kcal,d.activeKcal||0);
      addPulse(d,m);
      ack.push(m.key);
      continue;
    }
    d.wristKeys ||= [];
    if (d.wristKeys.includes(m.key)) { ack.push(m.key); continue; }
    const e = d.ex[m.index], set = e?.sets[m.row];
    if (m.action === 'validate' && set && e.n === m.exercise && !set.ok) {
      d.cur = m.index;
      set.kg = m.kg;
      set.r = m.reps;
      e.state = 'todo';
      press({act:'ck', j:String(m.row)});
      if (set.ok) set.at = m.at;
      if (d.rest) d.rest.since = m.at;
    } else if (m.action === 'move' && e) {
      d.cur = m.index;
    } else if (d.rest && d.rest.since === m.since) {
      if (m.action === 'skipRest') d.rest = null;
      if (m.action === 'plus15') { d.rest.target += 15; d.rest.dinged = false; }
    }
    d.wristKeys.push(m.key);
    ack.push(m.key);
    redraw = true;
    if(m.action==='discard') { c.discardDraft(); started=redraw=false; continue; }
    if (m.action === 'finish') {
      if(['indoor-run','indoor-bike'].includes(d.sid)) indoorFinish(d,m.at,m.kg);
      else { d.watchEnd = m.at; c.finish(); endNative(); }
      started = redraw = false;
    }
  }
  if (!ack.length) return;
  if (!c.save()) return;
  if (started) c.go('workout');
  else if (redraw) c.render();
  const state = wristState();
  lastState = JSON.stringify(state);
  transmit(state, ack);
}
function addPulse(d,m) {
  if (!(m.bpm > 0 && m.bpm < 300)) return;
  d.pulse ||= [];
  if (!d.pulse.some(x => x[0] === m.at)) {
    const late=d.pulse.at(-1)?.[0]>m.at;
    d.pulse.push([m.at,m.bpm,m.index]);
    if(late) d.pulse.sort((a,b)=>a[0]-b[0]);
  }
}
function cardio(l) {
  if (!l.pulse?.length) return '';
  const points = l.pulse, rates = points.map(x => x[1]);
  const avg = a => Math.round(a.reduce((s,n) => s+n,0)/a.length);
  const low = Math.min(...rates), high = Math.max(...rates);
  const zones = window.PROFILE.zones().hr, secs = [0,0,0,0,0];
  const path = points.map(([t,h],i) => {
    const dt = ((points[i+1]?.[0] ?? l.end)-t)/1000;
    if (dt > 0 && dt <= 20) secs[zones.filter(z => h >= z).length] += dt;
    return (i && t-points[i-1][0] <= 20000 ? 'L' : 'M') +
      Math.round(300*(t-l.start)/Math.max(1,l.end-l.start)) + ' ' + (66-Math.round(60*(h-low)/Math.max(1,high-low)));
  }).join(' ');
  return `<section class="tcard"><b>♥ Cardio · Apple Watch</b>
    <p>Moyenne ${avg(rates)} bpm · Pic ${high} bpm${l.activeKcal?' · '+Number(l.activeKcal)+' kcal actives':''}</p>
    <svg viewBox="0 0 300 72" width="100%" aria-label="Fréquence cardiaque pendant la séance"><path d="${path}" fill="none" stroke="#ff5747" stroke-width="2"/></svg>
    <p class="tiny">Temps estimé par zone · ${secs.map((n,i)=>'Z'+(i+1)+' '+Math.floor(n/60)+'m '+Math.floor(n%60)+'s').join(' · ')}</p>
    ${(l.ex||[]).map(e => {
      const a = points.filter(x=>x[2]===e.watchIndex).map(x=>x[1]);
      return a.length ? '<p class="small">'+String(e.n).replaceAll('&','&amp;').replaceAll('<','&lt;')+' · '+avg(a)+' bpm en moyenne · pic '+Math.max(...a)+'</p>' : '';
    }).join('')}</section>`;
}

let lastState = '', lastRem = '', remAt = 0;
function sync() {
  if (!on || !C()) return;
  refreshScreen();
  const s = JSON.stringify(wristState());
  if (s !== lastState) { lastState = s; transmit(JSON.parse(s)); }
  const S = C().S(), sig = JSON.stringify([S.plans, S.program.map(p => p.id + p.name), S.log.length, !!S.draft, S.set.goal, S.set.rem?.app, new Date().toDateString(), window.NUTRI?.fuelSig?.() || '']);
  if (sig !== lastRem || Date.now() - remAt > 6 * 36e5) { lastRem = sig; remAt = Date.now(); post('reminders', { items: reminders() }); }
}

/* ---------- actions venues de la montre ou de l'écran verrouillé ---------- */
const SEEN = 'carnet-native-seen';
const seen = (() => { try { return JSON.parse(localStorage.getItem(SEEN)) || []; } catch (_) { return []; } })();
function press(ds) { const b = document.createElement('button'); b.hidden = true; Object.assign(b.dataset, ds); document.body.appendChild(b); b.click(); b.remove(); }
function action(id, a) {
  if (id && seen.includes(id)) { post('ack', { id }); return; }
  if (id) { seen.push(id); seen.splice(0, Math.max(0, seen.length - 60)); try { localStorage.setItem(SEEN, JSON.stringify(seen)); } catch (_) { } }
  const D = C() && C().S().draft;
  if (D) {
    const cur = D.ex[D.cur];
    if (a === 'validate' && !['indoor-run','indoor-bike'].includes(D.sid)) { const j = cur ? cur.sets.findIndex(s => !s.ok) : -1; if (j >= 0) press({ act: 'ck', j: String(j) }); }
    else if (a === 'plus15') press({ act: 'plus15' });
    else if (a === 'skipRest') press({ act: 'stoprest' });
  }
  post('ack', { id });
  sync();
}

/* Bouton d'une notification (collation, eau) : l'iPhone garde l'action jusqu'à cet accusé de réception. */
function fuel(m) {
  const id = String(m?.id || ''); if (!id) return;
  if (seen.includes(id)) { post('ack', { id }); return; }
  if (!C() || document.body?.dataset?.view === 'auth') return;   // pas encore connecté : l'iPhone réessaiera
  try { window.NUTRI.call('fuelact', m); } catch (_) { return; }
  seen.push(id); seen.splice(0, Math.max(0, seen.length - 60)); try { localStorage.setItem(SEEN, JSON.stringify(seen)); } catch (_) { }
  post('ack', { id }); C().render(); sync();
}

function html() {
  return `<div class="sec">Notifications de l'app iPhone</div>
  <p class="tiny">Fin de repos, rappels de séances et flamme en danger arrivent même app fermée et sans réseau. Le chrono s'affiche sur l'écran verrouillé, dans la Dynamic Island et sur ton Apple Watch.</p>
  <div class="row"><button class="grow" data-native="test">🔔 Tester (dans 5 s)</button></div>`;
}
document.addEventListener('click', e => {
  const b = e.target.closest('[data-native]'); if (!b) return;
  if (b.dataset.native === 'test') { post('test', {}); C().toast('Verrouille ton iPhone : la notification arrive dans 5 s'); }
});

window.NATIVE = { on, sync, action, html, cardio };
// Le brouillon SwiftUI ne modifie le programme qu’à la confirmation.
function templateEditor(id,change) {
  const c=C(), S=c.S();
  if(window.AUTH?.gate() || !document.querySelector('.model-stack')) return null;
  const source=S.program.find(p=>String(p.id)===id);
  if(id && !source)return null;
  const revision=JSON.stringify(source||null);
  const library=c.allEx();
  if(!change){
    const row=(e,i)=>({muscle:c.metaOf(e.id)?.m||'',equipment:window.EQUIP?.[c.metaOf(e.id)?.eq]||'Perso',key:String(i),source:i,id:String(e.id),name:e.n,sets:+e.sets||3,reps:String(e.reps||'10'),rest:+e.rest||90});
    return JSON.stringify({revision,name:source?.name||'',sub:source?.sub||'',rows:(source?.ex||[]).map(row),library:[...library.values()].map(e=>row(e,-1))});
  }
  if(change.revision!==revision)return false;
  if(change.action==='delete' && source){
    S.program=S.program.filter(p=>p!==source);S.plans=(S.plans||[]).filter(p=>p.sid!==source.id);
  } else {
    if(!change.name.trim()||!Array.isArray(change.rows))return false;
    const ex=[];
    for(const row of change.rows){
      const orig=row.source>=0 ? source?.ex[row.source] : library.get(row.id);
      if(!orig || String(orig.id)!==row.id || !row.reps.trim() || !(row.sets>0 && row.rest>=0))return false;
      ex.push({...orig,sets:row.sets,reps:row.reps.trim(),rest:row.rest});
    }
    const fields={name:change.name.trim(),sub:change.sub,ex};
    if(!source || change.action==='copy')S.program.push({...source,...fields,id:'s_'+window.SYNC.uid(),kind:''});
    else Object.assign(source,fields);
  }
  c.save();c.render();sync();return true;
}
// Miniatures locales pour les cartes SwiftUI. Les médias originaux restent dans IndexedDB.
async function thumbnail(id,groups,color) {
  function raster(url,anatomy) {
    return new Promise(resolve=>{
      const img=new Image();
      img.onerror=()=>resolve(null);
      img.onload=()=>{
        try {
          const canvas=document.createElement('canvas');
          canvas.width=240;canvas.height=250;
          const ctx=canvas.getContext('2d');
          const scale=(anatomy?Math.min:Math.max)(240/img.naturalWidth,250/img.naturalHeight);
          const w=img.naturalWidth*scale,h=img.naturalHeight*scale;
          ctx.drawImage(img,(240-w)/2,(250-h)/2,w,h);
          resolve(canvas.toDataURL('image/png').split(',')[1]);
        } catch {resolve(null)}
      };
      img.src=url;
    });
  }
  if(id && C().allEx().has(id)){
    await C().media.ready();
    const item=(await C().media.list(id)).find(m=>m.blob?.type.startsWith('image/'));
    if(item){
      const url=URL.createObjectURL(item.blob);
      try {const png=await raster(url,false);if(png)return png} finally {URL.revokeObjectURL(url)}
    }
  }
  const accent=/^#[0-9a-f]{6}$/i.test(color)?color:'#ff7137';
  const svg=window.bodySvg(groups.filter(x=>window.BODY_MUSCLES.includes(x)))
    .replace('<svg ', '<svg xmlns="http://www.w3.org/2000/svg" width="240" height="250" ')
    .replace('</svg>',`<style>.mbody{fill:#62646a}.mbody line{stroke:#62646a;stroke-linecap:round}.mz{fill:#bcbec4;stroke:#252324;stroke-width:1}.hot{fill:${accent}}</style></svg>`);
  return raster('data:image/svg+xml;charset=utf-8,'+encodeURIComponent(svg),true);
}
// Image d'un exercice pour la montre : photo ou GIF (première image), sinon le mannequin cadré sur le muscle travaillé.
const BUST = { Pecs: '14 2 72 112', 'Épaules': '14 2 72 112', Biceps: '14 2 72 112', Abdos: '14 2 72 112', 'Avant-bras': '14 2 72 112', Dos: '122 2 72 112', Triceps: '122 2 72 112', Quadriceps: '14 98 72 112', Ischios: '122 98 72 112', Fessiers: '122 98 72 112', Mollets: '122 98 72 112' };
async function watchImage(id, color) {
  const c = C(), draw = (url, w, h, cover) => new Promise(ok => { const img = new Image(); img.onerror = () => ok(null); img.onload = () => { try { const cv = document.createElement('canvas'); cv.width = w; cv.height = h; const k = (cover ? Math.max : Math.min)(w / img.naturalWidth, h / img.naturalHeight), a = img.naturalWidth * k, b = img.naturalHeight * k, x = cv.getContext('2d'); if (cover) { x.fillStyle = '#fff'; x.fillRect(0, 0, w, h); } x.drawImage(img, (w - a) / 2, (h - b) / 2, a, b); ok(cv.toDataURL('image/png').split(',')[1]); } catch (_) { ok(null); } }; img.src = url; });
  if (!c.allEx().has(id)) return null;
  await c.media.ready();
  const it = (await c.media.list(id)).find(m => m.blob?.type.startsWith('image/'));
  if (it) { const u = URL.createObjectURL(it.blob); try { const d = await draw(u, 184, 200, true); if (d) return { d, photo: true }; } finally { URL.revokeObjectURL(u); } }
  const m = c.metaOf(id)?.m || '', hot = /^#[0-9a-f]{6}$/i.test(color) ? color : '#ff5a1f';
  const svg = window.bodySvg([m].filter(x => window.BODY_MUSCLES.includes(x))).replace(/viewBox="[^"]*"/, BUST[m] ? `viewBox="${BUST[m]}" width="129" height="200"` : 'viewBox="0 0 208 216" width="192" height="200"').replace('<svg ', '<svg xmlns="http://www.w3.org/2000/svg" ')
    .replace('</svg>', `<style>.mbody{fill:#5d6066}.mbody line{stroke:#5d6066;stroke-linecap:round}.mz{fill:#aeb1b8;stroke:#1b1a1c;stroke-width:1}.hot{fill:${hot}}</style></svg>`);
  const d = await draw('data:image/svg+xml;charset=utf-8,' + encodeURIComponent(svg), BUST[m] ? 129 : 192, 200, false);
  return d ? { d, photo: false } : null;
}
window.CARNET_NATIVE = { thumbnail, watchImage, templateEditor, action, fuel, receive, command, health };
if (on) {
  document.documentElement.classList.add('native');
  const sheet = document.getElementById('sheet');
  if (sheet) new MutationObserver(refreshScreen).observe(sheet,{attributes:true,attributeFilter:['hidden']});
  new MutationObserver(()=>{if(document.body.dataset.view==='auth' || document.querySelector('.endscreen') || document.body.dataset.view==='home')refreshScreen()}).observe(document.body,{childList:true});
  new MutationObserver(()=>{if(document.body.dataset.view==='auth')refreshScreen()}).observe(document.getElementById('app'),{childList:true});
  const ready = () => { if (!window.CARNET) return setTimeout(ready, 200); post('ready', {}); sync(); };
  ready();
}
}
