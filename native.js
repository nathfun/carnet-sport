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
      const [hh, mm] = HOURS[p.moment] || [17, 0], at = new Date(y, m, d + k, hh - 1, mm).getTime();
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
  const sig = JSON.stringify([S._owner, S.program, S.log.at(-1)?.id, S.set.exRest, S.log.length]);
  if (sig !== signature) {
    plans = S.program.filter(p => p.ex?.length).map(p => compact({...p, ex:p.ex.map(C().prepareExercise(p))}, false));
    signature = sig;
  }
  const state = snapshot();
  state.owner = String(S._owner || '');
  state.plans = plans;
  if (state.active) {
    state.workoutID = d.id;
    state.current = compact(d, true);
    const el = document.getElementById('watchPulse'), last = d.pulse?.at(-1);
    if (el) el.textContent = last && Date.now() - last[0] < 30000 ? '♥ ' + last[1] + ' bpm' : '';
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
      if (m.action === 'pulse' && m.at <= logged.end) addPulse(logged, m);
      ack.push(m.key);
      continue;
    }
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
    if (m.action === 'finish') {
      d.watchEnd = m.at;
      c.finish();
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
  if (!d.pulse.some(x => x[0] === m.at)) d.pulse.push([m.at,m.bpm,m.index]);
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
    <p>Moyenne ${avg(rates)} bpm · Pic ${high} bpm</p>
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
    if (a === 'validate') { const j = cur ? cur.sets.findIndex(s => !s.ok) : -1; if (j >= 0) press({ act: 'ck', j: String(j) }); }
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
window.CARNET_NATIVE = { action, receive };
if (on) {
  document.documentElement.classList.add('native');
  const ready = () => { if (!window.CARNET) return setTimeout(ready, 200); post('ready', {}); sync(); };
  ready();
}
}
