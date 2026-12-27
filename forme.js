'use strict';
/* Forme : effort de tous les sports, récupération par muscle, séance allégée, blocages, protéines et force,
   condition physique, prévisions de temps. Calculé sur l'iPhone, sans IA, à partir du seul journal de la personne.
   Ce sont des estimations : chaque texte le dit, et la réponse de la personne passe toujours avant le calcul. */
{
const C = () => window.CARNET, S = () => C().S(), DAY = 864e5, HOUR = 36e5;
const num = v => parseFloat(String(v ?? '').replace(',', '.')) || 0, r1 = v => Math.round(v * 10) / 10, r25 = v => Math.round(v / 2.5) * 2.5, fr = v => String(r1(v)).replace('.', ','), pl = (n, w) => `${n} ${w}${n > 1 ? 's' : ''}`, low = t => t.charAt(0).toLowerCase() + t.slice(1), clamp = (v, a, b) => Math.min(b, Math.max(a, v)), mean = L => L.reduce((a, x) => a + x, 0) / (L.length || 1);
const kindOf = l => l.kind === 'run' ? 'run' : l.kind === 'bike' ? 'bike' : 'gym', work = e => (e?.sets || []).filter(x => x.t !== 'e' && x.ok !== false && num(x.r) > 0), e1 = x => num(x.kg) * (1 + Math.min(num(x.r) || 1, 12) / 30);
const d0 = t => { const d = new Date(t); d.setHours(0, 0, 0, 0); return +d; }, addD = (t, n) => { const d = new Date(t); d.setDate(d.getDate() + n); return +d; }, monday = t => { const d = new Date(d0(t)); d.setDate(d.getDate() - (d.getDay() + 6) % 7); return +d; }, daysTo = t => Math.round((d0(t) - d0(Date.now())) / DAY);
const wd = t => new Date(t).toLocaleDateString('fr-FR', { weekday: 'long' }), date = t => new Date(t).toLocaleDateString('fr-FR', { day: 'numeric', month: 'long' });
const ago = t => { const n = -daysTo(t); return n <= 0 ? 'aujourd\'hui' : n === 1 ? 'hier' : n === 2 ? 'avant-hier' : n < 7 ? wd(t) : `le ${date(t)}`; };
const past = () => { const now = Date.now(); return S().log.filter(l => +l.start > 0 && l.start <= now).sort((a, b) => a.start - b.start); }, gym = () => past().filter(l => kindOf(l) === 'gym');
const mins = l => l.kind && +l.sec > 0 ? l.sec / 60 : clamp(((+l.end || l.start) - l.start) / 6e4, 0, l.kind ? 1440 : 150), save = f => { const s = S(); s.coach = { ...(s.coach || {}) }; f(s.coach, s); C().save(); };

/* ---------- 1. effort : les minutes, multipliées par l'intensité ---------- */
const FEEL = { 'Épuisé': 3.2, 'Difficile': 2.8 };
/* 1 en zone 1, 5 en zone 5, sans marche entre deux zones */
function zone(hr) { const b = window.PROFILE?.zones?.()?.hr || [123, 154, 169, 184]; if (hr <= b[0]) return clamp(1 + (hr / b[0] - .8) * 2.5, .6, 1.5); for (let i = 1; i < b.length; i++) if (hr <= b[i]) return i + .5 + (hr - b[i - 1]) / (b[i] - b[i - 1]); return 5; }
function effort(l) {
  const m = mins(l), k = kindOf(l); if (!(m > 0)) return 0;
  if (k === 'gym') return (l.ex || []).some(e => work(e).length) ? Math.round(m * (FEEL[l.feel] || 2.3) * (l.deload ? .6 : 1)) : 0;
  const P = (l.pulse || []).map(x => +x[1]).filter(h => h > 40), hr = num(l.hr || l.avgHr);
  return Math.round(m * (P.length >= 10 ? mean(P.map(zone)) : hr > 40 ? zone(hr) : k === 'run' ? 2.6 : 2));
}
function charge() {
  const now = monday(Date.now()), W = Array.from({ length: 8 }, (_, i) => ({ t: addD(now, -7 * (7 - i)), gym: 0, run: 0, bike: 0 })), cur = { gym: [], run: [], bike: [] };
  for (const l of past()) { const w = W.find((x, i) => l.start >= x.t && (i === 7 || l.start < W[i + 1].t)); if (!w) continue; w[kindOf(l)] += effort(l); if (w === W[7]) cur[kindOf(l)].push(l); }
  const tot = w => w.gym + w.run + w.bike, before = W.slice(3, 7).map(tot), usual = before.filter(v => v > 0).length >= 3 ? mean(before) : 0, lo = Math.round(usual * .8 / 10) * 10, hi = Math.round(usual * 1.2 / 10) * 10, v = tot(W[7]), day = (new Date().getDay() + 6) % 7 + 1, over = day === 7;
  const km = L => L.reduce((a, l) => a + (+l.km || 0), 0), out = L => L.length ? `${pl(L.length, 'sortie')}, ${fr(km(L))} km` : 'Rien cette semaine';
  const st = !usual ? 'new' : v > hi ? 'high' : v >= lo ? 'ok' : over || v < lo * day / 7 * .5 ? 'low' : 'ok';
  const title = { new: 'On apprend ton habitude', high: 'Plus que d\'habitude', ok: 'Dans ton habitude', low: 'Semaine plus calme' }[st];
  const text = !usual ? 'Il faut au moins trois semaines d\'entraînement pour connaître ton rythme.' : `${v} points ${over ? 'cette semaine' : day <= 2 ? 'en début de semaine' : day <= 4 ? 'à mi-semaine' : 'en fin de semaine'}. D'habitude, tu finis entre ${lo} et ${hi}.${st === 'high' ? ' Garde les prochaines séances tranquilles.' : ''}`;
  return { weeks: W, v, lo, hi, st, title, text, rows: [['gym', 'Muscu', cur.gym.length ? pl(cur.gym.length, 'séance') : 'Rien cette semaine'], ['run', 'Course', out(cur.run)], ['bike', 'Vélo', out(cur.bike)]].filter(([k]) => W.some(w => w[k]) || !window.PROFILE || window.PROFILE.has(k)).map(([k, n, s]) => ({ k, n, s, v: W[7][k] })) };
}

/* ---------- 2. condition physique : l'effort par jour, lissé sur 42 jours ---------- */
function daily() { const m = new Map(); for (const l of past()) { const e = effort(l), k = d0(l.start); if (e) m.set(k, (m.get(k) || 0) + e); } return m; }
function condition() {
  const D = daily(), first = Math.min(...D.keys()), today = d0(Date.now()), pts = []; if (!D.size) return { ok: false, v: 0, d: 0, left: 42, title: 'Ta courbe commence ici', text: 'Elle se dessine dès ta première séance, tous sports confondus.', pts: [], from: today, stop: 0, keep: 0, last: [] };
  // aujourd'hui ne compte que si on a bougé : la valeur ne baisse pas dès le réveil
  let v = 0; for (let t = first; t <= today; t = addD(t, 1)) { const e = D.get(t) || 0; if (t < today || e) v += (e - v) / 42; pts.push(v); }
  const n = pts.length, back = n > 28 ? pts[n - 29] : 0, d = v - back, left = Math.max(0, 42 - n), pct = back > 1 ? d / back : 0, st = left ? 'new' : Math.abs(d) < 1 || Math.abs(pct) < .05 ? 'flat' : d > 0 ? 'up' : 'down';
  let recent = 0; for (let i = 0; i < 28; i++) recent += D.get(addD(today, -i)) || 0; const go = (x, k) => { for (let i = 0; i < 14; i++) x += (k - x) / 42; return x; }, idle = Math.round((today - Math.max(...D.keys())) / DAY);
  const text = { new: `Encore ${pl(left, 'jour')} pour une valeur fiable.`, up: 'Tu t\'entraînes plus que le mois dernier, et ça se voit.', flat: 'Ton rythme actuel la maintient.', down: idle >= 4 ? `${pl(idle, 'jour')} sans sport. Deux séances suffisent pour stopper la baisse.` : 'Tu fais un peu moins que le mois dernier. Elle remonte vite avec de la régularité.' }[st];
  const keep = pts.slice(-366).map(r1);
  return { ok: !left, left, v: r1(v), d: r1(d), st, title: { new: 'Elle se construit', up: 'Elle monte', flat: 'Elle est stable', down: 'Elle descend' }[st], text, pts: keep, from: addD(today, 1 - keep.length), stop: r1(go(v, 0)), keep: r1(go(v, recent / Math.min(28, n))),
    last: past().slice(-30).reverse().map(l => ({ id: String(l.id), k: kindOf(l), n: String(l.name || 'Séance'), at: +l.start, v: effort(l) })).filter(x => x.v).slice(0, 6) };
}

/* ---------- 3. récupération par muscle ---------- */
const LEGS = new Set(['Quadriceps', 'Ischios', 'Fessiers', 'Mollets']), ALL = ['Quadriceps', 'Ischios', 'Fessiers', 'Mollets', 'Dos', 'Pecs', 'Épaules', 'Biceps', 'Triceps', 'Abdos'], GOAL = m => ['Dos', 'Pecs', 'Quadriceps'].includes(m) ? 10 : ['Ischios', 'Épaules', 'Fessiers'].includes(m) ? 8 : 6;
const READY = m => m === 'Dos' ? 'Prêt' : m === 'Épaules' ? 'Prêtes' : 'Prêts', TES = m => (m === 'Dos' ? 'ton dos' : 'tes ' + low(m));
const CARDIO = { run: { Mollets: 1, Quadriceps: .9, Ischios: .8, Fessiers: .7 }, bike: { Quadriceps: 1, Fessiers: .8, Ischios: .5, Mollets: .4 } };
/* Les muscles qui aident, déduits du muscle principal et du type d'exercice : ils comptent pour moitié. */
function helpers(id, name) {
  const x = C().metaOf(id) || {}, n = String(x.n || name || '').toLowerCase(), big = x.k === 's' || x.k === 'c'; if (!big) return [];
  switch (x.m) { case 'Pecs': return ['Triceps', 'Épaules']; case 'Dos': return /soulevé|rack pull|deadlift/.test(n) ? ['Ischios', 'Fessiers'] : /shrug|lombaire|superman/.test(n) ? [] : ['Biceps']; case 'Épaules': return /développé|militaire|press|arnold|pompes/.test(n) ? ['Triceps'] : []; case 'Quadriceps': return ['Fessiers']; case 'Ischios': return ['Fessiers', 'Dos']; case 'Fessiers': return /squat|fente|step|presse/.test(n) ? ['Quadriceps', 'Ischios'] : ['Ischios']; case 'Triceps': return ['Pecs']; case 'Biceps': return ['Dos']; default: return []; }
}
/* Ce qu'une activité demande à chaque muscle, en équivalent de séries. */
function strain(l) {
  const m = new Map(), k = kindOf(l), add = (n, v) => n && v > 0 && m.set(n, (m.get(n) || 0) + v);
  if (k === 'gym') { const f = ({ 'Épuisé': 1.3, 'Difficile': 1.15 }[l.feel] || 1) * (l.deload ? .5 : 1); for (const e of l.ex || []) { const n = work(e).length * f; add(C().metaOf(e.id)?.m, n); for (const h of helpers(e.id, e.n)) add(h, n / 2); } }
  else { const e = effort(l), u = k === 'run' ? (e - 40) / 22 : (e - 60) / 30; for (const [n, c] of Object.entries(CARDIO[k])) add(n, clamp(u, 0, 14) * c); }
  return m;
}
const need = (m, u) => u < 2 ? 0 : LEGS.has(m) ? Math.min(84, 24 + 5 * u) : Math.min(60, 16 + 4 * u);
const cause = (l, sets) => { const k = kindOf(l), km = +l.km || 0; return { id: String(l.id), k, at: +l.start, n: k === 'gym' ? `${l.name || 'Séance'}${sets ? `, ${pl(sets, 'série')}` : ''}` : `${k === 'run' ? 'Course' : 'Vélo'}${km ? `, ${fr(km)} km` : ''}`, s: `${ago(l.start)}, ${dur(mins(l))}`, say: k === 'gym' ? `${l.name || 'Séance'} ${ago(l.start)}` : `${km ? fr(km) + ' km de ' : ''}${k === 'run' ? 'course' : 'vélo'} ${ago(l.start)}` }; };
const dur = m => { m = Math.round(m); return m >= 60 ? `${Math.floor(m / 60)} h${m % 60 ? ' ' + String(m % 60).padStart(2, '0') : ''}` : `${m} min`; };
function when(t) { const n = daysTo(t), h = new Date(t).getHours(), part = h < 12 ? ' matin' : h < 18 ? ' après-midi' : ' soir'; return n <= 0 ? (h < 18 ? 'cet après-midi' : 'ce soir') : (n === 1 ? 'demain' : wd(t)) + part; }
function recovery() {
  const now = Date.now(), L = past(), near = L.filter(l => (+l.end || l.start) > now - 7 * DAY), ST = new Map(near.map(l => [l, strain(l)])), week = new Map(), sore = S().coach?.sore || {}, G = L.filter(l => kindOf(l) === 'gym');
  const setsOf = (l, m) => (l.ex || []).filter(e => C().metaOf(e.id)?.m === m).reduce((a, e) => a + work(e).length, 0); for (const l of near) if (kindOf(l) === 'gym') for (const m of ALL) week.set(m, (week.get(m) || 0) + setsOf(l, m));
  // on ne signale un muscle oublié que s'il est travaillé d'habitude, et que la personne s'entraîne en ce moment
  const mine = new Set([...G.filter(l => l.start > now - 35 * DAY).flatMap(l => l.ex || []), ...S().program.filter(p => p.kind !== 'pr').flatMap(p => p.ex || [])].map(e => C().metaOf(e.id)?.m)), active = G.length >= 4 && G[0].start < now - 14 * DAY && G.at(-1).start > now - 8 * DAY;
  return ALL.map(m => {
    let ready = 0; const why = [];
    for (const l of near) { const u = ST.get(l).get(m) || 0, h = need(m, u); if (!h) continue; const end = +l.end || l.start; ready = end + Math.min(96, h + Math.max(0, ready - end) / HOUR / 2) * HOUR; why.push({ ...cause(l, kindOf(l) === 'gym' ? setsOf(l, m) : 0), left: end + h * HOUR - now, w: u * clamp((end + h * HOUR - now) / (h * HOUR), 0, 1) }); }
    const a = sore[m], fresh = a && a.t > now - DAY && !near.some(l => l.start > a.t && need(m, ST.get(l).get(m) || 0)) ? a.v : ''; if (fresh === 'ok') ready = 0; else if (fresh) ready = Math.max(ready, a.t + (fresh === 'sore' ? 48 : 24) * HOUR);
    const left = Math.max(0, (ready - now) / HOUR), sets = week.get(m) || 0, goal = GOAL(m), st = left >= 1 ? 'rec' : active && mine.has(m) && sets < goal * .5 && !near.some(l => kindOf(l) !== 'gym' && need(m, ST.get(l).get(m) || 0)) ? 'less' : 'ok', W = why.filter(x => x.left > 0).sort((x, y) => y.w - x.w), top = W[0]?.w || 1;
    return { m, st, left: Math.round(left), sets, goal, feel: fresh, s: st === 'rec' ? `${READY(m)} vers ${when(ready)}` : st === 'less' ? `${pl(sets, 'série')} en 7 jours, repère : ${goal}` : READY(m), why: (st === 'rec' ? W : []).slice(0, 4).map(({ left, w, ...x }) => ({ ...x, p: Math.max(8, Math.round(w / top * 100)) })) };
  });
}
function recView() { const L = recovery(), n = L.filter(x => x.st === 'rec').length, ord = { rec: 0, less: 1, ok: 2 }, light = adapt(); return { title: !n ? 'Tu es frais' : n >= 6 ? 'Ton corps récupère' : `${pl(n, 'muscle')} en récupération`, list: [...L].sort((a, b) => ord[a.st] - ord[b.st] || b.left - a.left), swap: light?.swap || null }; }
function sore(a) { const m = String(a.m); if (!ALL.includes(m) || !['ok', 'heavy', 'sore', ''].includes(a.v)) throw new Error('Demande invalide'); save(c => { c.sore = { ...(c.sore || {}) }; if (a.v) c.sore[m] = { v: a.v, t: Date.now() }; else delete c.sore[m]; }); return recView(); }

/* ---------- 4. séance du jour, allégée si ses muscles ne sont pas prêts ---------- */
const todays = () => { try { return window.VIEWS.plannedToday(); } catch (_) { return []; } }, tired = R => new Map(R.filter(x => x.st === 'rec' && x.left >= 10).map(x => [x.m, x]));
const setsIn = e => clamp(Math.round(num(e.sets)) || 3, 1, 12), share = (p, T) => { let a = 0, b = 0; for (const e of p.ex || []) { const n = setsIn(e); b += n; if (T.has(C().metaOf(e.id)?.m)) a += n; } return b ? a / b : 0; };
const names = L => { const legs = L.filter(m => LEGS.has(m)); return legs.length >= 2 ? (legs.length === L.length ? 'tes jambes' : 'tes muscles') : L.length > 1 ? 'tes muscles' : TES(L[0]); };
function adapt() {
  const p = S().program.find(x => x.id === todays().find(q => q.kind === 'muscu')?.sid); if (!p || !(p.ex || []).length || p.kind === 'pr' || S().draft || window.DELOAD?.active()) return null;
  const R = recovery(); let T = tired(R), part = share(p, T); if (part < .4) { T = new Map([...T].filter(([, x]) => x.left >= 24)); part = share(p, T); } if (part < .15) return null; // une petite partie de la séance : seulement si la fatigue est nette
  const cut = p.ex.map(() => 0), from = p.ex.reduce((a, e) => a + setsIn(e), 0), hit = p.ex.map((e, i) => i).filter(i => T.has(C().metaOf(p.ex[i].id)?.m)), aim = Math.max(1, Math.min(Math.round(from * .25), Math.round(hit.reduce((a, i) => a + setsIn(p.ex[i]), 0) / 2))); let n = 0;
  // une série de moins à la fois, en commençant par les derniers exercices, et jamais moins de deux séries
  for (let go = true; go && n < aim;) { go = false; for (const i of [...hit].reverse()) if (n < aim && setsIn(p.ex[i]) - cut[i] > 2) { cut[i]++; n++; go = true; } } if (!n) return null;
  const mus = [...new Set(hit.map(i => C().metaOf(p.ex[i].id).m))], W = mus.flatMap(m => T.get(m).why).sort((a, b) => b.p - a.p || b.at - a.at)[0], felt = mus.some(m => ['sore', 'heavy'].includes(T.get(m).feel)), hard = part >= .6 && mus.some(m => T.get(m).left >= 40 || T.get(m).feel === 'sore');
  const other = S().program.filter(x => x.id !== p.id && x.kind !== 'pr' && (x.ex || []).length >= 2 && share(x, T) <= .15 && !past().some(l => l.sid === x.id && l.start > Date.now() - 2 * DAY)).map(x => ({ x, t: past().filter(l => l.sid === x.id).at(-1)?.start || 0 })).sort((a, b) => a.t - b.t)[0]?.x;
  return { sid: String(p.id), t: part < .4 ? 'Aujourd\'hui, on allège un peu' : 'Aujourd\'hui, on allège', s: `${felt ? 'Tu l\'as dit' : W ? W.say : 'Efforts récents'} : ${names(mus)} récupère${names(mus).startsWith('ton ') ? '' : 'nt'} encore. Mêmes charges, ${pl(n, 'série')} en moins.`, from, to: from - n, cut, saved: Math.round(p.ex.reduce((a, e, i) => a + cut[i] * ((+e.rest || 90) + 40), 0) / 60), swap: hard && other ? { sid: String(other.id), n: String(other.name || 'Séance'), s: 'Ses muscles sont frais aujourd\'hui' } : null };
}
function cardioTip() { const p = todays().find(q => q.kind === 'run' || q.kind === 'bike'); if (!p) return null; const T = tired(recovery()), x = ['Quadriceps', 'Mollets'].map(m => T.get(m)).filter(Boolean).sort((a, b) => b.left - a.left)[0]; if (!x || x.left < 14) return null; return { k: p.kind, t: 'Jambes encore fatiguées', s: `${x.why[0] ? x.why[0].say + '. ' : ''}Fais-la tranquille aujourd'hui, garde l'intensité pour ${when(Date.now() + x.left * HOUR)}.` }; }
const day = () => ({ gym: adapt(), cardio: cardioTip(), rec: recovery().filter(x => x.st === 'rec').length });
function light(a) { const x = adapt(); if (!x || x.sid !== String(a.sid)) throw new Error('Séance introuvable'); save(c => { c.light = { sid: x.sid, cut: x.cut, t: Date.now() }; }); return { ok: true }; }
/* Appelé au lancement d'une séance : retire les séries prévues, une seule fois. */
function lighten(D) { const c = S().coach, L = c?.light; if (!L) return D; delete c.light; if (!D || String(D.sid) !== L.sid || Date.now() - L.t > 12e4) return D; D.ex.forEach((e, i) => { for (let n = L.cut[i] || 0; n > 0; n--) { const k = e.sets.map(x => x.t !== 'e' && !x.ok).lastIndexOf(true); if (k > 0) e.sets.splice(k, 1); } }); return D; }

/* ---------- 5. progression et blocages ---------- */
/* Où mène la tendance récente dans trois semaines. Volontairement prudent : la pente est freinée d'un tiers, plafonnée par semaine,
   et la fourchette s'élargit quand les séances sont irrégulières. `P` = [{t, v}], `max` = gain le plus grand par semaine, en part de la valeur. */
const AHEAD = 21;
function slope(P) { const x = P.map(p => (p.t - P[0].t) / (7 * DAY)), y = P.map(p => p.v), mx = mean(x), my = mean(y), d = x.reduce((a, v) => a + (v - mx) ** 2, 0), k = d ? x.reduce((a, v, i) => a + (v - mx) * (y[i] - my), 0) / d : 0; return { k, sd: Math.sqrt(mean(y.map((v, i) => (v - my - k * (x[i] - mx)) ** 2))) }; }
function ahead(P, v, max, flat) { const { k, sd } = slope(P), w = flat ? 0 : clamp(k / 1.5, -max * v, max * v), to = v + w * AHEAD / 7, e = clamp(sd, v * .01, v * .03); return { t: Date.now() + AHEAD * DAY, v: to, lo: to - e, hi: to + e }; }
const hist = id => gym().filter(l => !l.deload).map(l => ({ l, w: work((l.ex || []).find(e => e.id === id)).filter(x => !x.deload && num(x.kg) > 0) })).filter(x => x.w.length).map(({ l, w }) => ({ l, w, v: Math.max(...w.map(e1)), kg: Math.max(...w.map(x => num(x.kg))) }));
const inProg = id => S().program.filter(p => p.kind !== 'pr').flatMap(p => (p.ex || []).map((e, i) => ({ p, e, i }))).filter(x => x.e.id === id), nameOf = id => String(inProg(id)[0]?.e.n || C().metaOf(id)?.n || gym().flatMap(l => l.ex || []).find(e => e.id === id)?.n || '');
function stall(id, H = hist(id)) { const f = S().coach?.fix?.[id]; if (H.length < 4 || H.at(-1).l.start < Date.now() - 45 * DAY) return false; if (f && H.filter(x => x.l.start > f.t).length < 3) return false; return Math.max(...H.slice(-3).map(x => x.v)) <= Math.max(...H.slice(0, -3).map(x => x.v)) * 1.005; }
/* Où ajouter deux séries : cet exercice d'abord, puis un autre du même muscle, sans dépasser 5 séries. */
function room(id) { const m = C().metaOf(id)?.m, L = [...inProg(id), ...S().program.filter(p => p.kind !== 'pr').flatMap(p => (p.ex || []).map((e, i) => ({ p, e, i }))).filter(x => x.e.id !== id && C().metaOf(x.e.id)?.m === m)], out = []; let n = 2; for (const x of L) while (n && setsIn(x.e) + out.filter(y => y.e === x.e).length < 5) { out.push(x); n--; } return n ? [] : out; }
function progress(a) {
  const id = String(a.id), H = hist(id), n = nameOf(id), m = String(C().metaOf(id)?.m || ''), L = H.slice(-12); if (!H.length) return { id, n, m, v: 0, pts: [], st: 'new', s: 'Pas encore de série notée avec une charge.', ps: '', proj: null, text: '', opts: [], done: '' };
  const best = Math.max(...H.map(x => x.v)), v = Math.max(...H.slice(-3).map(x => x.v)), stuck = stall(id, H), f = S().coach?.fix?.[id], after = f ? H.filter(x => x.l.start > f.t).length : 0, base = L[0].v, out = { id, n, m, v: r1(v), pts: L.map(x => ({ t: +x.l.start, v: r1(x.v) })), st: H.length < 4 ? 'new' : stuck ? 'stuck' : v >= best * .999 && v > base * 1.01 ? 'up' : 'flat', opts: [], ps: '', proj: null, text: '', done: f && after < 3 ? `${{ sets: 'Deux séries ajoutées', down: 'Charge baissée', swap: 'Variante choisie' }[f.k] || 'Changement fait'} ${ago(f.t)}. On regarde le résultat après 3 séances.` : '' };
  const R70 = H.filter(x => x.l.start > Date.now() - 70 * DAY).map(x => ({ t: +x.l.start, v: x.v }));
  if (R70.length >= 4 && H.at(-1).l.start > Date.now() - 21 * DAY) { const q = ahead(R70, v, .0125, out.st === 'stuck'); out.proj = { t: q.t, v: r1(q.v), lo: r1(q.lo), hi: r1(q.hi) }; out.ps = out.st === 'stuck' ? `Sans rien changer, tu serais encore autour de ${fr(q.v)} kg dans 3 semaines.` : `À ce rythme, environ ${fr(q.v)} kg dans 3 semaines, entre ${fr(q.lo)} et ${fr(q.hi)}.`; }
  else out.ps = H.length < 4 ? '' : 'La projection revient après quelques séances récentes sur cet exercice.';
  out.s = out.st === 'new' ? `Encore ${pl(4 - H.length, 'séance')} pour dessiner une tendance.` : out.st === 'stuck' ? 'Ton maximum sur une répétition. Il ne monte plus depuis 3 séances.' : out.st === 'up' ? `Ton maximum sur une répétition. ${fr(v - base)} kg de mieux en ${L.length} séances.` : 'Ton maximum sur une répétition. Stable pour l\'instant.';
  if (!stuck) return out;
  const wk = gym().filter(l => l.start > Date.now() - 28 * DAY).flatMap(l => l.ex || []).filter(e => C().metaOf(e.id)?.m === m).reduce((x, e) => x + work(e).length, 0) / 4, goal = GOAL(m), hard = H.slice(-3).filter(x => FEEL[x.l.feel]).length >= 2, R = room(id), kg = H.at(-1).kg, down = kg < 15 ? Math.max(1, Math.floor(kg * .9)) : r25(kg * .9), step = kg < 15 ? 1 : 2.5, alt = (window.SALLE?.call('sallealts', { id })?.list || []).filter(x => !inProg(x.id).length)[0], O = [];
  if (R.length) O.push({ k: 'sets', t: '2 séries de plus par semaine', s: `Ajoutées à ${[...new Set(R.map(x => String(x.p.name || 'ta séance')))].join(' et ')}` });
  if (kg > 2 && down < kg && inProg(id).length) O.push({ k: 'down', t: 'Baisser de 10 %, puis remonter', s: `${fr(down)} kg, retour à ${fr(kg)} kg en ${pl(Math.ceil((kg - down) / step), 'séance')} environ` });
  if (alt && inProg(id).length) O.push({ k: 'swap', to: alt.id, t: 'Changer de variante', s: `${alt.n}${S().set.salle?.kit ? ', faisable avec ton matériel' : ''}` });
  const pick = (wk < goal * .8 && O.find(x => x.k === 'sets')) || (hard && O.find(x => x.k === 'down')) || O.find(x => x.k === 'down') || O[0];
  out.text = !O.length ? 'Cet exercice n\'est dans aucune de tes séances : ajoute-le à un modèle pour que l\'app puisse l\'adapter.' : pick.k === 'sets' ? `${m} : environ ${pl(Math.round(wk), 'série')} par semaine, pour un repère de ${goal}. C'est la piste la plus simple.` : hard ? 'Tes dernières séances étaient dures. Alléger un peu relance souvent la progression.' : 'Tu fais déjà assez de séries. Un petit recul aide souvent à repartir.';
  out.opts = [...new Set([pick, ...O])].filter(Boolean).map(x => ({ k: x.k, t: x.t, s: x.s, best: x === pick, to: x.to || '' })); return out;
}
function fix(a) {
  const id = String(a.id), x = progress({ id }).opts.find(o => o.k === a.k); if (!x) throw new Error('Ce changement n\'est plus possible');
  if (x.k === 'sets') for (const y of room(id)) y.e.sets = setsIn(y.e) + 1;
  const kg = hist(id).at(-1).kg; if (x.k === 'swap') window.SALLE.call('salleswap', { list: inProg(id).map(y => ({ sid: y.p.id, i: y.i, id, to: x.to })) });
  save(c => { if (x.k === 'down') c.next = { ...(c.next || {}), [id]: { kg: kg < 15 ? Math.max(1, Math.floor(kg * .9)) : r25(kg * .9), t: Date.now() } }; c.fix = { ...(c.fix || {}), [id]: { k: x.k, t: Date.now() } }; }); return progress({ id });
}
const stuck = () => ({ list: [...new Set(gym().slice(-12).flatMap(l => (l.ex || []).map(e => e.id)))].map(id => ({ id, H: hist(id) })).filter(x => stall(x.id, x.H)).slice(0, 6).map(({ id, H }) => ({ id: String(id), n: nameOf(id), s: `${fr(Math.max(...H.slice(-3).map(x => x.v)))} kg estimés, stable depuis 3 séances` })) });

/* Tous les exercices travaillés depuis trois mois : ceux qui bloquent d'abord, puis les plus pratiqués. */
function exos() {
  const L = gym().filter(l => l.start > Date.now() - 92 * DAY), n = new Map(); for (const l of L) for (const e of l.ex || []) n.set(e.id, (n.get(e.id) || 0) + 1);
  const ord = { stuck: 0, up: 1, flat: 2, new: 3 }, list = [...n].sort((a, b) => b[1] - a[1]).slice(0, 40).map(([id, c]) => ({ c, x: progress({ id }) })).filter(o => o.x.v > 0).sort((a, b) => ord[a.x.st] - ord[b.x.st] || b.c - a.c).map(({ x }) => ({ id: x.id, n: x.n, m: x.m, st: x.st, v: x.v, to: x.proj?.v || 0, s: { stuck: 'Bloqué depuis 3 séances', up: 'Ça monte', flat: 'Stable', new: 'Pas assez de séances' }[x.st], pts: x.pts.slice(-10).map(p => p.v) }));
  const k = list.filter(x => x.st === 'stuck').length, u = list.filter(x => x.st === 'up').length; return { list, title: !list.length ? 'Tes exercices arrivent ici' : k ? `${pl(k, 'exercice')} à débloquer` : u ? `${pl(u, 'exercice')} en progrès` : 'Aucun blocage', text: list.length ? 'Ta force estimée sur chaque exercice, et où elle te mène dans 3 semaines.' : 'Note une séance de muscu avec des charges pour voir ta progression.' };
}

/* ---------- 6. protéines et force ---------- */
function protein() {
  let D = []; try { D = window.NUTRI?.call('stats', { n: 90 })?.days || []; } catch (_) {} const now = monday(Date.now()), W = Array.from({ length: 12 }, (_, i) => addD(now, -7 * (12 - i))), best = new Map();
  for (const l of gym()) if (!l.deload && l.start >= addD(W[0], -21)) for (const e of l.ex || []) { const v = Math.max(0, ...work(e).map(e1)); if (v) { const m = best.get(e.id) || new Map(), k = monday(l.start); m.set(k, Math.max(m.get(k) || 0, v)); best.set(e.id, m); } }
  const rows = W.map(t => { const d = D.filter(x => x.t >= t && x.t < addD(t, 7) && x.ok), G = []; for (const m of best.values()) if (m.has(t)) for (let i = 1; i <= 3; i++) { const p = m.get(addD(t, -7 * i)); if (p) { G.push(clamp((m.get(t) / p - 1) / i * 100, -6, 6)); break; } } return { t, days: d.length, hit: d.length >= 4 && mean(d.map(x => x.p)) >= mean(d.map(x => x.tp)) * .95, g: G.length ? mean(G) : null, ok: d.length >= 4 && G.length > 0 }; });
  const V = rows.filter(x => x.ok), a = V.filter(x => x.hit).map(x => x.g), b = V.filter(x => !x.hit).map(x => x.g), enough = V.length >= 8 && a.length >= 3 && b.length >= 3, d = mean(a) - mean(b), sd = L => mean(L.map(x => (x - mean(L)) ** 2)), se = Math.sqrt(sd(a) / (a.length || 1) + sd(b) / (b.length || 1)), seen = enough && Math.abs(d) >= .25 && Math.abs(d) > se;
  const title = !enough ? 'Encore un peu de patience' : !seen ? 'Pas de différence visible chez toi' : d > 0 ? 'Tu progresses plus quand tu manges assez de protéines' : 'Chez toi, les protéines ne font pas la différence';
  const text = enough ? 'Gain moyen de force estimée, par semaine' : V.length < 8 ? `${pl(V.length, 'semaine')} utilisable${V.length > 1 ? 's' : ''} sur 8. Il faut 4 jours de repas notés et de la muscu dans la même semaine.` : 'Il faut au moins 3 semaines avec l\'objectif atteint et 3 sans, pour pouvoir comparer.';
  return { ok: enough, title, text, hit: r1(a.length ? mean(a) : 0), miss: r1(b.length ? mean(b) : 0), nh: a.length, nm: b.length, weeks: rows.map(x => ({ t: x.t, st: !x.ok ? 'none' : x.hit ? 'hit' : 'miss' })) };
}

/* ---------- 7. prévisions de temps ---------- */
/* Formule de Riegel (1981) : le temps augmente un peu plus vite que la distance. */
const riegel = (e, d) => e.sec * (d / e.d) ** 1.06, hms = s => { s = Math.round(s); const h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60, x = String(s % 60).padStart(2, '0'); return h ? `${h} h ${String(m).padStart(2, '0')}` : `${m}:${x}`; };
const RUNS = [['5 km', 5], ['10 km', 10], ['Semi', 21.0975], ['Marathon', 42.195]], RIDES = [['20 km', 20], ['40 km', 40], ['100 km', 100]], sane = (k, e) => { const v = e.d / e.sec * 3600; return k === 'run' ? v > 4 && v < 24 : v > 8 && v < 55; };
/* Le meilleur morceau d'une sortie vélo sur une distance, d'après le tracé. Les longues descentes ne comptent pas. */
function segment(s, km) { const T = s?.t || [], D = s?.d || [], A = s?.alt || [], n = T.length; if (n < 20 || D.length !== n || D[n - 1] < km * 1000) return 0; let j = 0, best = Infinity; for (let i = 0; i < n; i++) { while (j < n && D[j] - D[i] < km * 1000) j++; if (j >= n) break; if (A.length === n && A[i] - A[j] > km * 4) continue; const t = (T[j] - T[i]) * km * 1000 / (D[j] - D[i]); if (t > 0 && t < best) best = t; } return isFinite(best) ? best : 0; }
const limit = (p, ms) => Promise.race([p, new Promise(r => setTimeout(() => r(null), ms))]);
async function predict(a) {
  const k = a.k === 'bike' ? 'bike' : 'run', now = Date.now(), min = k === 'run' ? 3 : 10, L = past().filter(l => l.kind === k && +l.km >= min && +l.sec > 0 && l.start > now - (a.curve ? 275 : 140) * DAY && sane(k, { d: +l.km, sec: +l.sec })), OUT = k === 'run' ? RUNS : RIDES;
  const word = k === 'run' ? 'course' : 'sortie', E = L.map(l => ({ d: +l.km, sec: +l.sec, t: +l.start, id: String(l.id), whole: true })); let seen = 1;
  // les meilleurs passages de quelques sorties : les plus rapides et les plus longues
  if (!a.fast && window.ACT?.detail) { const norm = l => riegel({ d: +l.km, sec: +l.sec }, 10), N = L.filter(l => l.start > now - 140 * DAY), pick = [...new Set([...[...N].sort((x, y) => norm(x) - norm(y)).slice(0, 6), ...[...N].sort((x, y) => y.km - x.km).slice(0, 2)])]; if (a.curve) for (let i = 0; i < 9; i++) for (const l of L.filter(l => l.start <= now - i * 30 * DAY && l.start > now - (i + 1) * 30 * DAY).sort((x, y) => norm(x) - norm(y)).slice(0, 2)) if (!pick.includes(l)) pick.push(l); const D = await Promise.all(pick.map(l => limit(Promise.resolve(window.ACT.detail(l)).catch(() => null), 5000)));
    seen = pick.length ? D.filter(Boolean).length / pick.length : 1; D.forEach((d, i) => { if (!d) return; const l = pick[i], push = (km, sec) => { const e = { d: km, sec, t: +l.start, id: String(l.id) }; if (sec > 0 && sane(k, e)) E.push(e); }; if (k === 'run') for (const x of d.efforts || []) { const km = num(x.dist) / 1000; if (km >= min) push(km, num(x.sec)); } if (k === 'bike') for (const km of [10, 20, 40, 100]) push(km, segment(d.s, km)); }); }
  const at = (to, B = E) => { const W = B.filter(e => e.t <= to && e.t > to - 90 * DAY), far = Math.max(0, ...W.filter(e => e.whole).map(e => e.d)); return OUT.map(([n, d]) => { const C2 = W.filter(e => e.d >= d / (k === 'run' ? 9 : 2.6)), e = C2.reduce((m, x) => !m || riegel(x, d) < riegel(m, d) ? x : m, null); return e && { n, d, e, sec: riegel(e, d), far }; }); };
  const cur = at(now), old = at(now - 42 * DAY), last = L.at(-1), rest = last ? Math.floor((now - last.start) / DAY) : 0;
  const rows = cur.filter(Boolean).map(x => { const o = old.find(y => y?.d === x.d), g = o ? o.sec - x.sec : 0, step = x.d > 15 ? 30 : 5, ran = Math.abs(x.e.d / x.d - 1) < .03; return { n: x.n, v: hms(x.sec), sec: Math.round(x.sec), p: k === 'run' ? `${hms(x.sec / x.d)} /km` : `${fr(x.d / x.sec * 3600)} km/h`, d: Math.abs(g) >= step ? Math.round(g) : 0, ds: Math.abs(g) >= step ? `${hms(Math.abs(g))} de ${g > 0 ? 'mieux' : 'plus'} qu'il y a 6 semaines` : o ? 'Stable depuis 6 semaines' : '', far: x.far < x.d * (k === 'run' ? .4 : .5), s: ran ? `Tu l'as fait ${ago(x.e.t)}` : `D'après tes ${fr(x.e.d)} km en ${hms(x.e.sec)}, ${ago(x.e.t)}`, id: x.e.id }; });
  if (a.curve) {
    // si le détail de trop de sorties manque, la courbe se fait sur les moyennes : elle reste comparable d'un mois à l'autre
    const B = seen < .7 ? E.filter(e => e.whole) : E, W = Array.from({ length: 26 }, (_, i) => now - (25 - i) * 7 * DAY), all = W.map(t => at(t, B));
    for (const r of rows) {
      const i = OUT.findIndex(o => o[0] === r.n), d = OUT[i][1], P = W.map((t, j) => ({ t, v: all[j][i]?.sec || 0 })).filter(p => p.v), f = P.length ? r.sec / P.at(-1).v : 1; for (const p of P) p.v = Math.round(p.v * f); r.curve = P; r.proj = null; r.ps = '';
      // les vraies sorties, ramenées à cette distance ; les plus tranquilles ne disent rien du temps possible
      r.dots = L.filter(l => l.start >= (P[0]?.t || now) - 7 * DAY).map(l => ({ id: String(l.id), t: +l.start, v: Math.round(riegel({ d: +l.km, sec: +l.sec }, d)), n: `${fr(+l.km)} km en ${hms(+l.sec)}` })).filter(p => p.v < r.sec * 1.2 && +L.find(l => String(l.id) === p.id).km >= d / (k === 'run' ? 9 : 2.6)).slice(-40);
      const recent = P.slice(-9); if (recent.length < 5) { r.ps = 'Encore quelques semaines de sorties, et la projection s\'affiche.'; continue; }
      const q = rest >= 14 ? { t: now + AHEAD * DAY, v: r.sec * 1.012, lo: r.sec, hi: r.sec * 1.03 } : ahead(recent, r.sec, .008, false); r.proj = { t: q.t, v: Math.round(q.v), lo: Math.round(q.lo), hi: Math.round(q.hi) }; r.pv = hms(q.v); const g = Math.round(r.sec - q.v), small = Math.abs(g) < (d > 15 ? 20 : 4);
      r.ps = rest >= 14 ? `${rest} jours sans ${word} : sans reprendre, compte plutôt ${hms(q.v)} dans 3 semaines.` : small ? `À ce rythme, tu restes autour de ${hms(q.v)} dans 3 semaines, entre ${hms(q.lo)} et ${hms(q.hi)}.` : `À ce rythme, environ ${hms(q.v)} dans 3 semaines, entre ${hms(q.lo)} et ${hms(q.hi)}.`;
    }
  }
  const text = !rows.length ? `Fais une ${word} d'au moins ${min} km, et tes temps possibles s'affichent ici.` : `Calculé sur tes meilleurs passages des 90 derniers jours${k === 'bike' ? ', sur un parcours comme les tiens' : ''}.${rest >= 21 ? ` Ta dernière ${word} date de ${rest} jours : compte un peu plus.` : ''}`;
  return { k, rows, text, far: rows.some(r => r.far) ? `« Prudent » : tu n'as pas fait de sortie assez longue récemment. ${k === 'run' ? 'Le temps suppose' : 'La vitesse suppose'} que l'endurance suive.` : '' };
}

const API = { formeday: day, formerec: recView, formesore: sore, formelight: light, formecharge: charge, formecond: condition, formeprog: progress, formefix: fix, formestuck: stuck, formeexos: exos, formeprot: protein, formepred: predict }, W = new Set(['formesore', 'formelight', 'formefix']);
window.FORME = { call: (fn, a) => { if (!Object.hasOwn(API, fn)) throw new Error('fonction inconnue'); return API[fn](a || {}); }, writes: fn => W.has(fn), effort, lighten };
}
