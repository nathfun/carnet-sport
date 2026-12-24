'use strict';
/* Coach avec l'IA. Ce fichier prépare ce qui part (rien de plus que ce que l'écran d'accord annonce), range les réponses,
   et vérifie chaque changement proposé : l'IA propose, l'app contrôle, la personne décide. La clé n'est jamais ici. */
{
const C = () => window.CARNET, S = () => C().S(), Y = () => window.SYNC, DAY = 864e5, num = v => parseFloat(String(v ?? '').replace(',', '.')) || 0, r1 = v => Math.round(v * 10) / 10, fr = v => String(r1(v)).replace('.', ',');
const norm = t => String(t || '').toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/[^a-z0-9]+/g, ' ').trim(), cut = (t, n) => String(t || '').trim().slice(0, n), short = n => String(n || '').replace(/\s*\(.*?\)/g, ''), low = t => t.charAt(0).toLowerCase() + t.slice(1);
const work = e => (e?.sets || []).filter(x => x.t !== 'e' && x.ok !== false && num(x.r) > 0), sets = L => L.map(x => num(x.kg) ? `${num(x.kg)}x${num(x.r)}` : `x${num(x.r)}`).join(', '), date = t => new Date(t).toLocaleDateString('fr-FR', { weekday: 'long', day: 'numeric', month: 'long' }), rest = s => s >= 60 ? `${Math.floor(s / 60)} min${s % 60 ? ' ' + String(s % 60).padStart(2, '0') : ''}` : `${s} s`;
const kindOf = l => l.kind === 'run' ? 'run' : l.kind === 'bike' ? 'bike' : 'gym', gym = () => S().log.filter(l => kindOf(l) === 'gym').sort((a, b) => a.start - b.start), shown = p => p.kind !== 'pr';
const box = () => { const s = S(); s.coachIA ||= {}; s.coachIA.day ||= {}; s.coachIA.week ||= {}; s.coachIA.chat ||= []; return s.coachIA; };
const inProg = id => S().program.filter(shown).flatMap(p => (p.ex || []).map((e, i) => ({ p, e, i }))).filter(x => x.e.id === id);

