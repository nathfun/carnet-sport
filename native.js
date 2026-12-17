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
function reminders() {
  const S = C().S(), V = window.VIEWS, out = [];
  if (!V || !V.plansAll) return out;
  const now = new Date(), y = now.getFullYear(), m = now.getMonth(), d = now.getDate();
  for (let k = 0; k < 14; k++) {
    const day = new Date(y, m, d + k), ps = k === 0 ? (V.plannedToday ? V.plannedToday() : []) : V.plansAll(day.getTime());
    if (k === 0 && S.draft) continue;
    ps.forEach((p, i) => {
      const [hh, mm] = HOURS[p.moment] || [17, 0], at = new Date(y, m, d + k, (p.hour ?? hh) - 1, p.hour==null ? mm : 0).getTime();
      if (at < Date.now() + 60e3) return;
      const name = p.kind === 'muscu' ? ((S.program.find(x => x.id === p.sid) || {}).name || 'Séance') : (p.name || (p.kind === 'run' ? 'Course à pied' : 'Vélo'));
      const ic = p.kind === 'muscu' ? '💪' : p.kind === 'run' ? '🏃' : '🚴';
      out.push({ id: `plan-${day.toISOString().slice(0, 10)}-${i}`, at, title: `${ic} C'est jour de ${name}`, body: `Ta séance est prévue ${WHEN[p.moment] || "aujourd'hui"}. Allez, on y va !` });
    });
  }
  // flamme en danger : samedi 10 h si l'objectif de la semaine n'est pas atteint
  const goal = S.set.goal || 1, wk = window.weekCountNow ? window.weekCountNow() : goal, sat = new Date(y, m, d + ((6 - now.getDay() + 7) % 7), 10, 0);
  if (wk < goal && now.getDay() !== 0 && sat.getTime() > Date.now()) out.push({ id: 'flame', at: sat.getTime(), title: '🔥 Ta flamme est en danger', body: `Encore ${goal - wk} séance${goal - wk > 1 ? 's' : ''} avant dimanche pour la garder.` });
  return out;
}

let screenKey = '', classic = false, brief;
// Présentations iPhone. Les calculs et les mutations restent partagés avec le site.
let pageActions=new Map();
const cleanText=el=>(el?.textContent||'').trim().replace(/\s+/g,' ');
function phoneForm(){
  const root=document.getElementById('sheetBody');
  if(!root || !root.querySelector('#npfrom,#historyForm,#deleteHistory,#md,[data-jr="badge"]'))return;
  const actions=new Map(),blocks=[];
  let group;
  const start=name=>{group={name,rows:[]};blocks.push(group)};
  start('');
  for(const el of root.querySelectorAll('h3,.tiny,p,.edit-row>b,button,input,textarea,select')){
    if(el.closest('[hidden]')||el.type==='hidden')continue;
    if(el.matches('h3,.tiny,.edit-row>b')){start(el.matches('.edit-row>b')?'Série '+cleanText(el):cleanText(el));continue}
    if(el.matches('p')){group.rows.push({name:cleanText(el)});continue}
    const token='sheet:'+actions.size+':'+(el.id||el.dataset.key||el.dataset.rowOp||el.tagName);
    actions.set(token,el);
    const isButton=el.tagName==='BUTTON';
    const name=isButton?(el.getAttribute('aria-label')||[...el.children].map(cleanText).join(' · ')||cleanText(el)):
      cleanText(el.closest('label')?.firstChild)||el.placeholder||el.id;
    const style=isButton?(el.matches('.danger,[data-row-op=remove],[data-row-op=del]')?'danger':'button'):
      el.tagName==='SELECT'?'picker':el.type==='date'||el.type==='datetime-local'?el.type:'input';
    const item={token,name,style,disabled:!!el.disabled,selected:el.classList.contains('sel')};
    if(!isButton)item.value=el.value;
    if(style==='picker')item.choices=[...el.options].map(opt=>({name:opt.text,value:opt.value}));
    group.rows.push(item);
  }
  pageActions=actions;
  const message=document.querySelector('#toast.show');
  return {key:'form'+cleanText(root.querySelector('h2')),title:cleanText(root.querySelector('h2'))||'Modifier',search:false,back:'close',blocks:blocks.filter(b=>b.rows.length),message:cleanText(message)};
}

