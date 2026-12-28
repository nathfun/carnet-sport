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
/* L'app part de valeurs toutes faites (176 cm, 20 ans, 67 kg) tant que la personne n'a rien rempli : elles ne partent jamais comme si elles étaient vraies. */
function profile() {
  const b = S().body || {}, y = new Date().getFullYear(), o = {}, by = +b.birth || 0, h = +b.h || 0; if (by > 1920 && by <= y - 15 && by !== y - 20 && by !== 2006) o.age = y - by; if (h > 120 && h !== 176) o.taille_cm = h; if (['h', 'f'].includes(b.sex)) o.sexe = b.sex === 'f' ? 'femme' : 'homme';
  const M = {}; for (const m of [...(b.meas || [])].sort((p, q) => (p.t || 0) - (q.t || 0))) for (const k of ['bras', 'taille', 'cuisses', 'poitrine']) if (+m[k] > 0) M[k] = +m[k]; if (Object.keys(M).length) o.tours_cm = M; return o;
}
function level() { const L = gym(), n = L.length; if (!n) return 'aucune séance de musculation notée dans l\'app'; const w = Math.max(1, Math.round((Date.now() - L[0].start) / 6048e5)); return `${n} séance${n > 1 ? 's' : ''} de musculation notée${n > 1 ? 's' : ''} en ${w} semaine${w > 1 ? 's' : ''}`; }
function base(focus) {
  const s = S(), m = window.COACH.call('coachme'), P = s.program.filter(shown).slice(0, 7), fo = window.COACH.call('coachfollow');
  const o = { date: date(Date.now()), objectif: cut(s.set.obj, 200), seances_par_semaine: +s.set.goal || 1, salle: m.salle, materiel: window.SALLE.gear() || 'pas encore indiqué', experience: level(), point_sensible: m.sens, preferences: m.pref, semaine_legere: !!window.DELOAD?.active(),
    programme: P.map(p => ({ nom: String(p.name), exercices: (p.ex || []).slice(0, 12).map(e => exo(e, p.id, p.id === focus)) })),
    dernieres_seances: gym().slice(-6).reverse().map(l => ({ date: date(l.start), nom: String(l.name || 'Séance'), constat: window.COACH.analyse(l).title, ressenti: String(l.feel || ''), note: cut(l.note, 240), exercices: (l.ex || []).slice(0, 10).map(e => `${e.n} : ${sets(work(e))}`) })),
    courses: s.log.filter(l => kindOf(l) !== 'gym' && +l.km > 0 && l.start > Date.now() - 30 * DAY).sort((a, b) => b.start - a.start).slice(0, 5).map(l => ({ date: date(l.start), type: kindOf(l) === 'run' ? 'course' : 'vélo', km: r1(+l.km), minutes: Math.round((+l.sec || 0) / 60) })),
    conseils: fo.adv.map(a => ({ conseil: a.t, date: date(a.at), etat: a.st === 'ok' ? 'suivi' : a.st === 'no' ? 'pas suivi' : 'en cours', detail: a.s })) };
  const st = state.v?.consent; if (st?.health) { const W = (s.body?.weights || []).filter(w => !w.initial).slice(-1)[0]; o.sante = { poids_kg: W ? +W.kg : null, frequence_cardiaque_moyenne: s.log.filter(l => +l.hr > 0).slice(-3).map(l => `${date(l.start)} : ${Math.round(+l.hr)}`) }; }
  if (st?.profil) { const p = profile(); if (Object.keys(p).length) o.profil = p; }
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

/* ---------- programme : l'IA choisit dans cette liste, et rien d'autre ---------- */
const TYPE = { s: 'grand mouvement', c: 'plusieurs articulations', i: 'isolation', a: 'abdos', d: 'cardio' }, kitOf = t => String(t || '').split(/[\s,]+/).filter((k, i, A) => window.SALLE.KEYS.has(k) && A.indexOf(k) === i);
const LIB = () => window.LIBRARY || [], kitSet = K => K?.length ? new Set(K) : null, fits = (id, K) => K?.length ? window.SALLE.can(id, kitSet(K)) : window.SALLE.ok(id);
function choices(K) { const n = {}; return LIB().filter(e => e.k !== 'e' && !window.SALLE.HARD.has(e.id) && fits(e.id, K) && (n[e.m] = (n[e.m] || 0) + 1) <= (e.k === 'd' ? 6 : 20)); }
const DAYS = ['dimanche', 'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi'], mins = X => Math.max(5, Math.round(X.reduce((a, e) => a + e.sets * (45 + e.rest), 0) / 300) * 5);
/* Chaque exercice est repris de la bibliothèque : le nom, l'id et la démo viennent de l'app, jamais de l'IA. */
function sessions(raw, K) {
  const L = (Array.isArray(raw) ? raw : []).slice(0, 6), used = new Set(), out = [];
  for (const s of L) {
    const seen = new Set(), ex = []; for (const x of (s.ex || []).slice(0, 9)) { const e = LIB().find(y => y.id === String(x.id)); if (!e || e.k === 'e' || seen.has(e.id) || window.SALLE.HARD.has(e.id) || !fits(e.id, K)) continue; seen.add(e.id);
      const m = String(x.reps || '').match(/^\s*(\d{1,3})(?:\s*[-–à]\s*(\d{1,3}))?/), a = m ? +m[1] : 0, b = m && m[2] ? +m[2] : 0, good = a > 0 && a <= 120 && (!b || (b > a && b <= 120)), lim = (v, p, q, d) => v ? Math.min(q, Math.max(p, v)) : d;
      ex.push({ id: e.id, n: e.n, sets: lim(Math.round(+x.sets), 1, 5, 3), reps: good ? (b ? `${a}-${b}` : String(a)) : String(e.reps), rest: lim(Math.round(+x.rest / 15) * 15, 30, 240, 90) }); }
    if (ex.length < 3) return null; let d = (Math.round(+s.jour) || 0) % 7; if (!(+s.jour >= 1 && +s.jour <= 7) || used.has(d)) d = [1, 3, 5, 2, 4, 6, 0].find(z => !used.has(z)); used.add(d); out.push({ name: cut(s.nom, 30) || `Séance ${'ABCDEF'[out.length]}`, day: d, ex });
  }
  const N = {}; for (const s of out) { N[s.name] = (N[s.name] || 0) + 1; if (N[s.name] > 1) s.name += ' ' + N[s.name]; } return out.length ? out.sort((a, b) => (a.day + 6) % 7 - (b.day + 6) % 7) : null;
}
const gearTxt = K => K.length ? `Avec : ${window.SALLE.gear(kitSet(K)).join(', ')}. Ton matériel sera mis à jour.` : window.SALLE.gear() ? 'Avec le matériel que tu as coché' : 'Matériel pas indiqué : prévu pour une salle complète';
const recap = a => a.sess ? `Programme proposé : ${a.sess.map(s => `${s.name} (${DAYS[s.day]}) : ${s.ex.map(e => e.n).join(', ')}`).join('. ')}` : 'Programme demandé, pas encore écrit';
const waiting = L => [...L].reverse().find(m => !m.done && m.at > Date.now() - 2 * DAY && m.acts?.[0]?.k === 'prog' && m.acts[0].sess);
function writeProg(a, mode, plan) {
  const s = S(), t = Date.now(), L = sessions(a.sess.map(x => ({ nom: x.name, jour: x.day || 7, ex: x.ex })), a.kit); if (!L || L.length !== a.sess.length) return false;
  if (a.kit?.length) window.SALLE.setKit(a.kit);
  const N = L.map((x, i) => ({ id: 'g' + t.toString(36) + i, name: x.name, sub: 'Écrit avec Braizy', ex: x.ex.map(e => ({ ...e, q: LIB().find(y => y.id === e.id).q })) })); s.plans ||= [];
  if (mode === 'replace') { s.plans = s.plans.filter(p => p.kind !== 'muscu'); s.program = N; s.set.prSession = false; } else s.program.push(...N);
  if (plan) N.forEach((p, i) => s.plans.push({ id: 'p_' + p.id, kind: 'muscu', sid: p.id, name: '', days: [L[i].day], repeat: 'week', moment: 'apm', from: t })); s.set.genDone = true; return true;
}

/* ---------- changements proposés : tout est contrôlé ici ---------- */
const BY = () => new Map((window.LIBRARY || []).map(e => [norm(e.n), e]));
function check(a) {
  const H = inProg(a.ex), e = H[0]?.e, n = e ? short(e.n) : '';
  if (a.k === 'rest' && e) { const v = Math.round(a.v / 15) * 15; if (v >= 30 && v <= 300 && v !== +e.rest) return { k: 'rest', ex: e.id, v, t: `Repos : ${low(n)}`, s: `${rest(+e.rest || 90)} aujourd'hui`, r: rest(v) }; }
  if (a.k === 'kg' && e) { const L = C().lastSets(e.id), last = L ? Math.max(0, ...work({ sets: L }).map(x => num(x.kg))) : 0, v = Math.round(a.v * 4) / 4; if (last > 0 && v >= last * .4 && v <= last + Math.max(2.5, last * .06) && v !== last) return { k: 'kg', ex: e.id, v, t: n, s: `La dernière fois ${fr(last)} kg`, r: `${fr(v)} kg` }; }
  if (a.k === 'swap' && e) { const t = BY().get(norm(a.to)); if (t && t.id !== e.id && window.SALLE.ok(t.id) && !window.SALLE.HARD.has(t.id) && t.m === C().metaOf(e.id)?.m && H.some(x => !x.p.ex.some(y => y.id === t.id))) return { k: 'swap', ex: e.id, to: t.id, v: 0, t: n, s: 'devient', r: short(t.n) }; }
  if (a.k === 'deload' && window.DELOAD && !window.DELOAD.active()) return { k: 'deload', v: 0, t: 'Semaine légère', s: 'Charges à 60 %, une série en moins', r: '7 jours' };
  if (a.k === 'kit') { const K = kitOf(a.ex); if (K.length) return { k: 'kit', kit: K, v: 0, t: 'Ton matériel', s: 'Les exercices proposés s\'y adapteront', r: window.SALLE.gear(kitSet(K)).join(', ') }; }
  if (a.k === 'prog' && cut(a.to, 500)) { const K = kitOf(a.ex); return { k: 'prog', kit: K, ask: cut(a.to, 500), v: 0, t: 'Ton programme', s: gearTxt(K), r: '' }; }
  const M = { sens: 'Point sensible', pref: 'Tu préfères', obj: 'Ton objectif' }; if (M[a.k] && cut(a.to, 160)) return { k: a.k, to: cut(a.to, 160), v: 0, t: 'Retenir', s: M[a.k], r: cut(a.to, 160) };
  return null;
}
function applyAct(a) {
  const s = S(); if (a.k === 'rest') { for (const x of inProg(a.ex)) x.e.rest = a.v; } else if (a.k === 'kg') { s.coach = { ...(s.coach || {}), next: { ...(s.coach?.next || {}), [a.ex]: { kg: a.v, t: Date.now() } } }; }
  else if (a.k === 'swap') { const n = window.SALLE.call('salleswap', { list: inProg(a.ex).map(x => ({ sid: x.p.id, i: x.i, id: a.ex, to: a.to })) }); if (inProg(a.ex).length && !inProg(a.to).length) return false; void n; }
  else if (a.k === 'deload') window.DELOAD.start(); else if (a.k === 'kit') window.SALLE.setKit(a.kit); else if (['sens', 'pref', 'obj'].includes(a.k)) window.COACH.call('coachset', { [a.k]: a.to }); else return false; return true;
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
const view = () => { const v = state.v; return { ready: !!v?.ready, allowed: !!v?.allowed, mail: v?.mail !== false, ok: !!v?.consent, health: !!v?.consent?.health, food: !!v?.consent?.food, profil: !!v?.consent?.profil, age: String(v?.consent?.age || ''), tier: +v?.tier || 0, left: v?.left ?? -1, resets: +v?.resets || 0 }; };
const live = async () => { if (!state.v) await status(); return state.v?.ready && state.v.allowed && state.v.mail !== false && state.v.consent; };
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
const log = () => ({ list: (S().coachIA?.chat || []).map((m, i) => ({ i, me: m.r === 'u', t: String(m.t), at: +m.at || 0, done: !!m.done, acts: (m.acts || []).map(a => ({ t: String(a.t), s: String(a.s), r: String(a.r), ...(a.k === 'prog' ? { prog: true, sess: (a.sess || []).map(x => ({ name: x.name, day: x.day, min: mins(x.ex), ex: x.ex.map(e => ({ n: e.n, sets: e.sets, reps: e.reps, rest: e.rest })) })) } : {}) })) })), st: view() });
async function chat(a) {
  const t = cut(a.txt, 1000); if (!t) throw new Error('Écris ta question.'); if (!await live()) throw new Error(state.v?.mail === false ? 'Confirme d\'abord ton e-mail : ouvre le lien reçu, ou redemande-le dans ton compte.' : state.v?.ready ? 'Il faut d\'abord ton accord.' : 'Le coach n\'est pas encore branché.');
  return once('chat', async () => {
    // on ne reprend que la discussion récente : une vieille douleur ne doit pas revenir comme si elle datait d'aujourd'hui
    const old = (S().coachIA?.chat || []).filter(m => m.at > Date.now() - 2 * DAY).slice(-11).map(m => ({ r: m.r, t: m.t + (m.acts?.length ? `\n(Proposé : ${m.acts.map(x => x.k === 'prog' ? recap(x) : `${x.t} ${x.s} ${x.r}`).join(' ; ')}. ${m.done ? 'Appliqué.' : 'Pas appliqué.'})` : '') })), j = await net('/coach/chat', { ctx: { ...context(String(a.on || '')), materiel_cles: [...window.SALLE.KEYS].map(([k, x]) => `${k} = ${x[1]}`).join(' ; ') }, messages: [...old, { r: 'u', t }], tone: tone() }), now = Date.now(), L = box().chat;
    let acts = (j.actions || []).map(check).filter(Boolean).filter((x, i, A) => A.findIndex(y => y.k === x.k && y.ex === x.ex) === i).filter((x, i, A) => x.k === 'swap' || !x.ex || !A.some(y => y.k === 'swap' && y.ex === x.ex)); // un exercice remplacé n'a plus besoin d'autres réglages
    if (acts.some(x => x.k === 'prog')) acts = acts.filter(x => x.k === 'prog').slice(0, 1); // un programme se valide seul
    L.push({ r: 'u', t, at: now }, { r: 'c', t: j.txt, at: now + 1, ...(acts.length ? { acts } : {}) }); if (L.length > 80) L.splice(0, L.length - 80); C().save(); return log();
  });
}
/* Deuxième temps : la discussion a compris la demande, le programme s'écrit à part. L'écran l'appelle tout de suite, et peut réessayer. */
async function prog(a) {
  const at = +a.at, find = () => (S().coachIA?.chat || []).find(m => +m.at === at && m.r === 'c'), x0 = find()?.acts?.[0]; if (x0?.k !== 'prog') throw new Error('Cette demande n\'existe plus.'); if (x0.sess) return log(); if (!await live()) throw new Error('Il faut d\'abord ton accord.');
  return once('prog', async () => {
    const all = S().coachIA.chat, i = all.indexOf(find()), old = waiting(all.slice(0, i)), px = old?.acts[0], K = x0.kit?.length ? x0.kit : px?.kit || [], L = choices(K), b = base(''), c = {};
    for (const k of ['date', 'objectif', 'seances_par_semaine', 'experience', 'point_sensible', 'preferences', 'profil', 'sante']) if (b[k]) c[k] = b[k];
    c.demande = x0.ask; c.materiel = K.length ? window.SALLE.gear(kitSet(K)) : b.materiel; c.exercices = L.map(e => `${e.id} : ${e.n} (${e.m}, ${TYPE[e.k] || 'exercice'})`);
    if (px) c.programme_propose = px.sess.map(s => ({ nom: s.name, jour: s.day || 7, exercices: s.ex.map(e => `${e.id} : ${e.sets} x ${e.reps}, repos ${e.rest} s`) }));
    const j = await net('/coach/prog', { ctx: c, messages: all.slice(Math.max(0, i - 7), i).filter(m => m.at > Date.now() - 2 * DAY).map(m => ({ r: m.r, t: m.t })), tone: tone() }), R = sessions(j.sess, K), m = find(); if (!m) throw new Error('Cette demande n\'existe plus.'); if (!R) throw new Error('Le programme reçu n\'allait pas avec ton matériel. Réessaie.');
    Object.assign(m.acts[0], { sess: R, kit: K, s: gearTxt(K) }); if (j.mot) m.t = j.mot; C().save(); return log();
  });
}
function applyMsg(a) { const m = S().coachIA?.chat?.[+a.i]; if (!m?.acts || m.done) throw new Error('Déjà appliqué.'); let n = 0;
  if (m.acts[0]?.k === 'prog') { const x = m.acts[0]; if (!x.sess) throw new Error('Le programme n\'est pas encore écrit.'); if (!writeProg(x, a.mode === 'replace' ? 'replace' : 'add', a.plan !== false)) throw new Error('Ce programme ne va plus avec ton matériel. Demande-m\'en un nouveau.'); m.done = true; C().save(); return log(); }
  for (const x of m.acts) { const c = check(x.k === 'swap' ? { ...x, to: (window.LIBRARY.find(e => e.id === x.to) || {}).n } : x.k === 'kit' ? { ...x, ex: (x.kit || []).join(' ') } : x); if (c && applyAct(c)) n++; } if (!n) throw new Error('Ce changement n\'est plus possible : ton programme a changé.'); m.done = true; C().save(); return log(); }
async function consent(a) { await net('/coach/consent', { on: !!a.on, health: !!a.health, food: !!a.food, profil: !!a.profil, age: String(a.age || '') }); return status(); }
async function admin(a) { const j = await net('/coach/admin', a.u ? { u: String(a.u), on: !!a.on } : null); return { ready: !!j.ready, users: (j.users || []).map(String), cost: +j.cost || 0, cap: +j.cap || 0, n: +j.n || 0 }; }
const clear = () => { delete S().coachIA; C().save(); return log(); };
const API = { coachiastatus: status, coachiaok: consent, coachiaday: day, coachiaweek: week, coachiachat: chat, coachiaprog: prog, coachialog: log, coachiado: applyMsg, coachiaclear: clear, coachiaadmin: admin }, W = new Set(['coachiaday', 'coachiaweek', 'coachiachat', 'coachiaprog', 'coachiado', 'coachiaclear']);
window.COACHIA = { call: (fn, a) => { if (!Object.hasOwn(API, fn)) throw new Error('fonction inconnue'); return API[fn](a || {}); }, writes: fn => W.has(fn), _test: { context, check, state, profile, sessions, choices } };
}