/* ---------- ce que le coach reçoit ---------- */
const alts = id => { try { return window.SALLE.call('sallealts', { id }).list.slice(0, 3).map(x => x.n); } catch (_) { return []; } };
function nextTxt(id, sid) { const n = window.COACH.next(id, sid); return n && n.kg > 0 ? `${n.kg} kg x ${n.reps} (${low(n.why)})` : ''; }
function exo(e, sid, withAlts) { const l = C().lastSets(e.id), o = { id: String(e.id), nom: String(e.n), series: +e.sets || 3, repetitions: String(e.reps || ''), repos_s: +e.rest || 90 }; if (l) o.derniere_fois = sets(work({ sets: l })); const n = nextTxt(e.id, sid); if (n) o.prochaine_fois = n; if (withAlts) o.remplacants = alts(e.id); return o; }
function base(focus) {
  const s = S(), m = window.COACH.call('coachme'), P = s.program.filter(shown).slice(0, 7), fo = window.COACH.call('coachfollow');
  const o = { date: date(Date.now()), objectif: cut(s.set.obj, 200), seances_par_semaine: +s.set.goal || 1, salle: m.salle, point_sensible: m.sens, preferences: m.pref, semaine_legere: !!window.DELOAD?.active(),
    programme: P.map(p => ({ nom: String(p.name), exercices: (p.ex || []).slice(0, 12).map(e => exo(e, p.id, p.id === focus)) })),
    dernieres_seances: gym().slice(-6).reverse().map(l => ({ date: date(l.start), nom: String(l.name || 'Séance'), constat: window.COACH.analyse(l).title, ressenti: String(l.feel || ''), note: cut(l.note, 240), exercices: (l.ex || []).slice(0, 10).map(e => `${e.n} : ${sets(work(e))}`) })),
    courses: s.log.filter(l => kindOf(l) !== 'gym' && +l.km > 0 && l.start > Date.now() - 30 * DAY).sort((a, b) => b.start - a.start).slice(0, 5).map(l => ({ date: date(l.start), type: kindOf(l) === 'run' ? 'course' : 'vélo', km: r1(+l.km), minutes: Math.round((+l.sec || 0) / 60) })),
    conseils: fo.adv.map(a => ({ conseil: a.t, date: date(a.at), etat: a.st === 'ok' ? 'suivi' : a.st === 'no' ? 'pas suivi' : 'en cours', detail: a.s })) };
  const st = state.v?.consent; if (st?.health) { const W = (s.body?.weights || []).slice(-1)[0]; o.sante = { poids_kg: W ? +W.kg : null, frequence_cardiaque_moyenne: s.log.filter(l => +l.hr > 0).slice(-3).map(l => `${date(l.start)} : ${Math.round(+l.hr)}`) }; }
  if (st?.food) try { const D = window.NUTRI.call('stats', { n: 7 }).days.filter(d => d.ok), T = window.NUTRI.call('goal'); if (D.length) o.repas = { jours_notes: D.length, proteines_moyenne_g: Math.round(D.reduce((a, d) => a + d.p, 0) / D.length), proteines_repere_g: T.p }; } catch (_) { }
  return o;
}
/* La séance d'où vient la question : une séance passée (« day:id »), la séance en cours (« workout »), ou rien. */
function context(on) {
  const s = S(), d = s.draft; let focus = ''; try { focus = window.VIEWS.plannedToday().find(p => p.kind === 'muscu')?.sid || ''; } catch (_) { }
  if (on === 'workout' && d?.ex?.length) { const o = base(d.sid), e = d.ex[d.cur]; o.seance_en_cours = { nom: d.name, minutes: Math.round((Date.now() - d.start) / 6e4), exercice_actuel: e.n, exercices: d.ex.map(x => ({ id: x.id, nom: x.n, prevu: `${x.sets.length} x ${x.reps}`, fait: sets(x.sets.filter(z => z.ok)) })) }; return o; }
  if (String(on).startsWith('day:')) { const l = s.log.find(x => String(x.id) === on.slice(4)); if (l) { const o = base(l.sid); o.seance = detail(l); return o; } }
  const o = base(focus), p = s.program.find(x => x.id === focus); if (p) o.seance_du_jour = p.name; return o;
}
function detail(l) { const a = window.COACH.analyse(l), v = window.COACH.call('coachday', { id: l.id, raw: true }); return { date: date(l.start), nom: String(l.name || 'Séance'), minutes: v.min, ressenti: String(l.feel || ''), note: cut(l.note, 400), records: l.prs || [], constats: a.points.map(p => `${p.t} (${p.s})`), exercices: a.rows.map(r => ({ nom: r.n, aujourd_hui: sets(r.w), derniere_fois: r.prev ? sets(r.prev) : 'jamais fait' })), prochaine_fois: v.next.map(n => `${n.n} : ${n.v} (${n.s})`) }; }

/* ---------- changements proposés : tout est contrôlé ici ---------- */
const BY = () => new Map((window.LIBRARY || []).map(e => [norm(e.n), e]));
function check(a) {
  const H = inProg(a.ex), e = H[0]?.e, n = e ? short(e.n) : '';
  if (a.k === 'rest' && e) { const v = Math.round(a.v / 15) * 15; if (v >= 30 && v <= 300 && v !== +e.rest) return { k: 'rest', ex: e.id, v, t: `Repos : ${low(n)}`, s: `${rest(+e.rest || 90)} aujourd'hui`, r: rest(v) }; }
  if (a.k === 'kg' && e) { const L = C().lastSets(e.id), last = L ? Math.max(0, ...work({ sets: L }).map(x => num(x.kg))) : 0, v = Math.round(a.v * 4) / 4; if (last > 0 && v >= last * .4 && v <= last + Math.max(2.5, last * .06) && v !== last) return { k: 'kg', ex: e.id, v, t: n, s: `La dernière fois ${fr(last)} kg`, r: `${fr(v)} kg` }; }
  if (a.k === 'swap' && e) { const t = BY().get(norm(a.to)); if (t && t.id !== e.id && window.SALLE.ok(t.id) && !window.SALLE.HARD.has(t.id) && t.m === C().metaOf(e.id)?.m && H.some(x => !x.p.ex.some(y => y.id === t.id))) return { k: 'swap', ex: e.id, to: t.id, v: 0, t: n, s: 'devient', r: short(t.n) }; }
  if (a.k === 'deload' && window.DELOAD && !window.DELOAD.active()) return { k: 'deload', v: 0, t: 'Semaine légère', s: 'Charges à 60 %, une série en moins', r: '7 jours' };
  const M = { sens: 'Point sensible', pref: 'Tu préfères', obj: 'Ton objectif' }; if (M[a.k] && cut(a.to, 160)) return { k: a.k, to: cut(a.to, 160), v: 0, t: 'Retenir', s: M[a.k], r: cut(a.to, 160) };
  return null;
}
function applyAct(a) {
  const s = S(); if (a.k === 'rest') { for (const x of inProg(a.ex)) x.e.rest = a.v; } else if (a.k === 'kg') { s.coach = { ...(s.coach || {}), next: { ...(s.coach?.next || {}), [a.ex]: { kg: a.v, t: Date.now() } } }; }
  else if (a.k === 'swap') { const n = window.SALLE.call('salleswap', { list: inProg(a.ex).map(x => ({ sid: x.p.id, i: x.i, id: a.ex, to: a.to })) }); if (inProg(a.ex).length && !inProg(a.to).length) return false; void n; }
  else if (a.k === 'deload') window.DELOAD.start(); else if (['sens', 'pref', 'obj'].includes(a.k)) window.COACH.call('coachset', { [a.k]: a.to }); else return false; return true;
}