function phonePage(view,S){
  const root=document.querySelector('.endscreen')||document.getElementById('app');
  const one=q=>root.querySelector(q), all=q=>[...root.querySelectorAll(q)];
  const label=q=>cleanText(one(q));
  const actions=new Map(), blocks=[];
  let title='',back='',key=view,search=false;
  const block=(name='',rows=[])=>{const b={name,rows:rows.filter(Boolean)};blocks.push(b);return b.rows};
  const text=(name,detail='',icon='')=>({name,detail,icon});
  function button(el,name,detail='',icon='',style=''){
    if(!el)return null;
    const token=[view,el.id,...Object.entries(el.dataset).filter(([k])=>k!=='pending').flat(),cleanText(el).slice(0,40)].join('|')+'#'+actions.size;
    actions.set(token,el);
    return {...text(name||cleanText(el)||el.getAttribute('aria-label')||'Ouvrir',detail,icon),token,
      selected:el.classList.contains('sel'),disabled:el.disabled,style:style||(el.classList.contains('danger')?'danger':'')};
  }
  const controls=(q)=>all(q).map(e=>button(e));
  const field=(el,name)=>({...button(el,name||cleanText(el.closest('label')?.firstChild)||'Valeur'),style:el.options?'picker':'input',value:el.value,
    choices:el.options?[...el.options].map(opt=>({name:opt.text,value:opt.value})):undefined});
  const info=(el)=>text(cleanText(el.querySelector('b')),cleanText(el.querySelector('small')));
  const tabs=()=>controls('.main-switch button');
  const simple=(name,detail,icon,route)=>({...text(name,detail,icon),route});
  if(root.classList.contains('endscreen')){
    title='Séance terminée';key='finished';
    block(label('.es-in>p'),all('.es-stats>div').map(e=>text(e.querySelector('[data-to]').dataset.to,cleanText(e.querySelector('small')))));
    for(const card of all('.es-coach,.es-rec,.es-flame,.es-meal,.es-badges')){
      block(cleanText(card.querySelector('b')),[...card.querySelectorAll('p,small,em,.es-badge')].map(e=>text(cleanText(e))));
    }
    block('Ressenti',controls('[data-feel]'));
    block('',controls('[data-es-meal],[data-jr=storyof],[data-es]'));
  }else if(view==='tools'){
    title=label('h1');
    const tool=one('.tool');
    if(!tool){
      const icons={cm:'dumbbell.fill',chrono:'stopwatch',al:'figure.run',nutri:'fork.knife',cal:'flame.fill',coach:'bubble.left.and.bubble.right.fill'};
      for(const group of all('.tool-directory section'))block(cleanText(group.querySelector('h2')),[...group.querySelectorAll('button')].map(e=>button(e,cleanText(e.querySelector('b')),cleanText(e.querySelector('small')),icons[e.dataset.v])));
    }else{
      key=tool.className;back='tools';
      if(one('.t-chrono')){
        block('Minuteur',[{name:label('#cTime'),detail:[label('#cLbl'),label('#cSub')].join(' · '),style:'timer'},...controls('.cbtns button,.cround')]);
        block('Mode',controls('[data-ch=mode]'));
        if(one('[data-ch=preset]'))block('Intervalles',controls('[data-ch=preset]'));
      }else if(one('.t-nutri')){
        block('',controls('.seg button'));
        if(one('.daycard')){
          block(label('.wnav b'),[...controls('.wnav button'),text(label('.dring'),all('.dgs .dg').map(cleanText).join(' · '),'flame.fill')]);
          block('Mes portions',controls('[data-nu=portion],[data-nu=choosefav]'));
          block(label('[data-nu=sip]') && cleanText(one('[data-nu=sip]').parentElement.parentElement.querySelector('b')) || 'Eau',controls('[data-nu=sip]'));
          block('Repas',[...controls('[data-nu=addeat]'),...all('.frow').map(e=>text(cleanText(e.querySelector('b')),cleanText(e.querySelector('small'))))]);
        } else if(one('[data-nu=ate]')) {
          for(const e of all('[data-nu=ate]'))block('',[text(cleanText(e.parentElement)),button(e)]);
        } else return null;
      }else if(one('.t-coach')){
        block('Suggestions',controls('[data-act=quick]'));
        block('Ta question',[{...button(one('#cq'),'Question'),style:'input',value:one('#cq').value},...controls('.t-coach [data-act]:not([data-act=quick])')]);
      }else if(one('.t-cm')){
        block('Exercice',[field(one('[data-t=cmex]'),'Exercice')]);block('Répétitions',controls('[data-t=cmr]'));
        block('Objectifs',all('.goal3 .gcard').map(e=>text(cleanText(e.querySelector('b')),cleanText(e.querySelector('.gnum')))));
        const cm=S.tools.cm;
        block('Maximum estimé',[text((Math.round((cm.r===1?cm.w:cm.w*(1+cm.r/30))*2)/2).toLocaleString('fr-FR')+' kg',cm.w+' kg × '+cm.r+' · Epley','dumbbell.fill')]);
        block('Charges de travail',all('.lrow').map(e=>text(cleanText(e.querySelector('b')),cleanText(e.querySelector('.kg'))+' · '+cleanText(e.lastElementChild))));
      }else if(one('.t-cal')){
        const result=window.calSummary();
        if(result)block('Objectif quotidien',[text(result.kcal+' kcal',result.p+' g de protéines','flame.fill')]);
        for(const [k,n] of [['cgoal','Objectif'],['csex','Profil'],['cneat','Activité quotidienne'],['cint','Intensité']])block(n,controls('[data-t='+k+']'));
      }else if(one('.t-al')){
        block('Unité',controls('[data-t=aunit]'));block('Repères',controls('[data-t=apreset]'));
        block('Temps de course',all('.ptable tbody tr').map(e=>text([...e.cells].map(cleanText).join(' · '))));
      }else return null;
      const steps=all('.stepper').map(e=>{
        const buttons=e.querySelectorAll('button');
        const a=button(buttons[0]),b=button(buttons[1]);if(!a||!b)return null;
        return {name:cleanText(e.previousElementSibling)||buttons[0].dataset.k||'Valeur',detail:cleanText(e.querySelector('.sval')),style:'step',minus:a.token,plus:b.token};
      }).filter(Boolean);
      if(steps.length)blocks.splice(one('.t-chrono')?1:0,0,{name:'Réglages',rows:steps});
    }
  }else if(view==='me'){
    title='Moi';
    if(one('.mepro')){
      block('Activité',all('.mp-stats>*').map(info));
      block('',[text(label('.mp-top h1')||'Mon profil',label('.mp-top small'),'person.crop.circle.fill'),label('.mp-bio')&&text(label('.mp-bio'))]);
      block('Profil',controls('.mepro button'));
      block('Mes données',[...controls('.profile-switch button:not(.sel)'),simple('Réglages iPhone et Apple Watch','','gearshape','preferences')]);
    }else if(one('.preferences')){
      title='Réglages';back='me';key='settings';
      block('',[simple('iPhone et Apple Watch','Santé, calendrier, musique et rappels','applewatch','preferences'),...controls('[data-sync=login]').slice(0,1)]);
      block('Mon profil sportif',[...controls('[data-act=sport]'),...all('[data-prof],#spurl,#goal,#exrest').map(e=>field(e)),button(one('[data-act=saveset]'),'Enregistrer','','checkmark.circle.fill')]);
      block('Entraînement',[text(S.set.goal+' séances par semaine','Repos entre exercices · '+S.set.exRest+' s','calendar'),...controls('[data-ex=deloadevery]')]);
      block('Compte et données',[simple('Compte et synchronisation','','person.circle','account'),simple('Sauvegarde et import','','externaldrive','backup'),...controls('[data-act=goto][data-v=guide]')]);
    }else if(one('.profile-switch .sel[data-v=apparence]')){
      title='Apparence';back='me';key='appearance';
      block('Ambiance',[simple('Couleurs de Carnet','','paintpalette','preferences')]);
      block('Thèmes',controls('#app button[data-m]:not([data-m=sub])'));
    }else if(!one('.corps-grid'))return null;
  }else if(view==='program' && one('.sdetail')){
    title=label('.sdetail h2');back='program';key='slot'+title;
    const slide=one('.sdetail [data-slide]');
    if(slide)block('',[{name:'Lancer la séance',route:'start:'+slide.dataset.slide,icon:'play.fill'}]);
    block(label('.sdetail .tiny'),[text(label('.sdetail .chipsrow')||label('.sdetail p')), ...all('.excard').map(info)]);
    block('Organisation',controls('.sdetail button'));
  }else if(view==='program' && (one('.week')||one('.mgrid')) && !one('#sdet > *')){
    title='Calendrier';back='program';key='week';
    block(label('.wnav b'),controls('.wnav button'));block('',controls('.mini2 button'));
    if(one('.mgrid')){
      key='planningMonth';
      block('Semaine du lundi au dimanche',all('.mday').map(e=>({...button(e,cleanText(e.firstChild)),style:'day',icon:e.matches('.plan,.done')?'circle.fill':''})));
    }
    for(const day of all('.dayrow')){
      const rows=[...day.querySelectorAll('.ditem')].map(e=>button(e,cleanText(e.querySelector('b')),cleanText(e.querySelector('small')),e.classList.contains('done')?'checkmark.circle.fill':'calendar'));
      block(cleanText(day.querySelector('.dlabel small'))+' '+cleanText(day.querySelector('.dlabel b')),[...rows,button(day.querySelector('.addday'),rows.length?'Ajouter':'Repos · Planifier','','plus.circle')]);
    }
  }else if(view==='exo' && one('.exo-head')){
    title=label('.eh-t h1');back='program';
    const id=one('.eh-t [data-lib=add]')?.dataset.id;
    if(!id)return null;
    key='exercise'+id;
    const meta=C().metaOf(id);
    block('',[{name:label('.eh-t .kicker'),detail:label('.eh-t .lead'),exercise:id,muscle:meta.m||''},text(all('.eh-t .chipsrow>*').map(cleanText).join(' · ')),button(one('.eh-t [data-lib=add]'),'Ajouter à ma séance','','plus.circle.fill')]);
    block('Mon guide',all('[data-gx]').map(e=>({...button(e,cleanText(e.parentElement.firstChild)),style:'input',value:e.value})));
    block('Muscles travaillés',[text(label('.exmus b'),label('.exmus p'))]);
    block('Mes chiffres',all('.kpis>div').map(info));
    block('Variantes',all('#s-variantes .xc-t').map(e=>button(e,cleanText(e.querySelector('b')),cleanText(e.querySelector('small')),'arrow.triangle.2.circlepath')));
  }else if(view==='ana' && one('.history-tools')){
    const id=one('[data-history=edit]')?.dataset.id,l=S.log.find(x=>String(x.id)===id);
    if(!l)return null;
    key='activity'+id;title=l.name;back='progress';
    block(new Date(l.start).toLocaleDateString('fr-FR',{dateStyle:'long'}),[text(l.km?l.km+' km':Math.round(l.vol||0)+' kg',Math.round((l.sec||((l.end-l.start)/1000)||0)/60)+' min','clock'),l.note&&text(l.note)]);
    const pulses=(l.pulse||[]).map(x=>+x[1]).filter(x=>x>0);
    if(pulses.length)block('Fréquence cardiaque',[{name:Math.round(pulses.reduce((a,b)=>a+b)/pulses.length)+' bpm',detail:'Moyenne · '+Math.round(l.activeKcal||0)+' kcal actives',points:pulses}]);
    for(const ex of l.ex||[])block(ex.n,ex.sets.map((set,i)=>text('Série '+(i+1)+(set.t?' · '+set.t.toUpperCase():''),[set,...(set.d||[])].map(x=>x.kg+' kg × '+x.r).join(' → '))));
    block('Séance',controls('.history-tools button,.lhero [data-act=start],.lhero [data-so]'));
  }else if(view==='progress'){
    back='progress';title=label('h1');
    if(one('#historyQuery')){
      key='history';search=true;
      for(const item of all('.history-item')){
        const line=item.querySelector('.arow');
        block('',[button(line,cleanText(line.querySelector('.a-t b')),cleanText(line.querySelector('.a-t small')),'calendar'),...[...item.querySelectorAll('[data-history]')].map(e=>button(e))]);
        blocks.at(-1).keywords=item.dataset.search;
      }
    }else if(one('.calg')){
      key='monthly';block(label('.wnav b'),controls('.wnav button'));
      block('Semaine du lundi au dimanche',all('.cday').map(e=>({...button(e,cleanText(e.querySelector('b'))),style:'day',icon:e.classList.contains('has')?'circle.fill':''})));
      block(label('.tcard .eyebrow'),[...controls('.tcard .arow'),...all('.tcard p').map(p=>text(cleanText(p)))]);
      block('Total du mois',all('.mtiles>*').map(e=>text(cleanText(e))));
    }else if(one('.medals')){
      key='badges';
      for(const family of all('.medals'))block(cleanText(family.previousElementSibling),[...family.querySelectorAll('button')].map(e=>{
        const b=window.BADGES2.find(x=>x.id===e.dataset.v);
        return button(e,b?.n,b?.d,S.badges[e.dataset.v]?'medal.fill':'medal');
      }));
    }else if(one('.exrow')){
      key='perExercise';block('Exercices',controls('.exrow'));
    }else if(title==='Bilan du mois'){
      key='report';const now=new Date();
      const logs=S.log.filter(l=>l.start>=+new Date(now.getFullYear(),now.getMonth(),1)&&l.start<=+now&&!['run','bike'].includes(l.kind));
      const points=Array.from({length:5},(_,i)=>logs.filter(l=>Math.floor((new Date(l.start).getDate()-1)/7)===i).reduce((a,l)=>a+(+l.vol||0),0));
      block(label('.eyebrow'),[{name:label('.tcard h2'),detail:label('.tcard p'),points},...all('.tcard p:not(.tiny)').map(e=>text(cleanText(e)))]);
      block('Volume par tranche de 7 jours',points.map((v,i)=>text('Semaine '+(i+1),Math.round(v)+' kg')));
    }else if(one('.sportseg')){
      key='performance';title='Performances';
      block('',controls('.sportseg button'));block('Analyses',controls('.progress-links button'));
      block('Statistiques',all('.kt>div').map(info));
      for(const card of all('.cgrid .tcard')){
        const bars=[...card.querySelectorAll('[data-val]')].map(e=>+e.dataset.val).filter(Number.isFinite);
        if(bars.length)block('',[{name:cleanText(card.querySelector('h2')),points:bars}]);
      }
      block('Records et activités',controls('.arow'));
    }else if(!one('.corps-grid'))return null;
  }else return null;
  if(one('.corps-grid')){
    key='body';title='Corps';back=view==='me'?'me':'progress';
    const weights=(S.body?.weights||[]).slice().sort((a,b)=>a.t-b.t);
    block('Poids',[weights.length&&{name:weights.at(-1).kg+' kg',detail:'Évolution par pesée',points:weights.map(x=>+x.kg)},button(one('[data-m=newmeas]'),'Nouvelle mesure','','plus.circle')]);
    block('Dernières pesées',weights.slice(-10).reverse().map(w=>text(w.kg+' kg',new Date(w.t).toLocaleDateString('fr-FR'))));
  }
  pageActions=actions;
  return {key,title:title||'Carnet',back,search,message:cleanText(document.querySelector('#toast.show')),blocks:blocks.filter(b=>b.rows.length)};
}

