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

let lastState = '', lastRem = '', remAt = 0;
function sync() {
  if (!on || !C()) return;
  const s = JSON.stringify(snapshot());
  if (s !== lastState) { lastState = s; post('state', { state: JSON.parse(s) }); }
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

window.NATIVE = { on, sync, action, html };
window.CARNET_NATIVE = { action };
if (on) {
  document.documentElement.classList.add('native');
  const ready = () => { if (!window.CARNET) return setTimeout(ready, 200); post('ready', {}); sync(); };
  ready();
}
}