/* ---------- serveur ---------- */
const state = { v: null };
async function net(path, body) {
  if (navigator.onLine === false) throw new Error('Pas de réseau. Tes analyses calculées marchent quand même.'); let r, j = {};
  try { r = await Y().api(path, body ? { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) } : {}); } catch (_) { throw new Error('Le coach ne répond pas. Vérifie ta connexion.'); }
  try { j = await r.json(); } catch (_) { } if (!r.ok) { const e = new Error(j.error || 'Le coach ne répond pas. Réessaie dans un instant.'); e.why = j.why || ''; throw e; }
  if (state.v && 'tier' in j) state.v = { ...state.v, tier: j.tier, left: j.left, resets: j.resets }; return j;
}
async function status() { const j = await net('/coach/status'); state.v = j; return view(); }
const view = () => { const v = state.v; return { ready: !!v?.ready, allowed: !!v?.allowed, ok: !!v?.consent, health: !!v?.consent?.health, food: !!v?.consent?.food, age: String(v?.consent?.age || ''), tier: +v?.tier || 0, left: v?.left ?? -1, resets: +v?.resets || 0 }; };
const live = async () => { if (!state.v) await status(); return state.v?.ready && state.v.allowed && state.v.consent; };
const tone = () => window.COACH.call('coachme').tone, trim = (o, n) => { const K = Object.keys(o).sort((a, b) => (o[b].at || 0) - (o[a].at || 0)); for (const k of K.slice(n)) delete o[k]; };
const busy = new Set(); async function once(k, f) { if (busy.has(k)) throw new Error('Ton coach écrit déjà.'); busy.add(k); try { return await f(); } finally { busy.delete(k); } }
async function day(a) {
  const id = String(a.id), l = S().log.find(x => String(x.id) === id); if (!l || kindOf(l) !== 'gym' || !(l.ex || []).some(e => work(e).length)) return { ia: false }; if (S().coachIA?.day?.[id]) return { ia: true };
  if (!a.ask && Date.now() - (l.end || l.start) > 2 * DAY) return { ia: false }; if (!await live()) return { ia: false };
  return once('d' + id, async () => { const o = base(l.sid), c = {}; for (const k of ['date', 'objectif', 'point_sensible', 'preferences', 'semaine_legere', 'dernieres_seances', 'conseils', 'sante']) if (o[k]) c[k] = o[k]; c.dernieres_seances = c.dernieres_seances.slice(0, 4); c.seance = detail(l); const j = await net('/coach/day', { ctx: c, tone: tone() }); box().day[id] = { t: j.title, p: j.points, f: j.follow || '', at: Date.now() }; trim(box().day, 60); C().save(); return { ia: true }; });
}
async function week(a) {
  const w = window.COACH.call('coachweek', { t: +a.t }), k = String(w.at); if (S().coachIA?.week?.[k]) return { ia: true }; if (!w.over || Date.now() - w.to > 14 * DAY || !(w.sessions || w.run || w.bike) || !await live()) return { ia: false };
  return once('w' + k, async () => { const o = base(''), c = {}; for (const x of ['date', 'objectif', 'seances_par_semaine', 'point_sensible', 'preferences', 'conseils', 'sante', 'repas']) if (o[x]) c[x] = o[x];
    const L = S().log.filter(l => l.start >= w.at && l.start < w.to + DAY).sort((p, q) => p.start - q.start); c.semaine = { du: date(w.at), au: date(w.to), seances: `${w.sessions} sur ${w.goal}`, course_km: w.run, velo_km: w.bike, series_par_muscle: w.mus.map(m => `${m.n} : ${m.v} (repère ${m.o})`), detail: L.filter(l => kindOf(l) === 'gym').map(l => ({ date: date(l.start), nom: String(l.name || 'Séance'), constats: window.COACH.analyse(l).points.map(p => p.t), ressenti: String(l.feel || '') })), propositions: w.props.map(p => p.t) };
    const j = await net('/coach/week', { ctx: c, tone: tone() }); box().week[k] = { t: j.title, x: j.text, at: Date.now() }; trim(box().week, 20); C().save(); return { ia: true }; });
}
const log = () => ({ list: (S().coachIA?.chat || []).map((m, i) => ({ i, me: m.r === 'u', t: String(m.t), at: +m.at || 0, done: !!m.done, acts: (m.acts || []).map(a => ({ t: String(a.t), s: String(a.s), r: String(a.r) })) })), st: view() });
async function chat(a) {
  const t = cut(a.txt, 1000); if (!t) throw new Error('Écris ta question.'); if (!await live()) throw new Error(state.v?.ready ? 'Il faut d\'abord ton accord.' : 'Le coach n\'est pas encore branché.');
  return once('chat', async () => {
    // on ne reprend que la discussion récente : une vieille douleur ne doit pas revenir comme si elle datait d'aujourd'hui
    const old = (S().coachIA?.chat || []).filter(m => m.at > Date.now() - 2 * DAY).slice(-11).map(m => ({ r: m.r, t: m.t + (m.acts?.length ? `\n(Proposé : ${m.acts.map(x => `${x.t} ${x.s} ${x.r}`).join(' ; ')}. ${m.done ? 'Appliqué.' : 'Pas appliqué.'})` : '') })), j = await net('/coach/chat', { ctx: context(String(a.on || '')), messages: [...old, { r: 'u', t }], tone: tone() }), now = Date.now(), L = box().chat;
    const acts = (j.actions || []).map(check).filter(Boolean).filter((x, i, A) => A.findIndex(y => y.k === x.k && y.ex === x.ex) === i).filter((x, i, A) => x.k === 'swap' || !x.ex || !A.some(y => y.k === 'swap' && y.ex === x.ex)); // un exercice remplacé n'a plus besoin d'autres réglages
    L.push({ r: 'u', t, at: now }, { r: 'c', t: j.txt, at: now + 1, ...(acts.length ? { acts } : {}) }); if (L.length > 80) L.splice(0, L.length - 80); C().save(); return log();
  });
}
function applyMsg(a) { const m = S().coachIA?.chat?.[+a.i]; if (!m?.acts || m.done) throw new Error('Déjà appliqué.'); let n = 0; for (const x of m.acts) { const c = check(x.k === 'swap' ? { ...x, to: (window.LIBRARY.find(e => e.id === x.to) || {}).n } : x); if (c && applyAct(c)) n++; } if (!n) throw new Error('Ce changement n\'est plus possible : ton programme a changé.'); m.done = true; C().save(); return log(); }
async function consent(a) { await net('/coach/consent', { on: !!a.on, health: !!a.health, food: !!a.food, age: String(a.age || '') }); return status(); }
async function admin(a) { const j = await net('/coach/admin', a.u ? { u: String(a.u), on: !!a.on } : null); return { ready: !!j.ready, users: (j.users || []).map(String), cost: +j.cost || 0, cap: +j.cap || 0, n: +j.n || 0 }; }
const clear = () => { delete S().coachIA; C().save(); return log(); };
const API = { coachiastatus: status, coachiaok: consent, coachiaday: day, coachiaweek: week, coachiachat: chat, coachialog: log, coachiado: applyMsg, coachiaclear: clear, coachiaadmin: admin }, W = new Set(['coachiaday', 'coachiaweek', 'coachiachat', 'coachiado', 'coachiaclear']);
window.COACHIA = { call: (fn, a) => { if (!Object.hasOwn(API, fn)) throw new Error('fonction inconnue'); return API[fn](a || {}); }, writes: fn => W.has(fn), _test: { context, check, state } };
}