function dashboard() {
  const c = C(), S = c.S(), d = S.draft, now = new Date();
  const view = document.body?.dataset?.view || '';
  if (view === 'auth') return {view,login:document.documentElement.classList.contains('swift-tabs') && !classic && document.querySelector('[data-au=login]') ? {error:cleanText(document.querySelector('.au-err')),busy:document.querySelector('[data-au=login]').disabled,local:!!document.querySelector('[data-au=local]')} : undefined, week:0, goal:1, flame:0, volume:0, agenda:[], recent:[], planned:''};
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
  let page;
  if(!classic && document.documentElement.classList.contains('swift-tabs') && !document.getElementById('sheet')?.hidden)page=phoneForm();
  if(!classic && !models && !journal && document.documentElement.classList.contains('swift-tabs') &&
     document.getElementById('sheet')?.hidden && (document.querySelector('.endscreen') ||
     ['me','tools','progress','program','exo','ana'].includes(view))){
    try {page=phonePage(view,S)} catch(e){console.warn('Présentation SwiftUI indisponible',e)}
  }
  return {page,models,journal,training,tab,previous,view:classic || !document.getElementById("sheet")?.hidden || document.querySelector('.endscreen') || d?.back || (view==='workout' && !d?.ex.length) ? 'classic' : view,
    week:window.weekCountNow?.()||0,goal:+S.set.goal||1,flame:c.streak?.().n||0,
    volume:Math.round(S.log.filter(l=>l.start>=+start).reduce((a,l)=>a+(+l.vol||0),0)),
    agenda,recent,planned:agenda.find(x=>x.today)?.sid||'',bpm:d?.pulse?.at(-1)?.[0]>Date.now()-30000?d.pulse.at(-1)[1]:0,
    kcal:d?.activeKcal||0,pr:current?.sets.some(s=>s.pr)||false};
}
function refreshScreen() {
  if (!on || !C() || !window.VIEWS?.plannedToday) return;
  const screen=dashboard(), key=JSON.stringify(screen);
  const slot=screen.agenda[0];
  brief={next:slot?.name||'Mes séances',at:slot?.at,flame:screen.flame,volume:screen.volume};
  if (key!==screenKey) { screenKey=key; post('screen',{screen}); }
}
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
  if (m.op==='start') {
    const p=S.program.find(x=>String(x.id)===m.value);
    if (p && !d) c.start(p.id); else if(d) c.go('workout');
  } else if (m.op==='view') { if(m.value==='me')window.VIEWS.meGoto('profil'); c.openSection(m.value); }
  else if (m.op==='detail') { window.VIEWS.anaOpen(m.value); c.go('ana'); }
  else if (m.op==='nutrition') press({act:'tool',k:'nutri'});
  else if (m.op==='body') { window.VIEWS.meGoto('corps'); c.go('me'); }
  else if (m.op==='appearance') { window.VIEWS.meGoto('apparence'); c.go('me'); }
  else if (m.op==='settings') {
    window.VIEWS.meGoto('reglages'); c.go('me');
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
    else if (m.op==='finish') c.finish();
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

async function health({entries,weights,owner}) {
  const c=C(), S=c.S();
  if (String(S._owner||'')!==owner || window.AUTH?.gate()) return;
  let added=0, measured=0, failed=0;
  try {
    await c.media.ready();
    for (const a of entries) {
      if (c.S()!==S || String(S._owner||'')!==owner) return;
      if (S._ldel?.includes(a.id) || S.log.some(l=>l.id===a.id || (l.kind===a.kind && Math.abs(l.start-a.start)<120000))) continue;
      const run=a.kind==='run', name=run?'Course à pied':'Vélo', km=Math.round(a.dist/10)/100;
      const rates=a.beats.map(b=>b[1]).filter(h=>h>0);
      const entry={id:a.id,start:a.start,end:a.end,kind:a.kind,km,sec:Math.round(a.sec),name,vol:0,ex:[],hide:true,
        src:'health',health:true,elev:Math.round(a.elev),activeKcal:Math.round(a.cal)};
      if (rates.length) {
        entry.hr=Math.round(rates.reduce((x,y)=>x+y,0)/rates.length);
        entry.hrMax=Math.round(Math.max(...rates));
        entry.pulse=a.beats.map(([t,h])=>[t,Math.round(h),0]);
      }
      let detail;
      if (a.coords.length>=10) {
        let j=0;
        const pts=a.coords.sort((x,y)=>x[0]-y[0]).map(([t,lat,lon,ele])=>{
          while (j+1<a.beats.length && a.beats[j+1][0]<=t) j++;
          const sample=a.beats[j];
          return {t,lat,lon,ele,hr:sample && Math.abs(sample[0]-t)<20000 ? sample[1] : 0};
        });
        try { detail=window.FILEIMP.build({pts,type:run?'running':'cycling',sess:{asc:a.elev,cal:a.cal}},name).detail; } catch (_) {}
      }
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
      S.log.push(entry); added++;
    }
    const ws=S.body.weights ||= [];
    for (const w of weights) if(w.kg>0 && !ws.some(x=>Math.abs(x.t-w.t)<1000)) {
      ws.push({t:w.t,kg:Math.round(w.kg*100)/100,health:true}); measured++;
    }
    if(measured && ws.some(w=>w.health)) {
      for(let i=ws.length-1;i>=0;i--) if(ws[i].initial) ws.splice(i,1);
    }
    if(added||measured) {
      ws.sort((a,b)=>a.t-b.t); S.log.sort((a,b)=>a.start-b.start);
      if(!c.save()) throw Error('Espace de stockage insuffisant');
      if(!S.draft) c.render();
    }
    post('importResult',{message:added+' sortie(s) et '+measured+' pesée(s) ajoutées.'+(failed?' Certains tracés n’ont pas pu être enregistrés.':'')});
  } catch(e) { post('importResult',{message:'Import interrompu. '+e.message}); }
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
        t: s.t || '', ok: !!s.ok
      }))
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
      else { d.watchEnd = m.at; c.finish(); }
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
  const S = C().S(), sig = JSON.stringify([S.plans, S.program.map(p => p.id + p.name), S.log.length, !!S.draft, S.set.goal, new Date().toDateString()]);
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
window.CARNET_NATIVE = { thumbnail, templateEditor, action, receive, command, health };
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
