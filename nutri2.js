'use strict';
/* Nutrition V3 : moteur de l'interface SwiftUI (journée, ajout, scanner, objectif, bilan, séance, recettes).
   Données de l'utilisateur, synchronisées avec son compte :
   S.eat[jour] = [{fid, g, t, m}] · S.foods = ses aliments et produits scannés · S.nset = objectif · S.nmeals = repas enregistrés · S.courses = liste de courses. */
{
const C = () => window.CARNET, S = () => C().S(), N = window.NUTRI;
const DAY = 864e5, H = 36e5;
const r0 = v => Math.round(v || 0), r1 = v => Math.round((v || 0) * 10) / 10, clamp = (v, a, b) => Math.min(b, Math.max(a, v));
const day0 = t => { const d = new Date(t); d.setHours(0, 0, 0, 0); return +d; };
const addDays = (t, n) => { const d = new Date(t); d.setDate(d.getDate() + n); return +d; };
const key = t => { const d = new Date(t); return d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0'); };
const norm = s => String(s || '').toLowerCase().replace(/œ/g, 'oe').normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/[^a-z0-9%]+/g, ' ').trim();
const nb = (v, max = 1e5) => { const x = parseFloat(String(v ?? '').replace(',', '.')); return x >= 0 && x <= max ? x : 0; };

/* ---------- aliments ---------- */
let CQ = null;
function ciqual() {
  if (CQ) return CQ; CQ = { list: [], by: new Map() }; const D = window.CIQUAL; if (!D) return CQ;
  for (const l of D.raw.split('\n')) { const a = l.split('|'), o = { id: 'c' + a[0], n: a[1], e: D.emo[+a[2]], pg: +a[3], pl: a[4], kcal: +a[5], p: +a[6], g: +a[7], su: +a[8], l: +a[9], ags: +a[10], fi: +a[11], sel: +a[12], src: 'Ciqual 2025, Anses' }; o.k = norm(o.n); CQ.list.push(o); CQ.by.set(o.id, o); }
  return CQ;
}
const BASE = N.base().map(f => ({ ...f, src: 'Valeurs moyennes', k: norm(f.n) })), BY = new Map(BASE.map(f => [f.id, f])), BYN = new Map(BASE.map(f => [f.n, f]));
const mine = () => (S().foods || []).map(f => ({ ...f, e: f.e || '⭐', k: norm(f.n + ' ' + (f.brand || '')) }));
const find = id => BY.get(id) || (S().foods || []).map(f => f.id === id ? { ...f, e: f.e || '⭐' } : null).find(Boolean) || ciqual().by.get(id) || null;
const per = (f, g) => ({ kcal: (f.kcal || 0) * g / 100, p: (f.p || 0) * g / 100, g: (f.g || 0) * g / 100, l: (f.l || 0) * g / 100 });
const out = f => ({ id: String(f.id), n: f.n, e: f.e || '🍽️', pl: String(f.pl || '1 portion'), pg: +f.pg || 100, kcal: r1(f.kcal), p: r1(f.p), g: r1(f.g), l: r1(f.l), su: r1(f.su), ags: r1(f.ags), fi: r1(f.fi), sel: r1(f.sel), src: f.code ? (f.from === 'off' ? 'Open Food Facts' : 'Ajouté par toi') : f.src || 'Ajouté par toi', mine: !!(S().foods || []).some(x => x.id === f.id), brand: String(f.brand || ''), code: String(f.code || ''), nova: +f.nova || 0, ns: String(f.ns || ''), adds: f.adds || [], poly: r1(f.poly), img: String(f.img || ''), score: score(f) });
function search(q) {
  const w = norm(q).split(' ').filter(Boolean), seen = new Set(), res = [];
  const all = [...mine().filter(f => !f.hid), ...BASE, ...(w.length ? ciqual().list : [])];
  for (const f of all) {
    if (!w.every(x => f.k.includes(x))) continue;
    if (seen.has(f.k)) continue; seen.add(f.k);
    const first = w[0] || '';
    res.push([(f.code || /^u/.test(f.id) ? 0 : BY.has(f.id) ? 10 : 40) + (f.k.startsWith(first) ? 0 : (' ' + f.k).includes(' ' + first) ? 25 : 60) + Math.min(40, f.k.length / 3) + (/\bcru/.test(f.k) && !/\bcru/.test(norm(q)) ? 12 : 0), f]);
  }
  return res.sort((a, b) => a[0] - b[0]).slice(0, 50).map(x => out(x[1]));
}

/* ---------- deux notes : l'aliment pour l'objectif, et sa qualité ---------- */
function score(f) {
  const k = +f.kcal || 0, pp = k > 0 ? clamp(f.p * 4 / k, 0, 1) : 0, light = clamp(1 - (k - 60) / 340, 0, 1), goal = cfg().goal;
  const prot = clamp(pp / .3, 0, 1), sugar = clamp(1 - (f.su || 0) / 30, 0, 1), sat = clamp(1 - (f.ags || 0) / 10, 0, 1), fib = clamp((f.fi || 0) / 8, 0, 1);
  const w = goal === 'seche' ? [[prot, 50], [light, 30], [fib, 20]] : goal === 'stable' ? [[prot, 40], [light, 20], [sugar, 20], [sat, 20]] : [[prot, 60], [sugar, 25], [sat, 15]];
  const obj = k < 5 ? 50 : r0(w.reduce((a, [v, c]) => a + v * c, 0));
  // qualité : nutrition 60 %, transformation 25 %, additifs 15 % ; ce qui manque ne compte pas
  const parts = [], NS = { a: 100, b: 80, c: 55, d: 30, e: 10 }, NV = { 1: 100, 2: 80, 3: 60, 4: 20 };
  parts.push([NS[f.ns] ?? 100 * (clamp(1 - (f.su || 0) / 25, 0, 1) * .3 + clamp(1 - (f.ags || 0) / 10, 0, 1) * .3 + clamp(1 - (f.sel || 0) / 2, 0, 1) * .25 + clamp((f.fi || 0) / 6, 0, 1) * .15), 60]);
  if (NV[f.nova]) parts.push([NV[f.nova], 25]);
  if (f.code && f.from === 'off' && f.ing) parts.push([Math.max(0, 100 - 20 * (f.adds || []).length), 15]);
  const q = r0(parts.reduce((a, [v, c]) => a + v * c, 0) / parts.reduce((a, x) => a + x[1], 0));
  return { obj: clamp(obj, 0, 100), q: clamp(q, 0, 100) };
}

/* ---------- objectif ---------- */
const GO = { prise: 'prise', stable: 'maintien', seche: 'perte' }, OG = { prise: 'prise', maintien: 'stable', perte: 'seche' };
function cfg() { const s = S(), c = s.nset || {}, goal = c.goal || OG[s.tools?.cal?.goal] || 'stable'; return { goal, rate: c.rate ?? (goal === 'prise' ? .25 : goal === 'seche' ? .4 : 0), follow: c.follow !== false, hide: !!c.hide, tdee: +c.tdee || 0, at: +c.at || 0 }; }
function needs() {
  const s = S(), b = C().body(), c = { sex: 'h', neat: 'moments', sess: 6, min: 75, int: 'moy', goal: 'maintien', meals: 3, bf: '', ...(s.tools?.cal || {}) };
  const est = window.CAL_CALC(c, b), G = cfg(), bmi = b.w / ((b.h / 100) ** 2);
  // garde-fous : pas de sèche pour les mineurs ni en dessous d'un IMC de 20
  const minor = b.age < 18, block = G.goal === 'seche' && (minor || bmi < 20) ? (minor ? 'mineur' : 'poids') : '';
  const goal = block ? 'stable' : G.goal, max = goal === 'seche' ? Math.min(.75, b.w * .007) : .5;
  const rate = goal === 'stable' ? 0 : clamp(G.rate, .1, max), delta = (goal === 'seche' ? -1 : 1) * rate * 1100;
  const tdee = G.tdee || est.tdee, floor = Math.max(est.bmr, c.sex === 'h' ? 1600 : 1300);
  const kcal = Math.max(floor, tdee + delta), lim = Math.min(b.w, 30 * (b.h / 100) ** 2);
  const p = r0(lim * (goal === 'seche' ? 2.2 : 1.8)), l = r0(lim * .9), g = Math.max(0, r0((kcal - p * 4 - l * 9) / 4));
  return { kcal: r0(kcal / 10) * 10, p, l, g, tdee: r0(tdee), bmr: r0(est.bmr), measured: !!G.tdee, rate: r1(rate * 100) / 100, max: Math.floor(max * 20) / 20, goal, asked: G.goal, block, floored: tdee + delta < floor, w: b.w, h: b.h, age: b.age, sex: c.sex };
}
const kindOf = l => l.kind === 'run' || l.kind === 'bike' ? l.kind : (l.ex?.length ? 'gym' : l.kind || 'gym');
/* séance du jour : faite, en cours ou prévue */
function training(t) {
  const s = S(), d = day0(t), done = s.log.filter(l => day0(l.start) === d).sort((a, b) => a.start - b.start), gym = done.find(l => kindOf(l) === 'gym') || done[0];
  if (gym) return { n: gym.name || 'Séance', at: gym.start, done: true, sets: (gym.ex || []).reduce((n, e) => n + (e.sets || []).filter(x => x.ok !== false).length, 0), min: r0(((gym.end || gym.start) - gym.start) / 6e4), kind: kindOf(gym) };
  if (d < day0(Date.now())) return null;
  let ps = []; try { ps = d === day0(Date.now()) ? window.VIEWS.plannedToday() : window.VIEWS.plansAll(d); } catch (_) {}
  const p = ps.find(x => x.kind === 'muscu') || ps.find(x => x.kind !== 'repos'); if (!p) return null;
  const tpl = s.program.find(x => x.id === p.sid), hour = p.hour ?? { matin: 8, midi: 12, apm: 16, soir: 18 }[p.moment];
  return { n: tpl?.name || p.name || 'Séance', at: hour != null ? d + hour * H : 0, done: false, sets: tpl ? tpl.ex.reduce((n, e) => n + (+e.sets || 0), 0) : 0, min: tpl ? r0(tpl.ex.reduce((n, e) => n + (+e.sets || 3) * (45 + (+e.rest || 60)), 0) / 60) : 0, kind: p.kind === 'muscu' ? 'gym' : p.kind, mo: p.hour == null ? p.moment || '' : '' };
}
/* glucides déplacés des jours de repos vers les jours de séance : la moyenne de la semaine ne change pas */
function targets(t) {
  const n = needs(), o = { kcal: n.kcal, p: n.p, g: n.g, l: n.l, more: 0 }; if (!cfg().follow) return o;
  const d = new Date(day0(t)), mon = addDays(+d, -((d.getDay() + 6) % 7)); let k = 0, on = false;
  for (let i = 0; i < 7; i++) { const x = addDays(mon, i), tr = !!training(x); if (tr) k++; if (tr && x === +d) on = true; }
  if (k < 1 || k > 6) return o;
  const up = Math.min(40, r0(n.g * .15)), more = on ? up : -r0(up * k / (7 - k)), cap = -r0(n.g * .3);
  o.more = Math.max(cap, more); o.g += o.more; o.kcal += o.more * 4; return o;
}

/* ---------- journée ---------- */
const MEALS = [['matin', 'Petit-déjeuner', '🥣'], ['midi', 'Déjeuner', '🍝'], ['collation', 'Collation', '🍎'], ['soir', 'Dîner', '🍲']];
const mealAt = t => { const h = new Date(t).getHours(); return h < 11 ? 'matin' : h < 15 ? 'midi' : h < 19 ? 'collation' : 'soir'; };
const rowsOf = t => ((S().eat || {})[key(t)] || []).map((e, i) => { const f = find(e.fid); if (!f) return null; const v = per(f, +e.g || 0); return { i, at: +e.t || 0, id: String(f.id), n: f.n, e: f.e || '🍽️', w: +e.g || 0, m: MEALS.some(x => x[0] === e.m) ? e.m : mealAt(e.t || t), ...v }; }).filter(Boolean);
const sum = L => L.reduce((a, r) => { for (const k of ['kcal', 'p', 'g', 'l']) a[k] += r[k]; return a; }, { kcal: 0, p: 0, g: 0, l: 0 });
const total = t => sum(rowsOf(t));
function dayView(t) {
  t = day0(t || Date.now()); const L = rowsOf(t), s = sum(L), T = targets(t), tr = training(t), now = Date.now(), today = t === day0(now);
  return { t, today, hide: cfg().hide, kcal: r0(s.kcal), p: r0(s.p), g: r0(s.g), l: r0(s.l), tk: T.kcal, tp: T.p, tg: T.g, tl: T.l, more: T.more, water: +(S().water || {})[key(t)] || 0, next: today ? mealAt(now) : 'matin',
    train: tr ? { n: String(tr.n), at: tr.at || 0, done: tr.done, sets: tr.sets, min: tr.min } : null, set: !!S().nset?.goal,
    meals: MEALS.map(([k, n, e]) => { const M = L.filter(r => r.m === k); return { k, n, e: M[0]?.e || e, kcal: r0(sum(M).kcal), p: r0(sum(M).p), rows: M.map(r => ({ i: r.i, at: r.at, id: r.id, n: r.n, e: r.e, w: r0(r.w), kcal: r0(r.kcal), p: r1(r.p) })) }; }) };
}
function add(t, m, items) {
  const s = S(), d = day0(t || Date.now()), k = key(d); s.eat ||= {}; const L = (s.eat[k] ||= []), now = Date.now(), at = d === day0(now) ? now : d + 12 * H;
  let n = 0; for (const x of items || []) { const g = r0(nb(x.g, 5000)); if (g > 0 && find(String(x.id))) L.push({ fid: String(x.id), g, t: at + n++, m: MEALS.some(y => y[0] === m) ? m : mealAt(at) }); }
  C().save(); return { n };
}
function edit(t, i, at, g) { const L = (S().eat || {})[key(t)] || [], e = L[i]; if (!e || (+e.t || 0) !== +at) return { ok: false }; if (g > 0) e.g = r0(clamp(g, 1, 5000)); else L.splice(i, 1); C().save(); return { ok: true }; }
/* ce que la personne prend d'habitude à ce repas */
const DEF = { matin: ["Flocons d'avoine", 'Skyr nature', 'Banane', 'Œuf entier cuit', 'Pain complet', 'Lait demi-écrémé'], midi: ['Riz blanc cuit', 'Blanc de poulet cuit', 'Pâtes cuites', 'Brocoli cuit', "Huile d'olive", 'Yaourt nature'], collation: ['Banane', 'Skyr nature', 'Amandes', 'Whey protéine', 'Galette de riz', 'Pomme'], soir: ['Riz blanc cuit', 'Saumon cuit', 'Œuf entier cuit', 'Haricots verts cuits', 'Skyr nature', 'Avocat'] };
function usual(t, m) {
  t = day0(t || Date.now()); const cnt = new Map(); let last = null;
  for (let i = 0; i <= 60; i++) { const d = addDays(t, -i), L = rowsOf(d).filter(r => r.m === m); if (i && !last && L.length) last = { t: d, days: i, kcal: r0(sum(L).kcal), items: L.map(r => ({ id: r.id, n: r.n, g: r0(r.w) })) };
    for (const r of L) { const c = cnt.get(r.id) || { n: 0, g: r.w }; c.n++; cnt.set(r.id, c); } }
  const list = [...cnt].filter(([id]) => !(find(id) || {}).hid).sort((a, b) => b[1].n - a[1].n).slice(0, 12).map(([id, c]) => ({ ...out(find(id)), g0: r0(c.g) }));
  for (const n of DEF[m] || DEF.midi) { if (list.length >= 8) break; const f = BYN.get(n); if (f && !list.some(x => x.id === f.id)) list.push({ ...out(f), g0: f.pg }); }
  return { list, last, saved: savedMeals(), mine: mine().filter(f => !f.hid).reverse().slice(0, 60).map(out) };
}
const savedMeals = () => (S().nmeals || []).map(m => { const it = (m.it || []).map(([id, g]) => ({ f: find(id), g })).filter(x => x.f), s = sum(it.map(x => per(x.f, x.g))); return { id: String(m.id), n: m.n, kcal: r0(s.kcal), p: r0(s.p), items: it.map(x => ({ id: String(x.f.id), n: x.f.n, g: r0(x.g) })) }; });

/* ---------- mes produits ---------- */
function saveFood(f) {
  const s = S(), code = String(f.code || '').replace(/\D/g, '').slice(0, 14), n = String(f.n || '').trim().slice(0, 80); if (!n) return { err: 'Il manque le nom.' };
  s.foods ||= []; let o = s.foods.find(x => (f.id && x.id === f.id) || (code && x.code === code));
  const v = { n, brand: String(f.brand || '').trim().slice(0, 60), pl: String(f.pl || '').trim().slice(0, 40) || '1 portion', pg: nb(f.pg, 3000) || 100, e: String(f.e || '').slice(0, 8) || '🛒' };
  for (const k of ['kcal', 'p', 'g', 'su', 'l', 'ags', 'fi', 'sel', 'poly']) v[k] = r1(nb(f[k], k === 'kcal' ? 950 : 100.5));
  if (v.p + v.g + v.l > 105) return { err: 'Protéines, glucides et lipides dépassent 100 g pour 100 g : vérifie l\'étiquette.' };
  if (code) Object.assign(v, { code, from: f.from === 'off' ? 'off' : 'moi', nova: clamp(r0(nb(f.nova, 4)), 0, 4), ns: /^[a-e]$/.test(f.ns) ? f.ns : '', adds: (Array.isArray(f.adds) ? f.adds : []).slice(0, 30).map(x => String(x).slice(0, 12)), ing: !!f.ing, img: /^https:\/\/images\.openfoodfacts\.org\//.test(f.img) ? String(f.img).slice(0, 200) : '' });
  if (o) { delete o.hid; Object.assign(o, v); } else { o = { id: (code ? 'b' + code : 'u' + Date.now().toString(36)), ...v, t: Date.now() }; s.foods.push(o); }
  C().save(); return { food: out(find(o.id)) };
}
/* retiré de sa liste, mais gardé pour que les anciens repas restent justes */
function hideFood(id) { const o = (S().foods || []).find(x => x.id === id); if (o) { o.hid = 1; C().save(); } return { ok: !!o }; }
const byCode = code => { const f = (S().foods || []).find(x => x.code && x.code.replace(/^0+/, '') === String(code).replace(/^0+/, '')); return { food: f ? out(find(f.id)) : null }; };
/* une idée simple pour remplacer un produit moyen */
const ALT = [[/barre|biscuit|gateau|cookie|snack/, [['Skyr nature', 150], ['Banane', 120]]], [/cereal|muesli|granola/, [["Flocons d'avoine", 50], ['Lait demi-écrémé', 200]]], [/pain|brioche|viennois/, [['Pain complet', 60]]], [/jambon|saucis|lardon|charcut|nugget|cordon/, [['Blanc de poulet cuit', 120]]], [/tartiner|chocolat|confiserie/, [['Chocolat noir 70 %', 20], ['Amandes', 20]]], [/yaourt|dessert|creme/, [['Skyr nature', 150], ['Fraises', 100]]], [/soda|boisson|jus/, [['Orange', 150]]]];
function alt(txt) { const a = ALT.find(x => x[0].test(norm(txt))); if (!a) return { alt: null }; const it = a[1].map(([n, g]) => ({ f: BYN.get(n), g })), s = sum(it.map(x => per(x.f, x.g))); return { alt: { n: it.map((x, i) => i ? x.f.n.toLowerCase() : x.f.n).join(' et '), e: it[0].f.e || '🥣', kcal: r0(s.kcal), p: r0(s.p), items: it.map(x => ({ id: x.f.id, n: x.f.n, g: x.g })) } }; }

/* ---------- bilan : la dépense réelle, d'après les repas et le poids ---------- */
function slope(P) { const n = P.length, mx = P.reduce((a, p) => a + p[0], 0) / n, my = P.reduce((a, p) => a + p[1], 0) / n, d = P.reduce((a, p) => a + (p[0] - mx) ** 2, 0); return d ? { b: P.reduce((a, p) => a + (p[0] - mx) * (p[1] - my), 0) / d, mx, my } : null; }
function review() {
  const end = day0(Date.now()), n = needs(), W = (S().body.weights || []).filter(w => !w.initial && +w.kg > 0 && +w.t >= addDays(end, -21)).map(w => [(+w.t - end) / DAY, +w.kg]).sort((a, b) => a[0] - b[0]);
  const days = []; for (let i = 1; i <= 14; i++) { const k = total(addDays(end, -i)).kcal; if (k >= 800) days.push(k); }
  const week = []; for (let i = 7; i >= 1; i--) { const d = addDays(end, -i); week.push({ t: d, kcal: r0(total(d).kcal) }); }
  const span = W.length ? W[W.length - 1][0] - W[0][0] : 0, avg = days.length ? days.reduce((a, b) => a + b, 0) / days.length : 0;
  const o = { from: addDays(end, -7), to: addDays(end, -1), days: days.length, needDays: 8, weights: W.length, needWeights: 4, span: r0(span), ready: false, avg: r0(avg / 10) * 10, cur: n.kcal, goal: n.goal, rate: n.rate, week, pts: W.map(p => ({ d: r1(p[0]), kg: p[1] })), line: [], delta: 0, tdee: 0, sug: 0, hide: cfg().hide, applied: cfg().at >= addDays(end, -6) };
  const s = W.length >= 3 ? slope(W) : null; if (s) { const f = x => r1((s.my + s.b * (x - s.mx)) * 100) / 100; o.line = [{ d: r1(W[0][0]), kg: f(W[0][0]) }, { d: r1(W[W.length - 1][0]), kg: f(W[W.length - 1][0]) }]; o.delta = r1(s.b * 7 * 100) / 100; }
  if (days.length < 8 || W.length < 4 || span < 9 || !s) return o;
  // ±1 % du poids par semaine au plus : au-delà, c'est surtout de l'eau
  const b = clamp(s.b, -n.w * .01 / 7, n.w * .01 / 7), est = window.CAL_CALC({ sex: 'h', neat: 'moments', sess: 6, min: 75, int: 'moy', goal: 'maintien', bf: '', ...(S().tools?.cal || {}) }, C().body()).tdee;
  const conf = clamp((days.length - 4) / 10, .4, 1) * clamp(span / 16, .6, 1), raw = avg - b * 7700, base = cfg().tdee || est, t = clamp(base + (raw - base) * conf, est * .65, est * 1.45);
  const d = (n.goal === 'seche' ? -1 : n.goal === 'prise' ? 1 : 0) * n.rate * 1100, floor = Math.max(n.bmr, n.sex === 'h' ? 1600 : 1300);
  o.ready = true; o.tdee = r0(t / 10) * 10; const want = Math.max(floor, clamp(t + d, n.kcal - 200, n.kcal + 200)); o.sug = r0(want / 50) * 50; if (Math.abs(o.sug - n.kcal) < 50) o.sug = 0; o.next = o.sug ? r0(o.sug - d) : r0(t); return o;
}
function applyReview(keep) { const r = review(); if (!r.ready) return { ok: false }; const c = S().nset = { ...cfg(), ...(S().nset || {}) }; if (!keep && r.sug) c.tdee = r.next; c.at = Date.now(); C().save(); return { ok: true }; }
function setGoal(o) {
  const s = S(), c = s.nset = { ...cfg(), ...(s.nset || {}) };
  if (GO[o.goal]) { if (o.goal !== c.goal && o.rate == null) c.rate = o.goal === 'prise' ? .25 : o.goal === 'seche' ? .4 : 0; c.goal = o.goal; s.tools ||= {}; s.tools.cal = { ...(s.tools.cal || {}), goal: GO[o.goal] }; }
  if (o.rate != null) c.rate = clamp(+o.rate || 0, 0, 1); for (const k of ['follow', 'hide']) if (o[k] != null) c[k] = !!o[k]; if (o.reset) { delete c.tdee; delete c.at; }
  C().save(); return goalView();
}
const goalView = () => { const n = needs(), c = cfg(), s = S(), o = s.nset; const alts = {}; for (const g of ['prise', 'stable', 'seche']) { s.nset = { ...c, goal: g, rate: g === c.goal ? c.rate : g === 'prise' ? .25 : g === 'seche' ? .4 : 0 }; const x = needs(); alts[g] = { kcal: x.kcal, rate: x.block ? 0 : x.rate, block: x.block }; } if (o) s.nset = o; else delete s.nset;
  const sg = n.goal === 'seche' ? -1 : n.goal === 'prise' ? 1 : 0, W = (s.body.weights || []).filter(w => !w.initial).slice(-12).map(w => ({ t: +w.t, kg: +w.kg }));
  return { ...n, follow: c.follow, hide: c.hide, alts, past: W, plan: Array.from({ length: 13 }, (_, i) => ({ t: addDays(day0(Date.now()), i * 7), kg: r1(n.w + sg * n.rate * i) })) }; };

/* ---------- autour de la séance ---------- */
const best = l => Math.max(0, ...l.map(s => (+s.kg || 0) * (1 + Math.min(12, parseInt(s.r) || 1) / 30)));
function stall() {
  const s = S(), now = Date.now(), H7 = new Map();
  for (const l of s.log) if (l.start > now - 70 * DAY) for (const e of l.ex || []) { const w = (e.sets || []).filter(x => x.ok !== false && x.t !== 'e' && +x.kg > 0); if (w.length) { if (!H7.has(e.id)) H7.set(e.id, []); H7.get(e.id).push({ t: l.start, b: best(w), kg: Math.max(...w.map(x => +x.kg)) }); } }
  const out = []; for (const [id, L] of H7) { L.sort((a, b) => a.t - b.t); const mx = Math.max(...L.map(x => x.b)), top = L.find(x => x.b >= mx * .995), since = L.filter(x => x.t > top.t); if (since.length >= 3 && L.length >= 5 && now - top.t >= 20 * DAY && L[L.length - 1].t > now - 10 * DAY) out.push({ id, L, n: since.length, weeks: Math.floor((now - top.t) / (7 * DAY)) }); }
  return out.sort((a, b) => b.n - a.n)[0] || null;
}
function around() {
  const now = Date.now(), t = day0(now), tr = training(t), T = targets(t), e = total(t), left = { kcal: r0(T.kcal - e.kcal), p: r0(T.p - e.p) }, L = rowsOf(t);
  const pre = [{ id: BYN.get('Banane').id, n: 'Banane', g: 120 }, { id: BYN.get('Galette de riz').id, n: 'Galette de riz', g: 20 }];
  const o = { hide: cfg().hide, train: tr ? { n: String(tr.n), at: tr.at || 0, done: tr.done, sets: tr.sets, min: tr.min } : null, pre, preDone: !!tr && L.some(r => tr.at && r.at < tr.at && r.at > tr.at - 3 * H), left, rec: recipes({ when: 'soir' }).list[0] || null, st: null };
  const s = stall(); if (s) {
    let d = 0, k = 0; for (let i = 1; i <= 21; i++) { const v = total(addDays(t, -i)).kcal; if (v >= 800) { k++; d += targets(addDays(t, -i)).kcal - v; } }
    const wk = []; for (let i = 6; i >= 0; i--) { const a = addDays(t, -7 * i - 6), z = addDays(t, -7 * i + 1), X = s.L.filter(x => x.t >= a && x.t < z), q = []; for (let j = 0; j < 7; j++) { const v = total(addDays(a, j)).kcal; if (v >= 800) q.push(v); } wk.push({ kg: X.length ? Math.max(...X.map(x => x.kg)) : 0, kcal: q.length ? r0(q.reduce((x, y) => x + y, 0) / q.length) : 0 }); }
    const n = C().allEx().get(s.id)?.n || ''; if (n) o.st = { n, weeks: s.weeks, kg: Math.max(...s.L.slice(-3).map(x => x.kg)), days: k, miss: k ? r0(d / k / 10) * 10 : 0, target: needs().kcal, wk };
  }
  return o;
}

/* ---------- recettes ---------- */
/* ingrédients pris dans Ciqual, avec un nom court */
const XTRA = { Feta: ['12066', '🧀'], 'Poivron rouge': ['20088', '🫑'], Aubergine: ['20300', '🍆'], Semoule: ['9683', '🍚'], Boulgour: ['9691', '🍚'], Tortilla: ['7815', '🫓'], 'Lait de coco': ['18041', '🥥'], Gnocchi: ['25510', '🥔'], Ricotta: ['19585', '🥛'], Parmesan: ['12120', '🧀'], Truite: ['27006', '🐟'], Maquereau: ['26019', '🐟'], Concombre: ['20019', '🥒'], Oignon: ['20034', '🧅'], Betterave: ['20003', '🫜'], Butternut: ['20332', '🎃'], 'Chou-fleur': ['20312', '🥦'], 'Petits suisses 0 %': ['19663', '🥛'], Poire: ['13037', '🍐'], Mangue: ['13025', '🥭'], Ananas: ['13002', '🍍'], Framboises: ['13015', '🍓'], 'Graines de chia': ['15047', '🌱'], Cacao: ['18100', '🍫'], 'Pain pita': ['7180', '🫓'], Rumsteck: ['6207', '🥩'], Tempeh: ['20917', '🌱'], Poireau: ['20327', '🥬'], Asperges: ['20299', '🌱'], 'Chou rouge': ['20014', '🥬'], 'Jambon sec': ['28812', '🥓'], 'Haricots blancs': ['20502', '🫘'], 'Boisson soja': ['18900', '🥛'] };
const ing = n => { const b = BYN.get(n); if (b) return b; const x = XTRA[n], f = x && ciqual().by.get('c' + x[0]); return f ? { ...f, n, e: x[1] } : null; };
/* ce que contient chaque ingrédient, pour respecter les préférences */
const HAS = { viande: 'Blanc de poulet cuit|Escalope de dinde cuite|Steak haché 5 % cuit|Filet mignon de porc cuit|Jambon blanc|Jambon sec|Lardons|Rumsteck', porc: 'Filet mignon de porc cuit|Jambon blanc|Jambon sec|Lardons', poisson: "Saumon cuit|Thon au naturel|Sardines à l'huile|Cabillaud cuit|Truite|Maquereau|Crevettes cuites", lait: 'Lait demi-écrémé|Yaourt nature|Skyr nature|Fromage blanc 0 %|Emmental|Comté|Mozzarella|Feta|Ricotta|Parmesan|Petits suisses 0 %|Beurre|Whey protéine', gluten: "Pâtes cuites|Pâtes complètes cuites|Pain complet|Pain de mie|Baguette|Semoule|Boulgour|Tortilla|Pain pita|Gnocchi|Flocons d'avoine|Muesli", coque: 'Amandes|Noix|Noix de cajou|Beurre de cacahuète', oeuf: 'Œuf entier cuit|Gnocchi' };
for (const k in HAS) HAS[k] = new Set(HAS[k].split('|'));
const AVOID = { vege: ['viande', 'poisson'], porc: ['porc'], poisson: ['poisson'], lait: ['lait'], gluten: ['gluten'], coque: ['coque'], oeuf: ['oeuf'] };
const prefs = () => { const p = S().nprefs || {}; return { diet: (p.diet || []).filter(x => AVOID[x]), no: p.no || [], time: +p.time || 0, cheap: !!p.cheap, fav: p.fav || [], set: !!p.set }; };
const allowed = (r, P) => { const bad = new Set(P.diet.flatMap(d => AVOID[d])); return !r.it.some(x => P.no.includes(x.n) || [...bad].some(b => HAS[b].has(x.n))) && (!P.time || r.min <= P.time); };
// nom|emoji|moment|min|étiquettes (r rapide, e pas cher, v végé)|ingrédients (nom base:g)|étapes
const REC = `Bol poulet, riz, brocoli|🍗|midi soir|20|e|Blanc de poulet cuit:150,Riz blanc cuit:200,Brocoli cuit:150,Huile d'olive:10|Fais cuire le riz et le brocoli à la vapeur.;Coupe le poulet en morceaux et fais-le dorer 6 à 8 minutes, jusqu'à ce qu'il soit cuit à cœur.;Assemble, ajoute l'huile d'olive et du citron.
Bol riz, saumon, avocat|🍣|midi soir|20||Saumon cuit:130,Riz blanc cuit:180,Avocat:70,Carotte crue:50|Fais cuire le riz.;Fais cuire le saumon 4 minutes par face.;Ajoute l'avocat et la carotte en lamelles, avec un filet de sauce soja.
Pâtes, poulet, tomate|🍝|midi soir|15|re|Pâtes cuites:220,Blanc de poulet cuit:130,Tomate:150,Huile d'olive:10,Emmental:15|Fais cuire les pâtes.;Fais dorer le poulet jusqu'à ce qu'il soit cuit à cœur, puis ajoute la tomate en dés.;Mélange avec les pâtes et parsème d'emmental.
Pâtes complètes bolognaise|🍝|midi soir|25|e|Pâtes complètes cuites:220,Steak haché 5 % cuit:125,Tomate:150,Huile d'olive:5,Emmental:15|Fais revenir la viande jusqu'à ce qu'elle soit bien cuite.;Ajoute la tomate et laisse mijoter 10 minutes.;Verse sur les pâtes.
Omelette, pommes de terre|🍳|midi soir|25|ev|Œuf entier cuit:150,Pomme de terre cuite:250,Salade verte:50,Huile d'olive:8|Fais dorer les pommes de terre déjà cuites en rondelles.;Verse les œufs battus et couvre 5 minutes.;Sers avec la salade.
Dinde, quinoa, haricots verts|🍗|midi soir|20||Escalope de dinde cuite:140,Quinoa cuit:180,Haricots verts cuits:150,Huile d'olive:10|Fais cuire le quinoa et les haricots.;Fais dorer l'escalope jusqu'à ce qu'elle soit cuite à cœur.;Assemble avec l'huile d'olive.
Cabillaud, lentilles, carottes|🐟|midi soir|20|e|Cabillaud cuit:160,Lentilles cuites:200,Carotte crue:100,Huile de colza:10|Réchauffe les lentilles avec les carottes en dés.;Fais cuire le cabillaud 10 minutes au four à 200 °C.;Ajoute l'huile de colza à froid.
Saumon, patate douce, épinards|🐟|midi soir|30||Saumon cuit:130,Patate douce cuite:220,Épinards cuits:150|Fais rôtir la patate douce en cubes 25 minutes à 200 °C.;Ajoute le saumon pour les 12 dernières minutes.;Fais tomber les épinards à la poêle.
Chili de haricots et bœuf|🌶️|midi soir|25|e|Steak haché 5 % cuit:120,Haricots rouges cuits:180,Tomate:150,Riz blanc cuit:130|Fais revenir la viande jusqu'à ce qu'elle soit bien cuite.;Ajoute haricots, tomate et épices, 15 minutes à feu doux.;Sers avec le riz.
Tofu sauté, riz complet|🌱|midi soir|20|v|Tofu nature:180,Riz complet cuit:180,Champignons de Paris:120,Huile de colza:10|Fais dorer le tofu en cubes.;Ajoute les champignons 5 minutes.;Sers sur le riz avec de la sauce soja.
Curry de pois chiches|🍛|midi soir|20|ev|Pois chiches cuits:200,Épinards cuits:150,Tomate:120,Riz blanc cuit:150,Huile d'olive:8|Chauffe l'huile avec du curry.;Ajoute tomate et pois chiches 10 minutes, puis les épinards.;Sers avec le riz.
Dahl de lentilles|🍛|midi soir|30|ev|Lentilles cuites:250,Riz blanc cuit:150,Carotte crue:80,Yaourt nature:60|Fais mijoter les lentilles avec la carotte et du curry.;Sers avec le riz.;Ajoute le yaourt au dernier moment.
Salade de thon, pommes de terre|🥔|midi soir|15|re|Thon au naturel:120,Pomme de terre cuite:250,Tomate:150,Huile d'olive:10|Coupe pommes de terre et tomates.;Émiette le thon égoutté.;Assaisonne avec huile d'olive et moutarde.
Wrap au poulet|🌯|midi soir|10|r|Blanc de poulet cuit:120,Pain complet:80,Avocat:50,Salade verte:40,Tomate:60|Écrase l'avocat sur le pain ou une galette.;Ajoute le poulet cuit, la salade et la tomate.;Roule ou referme.
Croque jambon, œuf|🥪|midi soir|12|re|Pain complet:80,Jambon blanc:90,Emmental:30,Œuf entier cuit:50,Salade verte:50|Monte le croque avec jambon et emmental.;Fais-le dorer 4 minutes par face.;Pose l'œuf cuit dessus et sers avec la salade.
Crevettes, nouilles, petits pois|🍜|midi soir|15|r|Crevettes cuites:150,Pâtes cuites:200,Petits pois cuits:100,Huile de colza:10|Fais cuire les nouilles.;Fais sauter les petits pois puis les crevettes 3 minutes.;Mélange avec sauce soja et citron vert.
Filet mignon, purée, haricots|🥔|midi soir|35||Filet mignon de porc cuit:140,Pomme de terre cuite:250,Haricots verts cuits:150,Lait demi-écrémé:50|Fais cuire le filet mignon jusqu'à ce qu'il soit cuit à cœur.;Écrase les pommes de terre avec le lait.;Sers avec les haricots.
Salade quinoa, pois chiches, feta|🥗|midi soir|15|rv|Quinoa cuit:180,Pois chiches cuits:120,Tomate:120,Mozzarella:60,Huile d'olive:8|Mélange quinoa et pois chiches froids.;Ajoute tomate et fromage en dés.;Assaisonne avec huile d'olive et citron.
Sardines, pain grillé, tomate|🐟|midi soir|8|re|Sardines à l'huile:85,Pain complet:90,Tomate:150,Salade verte:50|Grille le pain.;Pose la tomate puis les sardines.;Ajoute la salade à côté.
Burger maison|🍔|midi soir|20||Steak haché 5 % cuit:125,Pain complet:80,Emmental:20,Tomate:60,Salade verte:30,Pomme de terre cuite:150|Fais cuire le steak à cœur.;Fais fondre l'emmental dessus.;Monte le burger, avec les pommes de terre dorées au four.
Soupe de lentilles, œufs|🍲|soir|20|ev|Lentilles cuites:250,Carotte crue:100,Œuf entier cuit:100,Pain complet:40|Fais chauffer lentilles et carottes dans un bouillon.;Mixe une partie de la soupe.;Ajoute les œufs durs et le pain.
Poêlée courgettes, poulet, riz|🍚|midi soir|20|e|Blanc de poulet cuit:140,Courgette cuite:200,Riz blanc cuit:180,Huile d'olive:10|Fais dorer le poulet jusqu'à ce qu'il soit cuit à cœur.;Ajoute les courgettes 8 minutes.;Sers sur le riz.
Porridge protéiné|🥣|matin|8|rev|Flocons d'avoine:60,Lait demi-écrémé:250,Whey protéine:20,Banane:120|Fais chauffer avoine et lait 5 minutes en remuant.;Hors du feu, ajoute la whey.;Pose la banane en rondelles.
Porridge banane, cacahuète|🥣|matin|8|rev|Flocons d'avoine:60,Lait demi-écrémé:250,Banane:120,Beurre de cacahuète:20|Fais chauffer avoine et lait 5 minutes.;Ajoute le beurre de cacahuète.;Pose la banane.
Omelette et pain complet|🍳|matin|10|rev|Œuf entier cuit:150,Pain complet:60,Comté:20,Tomate:60|Bats les œufs et fais-les cuire 4 minutes.;Ajoute le comté.;Sers avec le pain et la tomate.
Tartines avocat, œufs|🥑|matin|10|rv|Pain complet:80,Avocat:70,Œuf entier cuit:100|Grille le pain.;Écrase l'avocat avec du citron.;Pose les œufs.
Overnight oats aux fruits|🫐|matin|5|rv|Flocons d'avoine:60,Skyr nature:150,Lait demi-écrémé:120,Myrtilles:80|Mélange tout dans un bocal la veille.;Laisse une nuit au frais.;Ajoute les fruits le matin.
Pancakes avoine, banane|🥞|matin collation|15|ev|Flocons d'avoine:60,Banane:120,Œuf entier cuit:100|Mixe avoine, banane et œufs.;Fais cuire des petits tas 2 minutes par face.
Skyr, avoine, fruits|🥣|matin collation|3|rv|Skyr nature:200,Flocons d'avoine:40,Fraises:120,Miel:10|Verse le skyr dans un bol.;Ajoute avoine, fruits et miel.
Shake de récup|🥤|collation|3|rv|Whey protéine:30,Lait demi-écrémé:300,Banane:120|Mets tout dans un shaker ou un blender.;Bois frais.
Shake sans whey|🥤|collation|5|rev|Lait demi-écrémé:300,Skyr nature:150,Banane:120,Flocons d'avoine:30|Mixe le tout une minute.
Fromage blanc, amandes, miel|🍯|collation|2|rv|Fromage blanc 0 %:200,Amandes:20,Miel:10|Mélange dans un bol.
Pain, jambon, fromage|🥪|collation|4|re|Pain complet:60,Jambon blanc:60,Emmental:20|Monte le sandwich.
Galettes de riz, cacahuète, banane|🍌|collation|3|rev|Galette de riz:30,Beurre de cacahuète:20,Banane:120|Tartine les galettes.;Ajoute la banane en rondelles.
Pomme et noix|🍎|collation|1|rv|Pomme:150,Noix:30|Rien à préparer.
Houmous, carottes, pain|🥕|collation|3|rev|Houmous:50,Carotte crue:120,Pain complet:40|Coupe les carottes en bâtonnets et trempe-les.
Poke saumon, mangue, avocat|🥗|midi soir|15||Saumon cuit:120,Riz blanc cuit:180,Mangue:80,Avocat:60,Concombre:60|Fais cuire le riz et laisse-le tiédir.;Coupe la mangue, l'avocat et le concombre en dés.;Assemble avec le saumon et un filet de sauce soja.
Fajitas de poulet|🌮|midi soir|20|e|Tortilla:80,Blanc de poulet cuit:140,Poivron rouge:100,Oignon:40,Avocat:40|Fais sauter le poivron et l'oignon 6 minutes.;Ajoute le poulet en lanières avec du paprika, jusqu'à ce qu'il soit cuit à cœur.;Garnis les tortillas.
Couscous poulet, légumes|🍲|midi soir|30|e|Semoule:180,Blanc de poulet cuit:130,Carotte crue:80,Courgette cuite:100,Pois chiches cuits:80|Fais mijoter les légumes 20 minutes dans un bouillon épicé.;Ajoute le poulet déjà cuit et les pois chiches.;Sers sur la semoule.
Taboulé, feta, pois chiches|🥗|midi soir|15|e|Semoule:170,Pois chiches cuits:120,Tomate:120,Concombre:100,Feta:40|Gonfle la semoule et laisse-la refroidir.;Ajoute les légumes en petits dés, du citron et de la menthe.;Émiette la feta.
Boulgour, dinde, poivron|🍚|midi soir|20|e|Boulgour:190,Escalope de dinde cuite:140,Poivron rouge:120,Huile d'olive:8|Fais cuire le boulgour.;Fais dorer la dinde en lanières jusqu'à ce qu'elle soit cuite à cœur.;Ajoute le poivron et mélange.
Gnocchi, épinards, ricotta|🥔|midi soir|12|e|Gnocchi:250,Épinards cuits:150,Ricotta:80,Parmesan:15|Fais dorer les gnocchi à la poêle.;Ajoute les épinards et la ricotta.;Termine avec le parmesan.
Rumsteck, patates douces|🥩|midi soir|30||Rumsteck:150,Patate douce cuite:250,Haricots verts cuits:150,Huile d'olive:8|Fais rôtir les patates douces 25 minutes à 200 °C.;Saisis la viande selon ton goût.;Sers avec les haricots.
Bœuf sauté, brocoli, riz|🥩|midi soir|20||Rumsteck:140,Brocoli cuit:180,Riz blanc cuit:190,Huile de colza:8|Fais sauter la viande en lanières à feu vif.;Ajoute le brocoli et un peu de sauce soja.;Sers sur le riz.
Curry de poulet coco|🍛|midi soir|25||Blanc de poulet cuit:140,Riz blanc cuit:180,Lait de coco:70,Poivron rouge:80,Oignon:30|Fais revenir l'oignon avec du curry.;Ajoute le poulet, le poivron et le lait de coco, 15 minutes.;Vérifie que le poulet est cuit à cœur et sers avec le riz.
Curry de légumes coco|🍛|midi soir|25|e|Pois chiches cuits:160,Chou-fleur:150,Lait de coco:70,Riz blanc cuit:150,Épinards cuits:80|Chauffe le lait de coco avec du curry.;Ajoute chou-fleur et pois chiches 12 minutes.;Ajoute les épinards et sers avec le riz.
Truite, asperges, pommes de terre|🐟|midi soir|25||Truite:140,Asperges:150,Pomme de terre cuite:230,Huile d'olive:8|Fais cuire la truite 12 minutes au four à 200 °C.;Fais griller les asperges.;Sers avec les pommes de terre et du citron.
Maquereau, betterave, lentilles|🐟|midi soir|12|e|Maquereau:110,Betterave:120,Lentilles cuites:200|Coupe la betterave en dés.;Mélange-la aux lentilles avec un peu de moutarde.;Pose le maquereau dessus.
Pâtes au thon, tomate|🍝|midi soir|12|e|Pâtes cuites:230,Thon au naturel:120,Tomate:150,Huile d'olive:8|Fais cuire les pâtes.;Chauffe la tomate avec de l'ail 5 minutes.;Ajoute le thon égoutté et mélange.
Pâtes saumon, épinards|🍝|midi soir|15||Pâtes cuites:210,Saumon cuit:110,Épinards cuits:120,Ricotta:40|Fais cuire les pâtes.;Fais tomber les épinards avec la ricotta.;Ajoute le saumon émietté.
Pâtes au pesto de brocoli|🍝|midi soir|15|e|Pâtes complètes cuites:220,Brocoli cuit:150,Parmesan:25,Noix:12,Huile d'olive:8|Mixe la moitié du brocoli avec parmesan, noix et huile.;Mélange aux pâtes.;Ajoute le reste du brocoli.
Pâtes crevettes, courgette|🍤|midi soir|15||Pâtes cuites:210,Crevettes cuites:140,Courgette cuite:150,Huile d'olive:10|Fais cuire les pâtes.;Fais dorer la courgette, puis ajoute les crevettes 3 minutes.;Mélange avec du citron.
Carbonara légère|🍝|midi soir|15|e|Pâtes cuites:220,Œuf entier cuit:80,Lardons:35,Parmesan:20|Fais dorer les lardons.;Mélange œufs et parmesan hors du feu.;Ajoute les pâtes chaudes et remue vite.
Riz sauté aux œufs|🍳|midi soir|12|e|Riz blanc cuit:220,Œuf entier cuit:120,Petits pois cuits:80,Carotte crue:50,Huile de colza:8|Brouille les œufs et réserve-les.;Fais sauter le riz avec les légumes.;Remets les œufs, avec de la sauce soja.
Tempeh laqué, riz, chou rouge|🌱|midi soir|15||Tempeh:140,Riz complet cuit:180,Chou rouge:80,Huile de colza:6|Fais dorer le tempeh en tranches.;Ajoute sauce soja et un peu de miel.;Sers avec le riz et le chou râpé.
Bowl tofu, patate douce|🥗|midi soir|30|e|Tofu nature:150,Patate douce cuite:200,Brocoli cuit:120,Avocat:50|Fais rôtir patate douce et tofu en cubes 25 minutes.;Cuis le brocoli à la vapeur.;Assemble avec l'avocat.
Buddha bowl quinoa|🥗|midi soir|20||Quinoa cuit:180,Pois chiches cuits:130,Betterave:80,Avocat:60,Carotte crue:60|Fais griller les pois chiches avec du paprika.;Râpe la carotte, coupe la betterave.;Assemble sur le quinoa.
Chili végétarien|🌶️|midi soir|25|e|Haricots rouges cuits:220,Riz blanc cuit:150,Poivron rouge:100,Maïs doux:70,Tomate:120|Fais revenir le poivron.;Ajoute tomate, haricots, maïs et épices 15 minutes.;Sers avec le riz.
Burrito bowl au bœuf|🌯|midi soir|20|e|Steak haché 5 % cuit:120,Riz blanc cuit:170,Haricots rouges cuits:100,Maïs doux:50,Avocat:50,Tomate:80|Fais bien cuire la viande avec du cumin.;Réchauffe haricots et maïs.;Assemble sur le riz.
Pita poulet, crudités|🥙|midi soir|10||Pain pita:90,Blanc de poulet cuit:130,Tomate:70,Concombre:60,Yaourt nature:50|Mélange le yaourt avec du citron et de l'ail.;Garnis la pita de poulet cuit et de crudités.;Ajoute la sauce.
Pita falafel maison|🥙|midi soir|25|e|Pain pita:90,Pois chiches cuits:150,Chou rouge:60,Tomate:60,Yaourt nature:60|Mixe les pois chiches avec ail et cumin, forme des boules.;Fais-les dorer à la poêle.;Garnis la pita.
Wrap thon, maïs|🌯|midi soir|8|e|Tortilla:80,Thon au naturel:110,Maïs doux:50,Salade verte:40,Fromage blanc 0 %:40|Mélange thon, maïs et fromage blanc.;Étale sur la tortilla avec la salade.;Roule bien serré.
Salade César légère|🥗|midi soir|12||Blanc de poulet cuit:140,Salade verte:120,Pain complet:50,Parmesan:20,Œuf entier cuit:50,Huile d'olive:8|Fais griller le pain en croûtons.;Coupe le poulet cuit et l'œuf dur.;Mélange avec la salade et le parmesan.
Salade niçoise|🥗|midi soir|15|e|Thon au naturel:110,Œuf entier cuit:100,Pomme de terre cuite:180,Haricots verts cuits:120,Tomate:100,Huile d'olive:8|Coupe tout en morceaux.;Dispose thon et œufs durs dessus.;Assaisonne avec huile d'olive et vinaigre.
Salade de lentilles, feta|🥗|midi soir|10|e|Lentilles cuites:240,Feta:45,Betterave:80,Oignon:20,Huile d'olive:6|Mélange les lentilles avec l'oignon émincé.;Ajoute la betterave en dés.;Émiette la feta.
Parmentier de dinde|🥔|midi soir|35|e|Escalope de dinde cuite:140,Pomme de terre cuite:280,Carotte crue:70,Lait demi-écrémé:50,Emmental:15|Hache la dinde bien cuite avec la carotte.;Recouvre de purée et d'emmental.;Gratine 15 minutes au four.
Gratin de chou-fleur, jambon|🧀|midi soir|30|e|Chou-fleur:280,Jambon blanc:90,Pomme de terre cuite:150,Emmental:35,Lait demi-écrémé:80|Dispose chou-fleur, pommes de terre et jambon.;Verse le lait et ajoute l'emmental.;Gratine 20 minutes à 200 °C.
Aubergine farcie au bœuf|🍆|midi soir|40||Aubergine:250,Steak haché 5 % cuit:120,Tomate:100,Semoule:130,Feta:20|Fais rôtir les demi-aubergines 25 minutes.;Garnis de viande bien cuite et de tomate.;Repasse 10 minutes au four, sers avec la semoule.
Omelette poireau, feta|🍳|soir|15|e|Œuf entier cuit:150,Poireau:150,Feta:30,Pain complet:60|Fais fondre le poireau 8 minutes.;Verse les œufs battus et le fromage.;Sers avec le pain.
Shakshuka|🍳|matin midi soir|20|e|Œuf entier cuit:150,Tomate:250,Poivron rouge:100,Pain complet:70,Huile d'olive:6|Fais mijoter tomate et poivron 10 minutes avec du cumin.;Casse les œufs dedans et couvre 6 minutes.;Sers avec le pain.
Velouté butternut, haricots blancs|🍲|soir|25|e|Butternut:300,Haricots blancs:180,Pain complet:50,Parmesan:15|Fais cuire la courge dans un bouillon.;Mixe avec les haricots.;Sers avec le pain et le parmesan.
Soupe poulet, nouilles|🍜|soir|20|e|Blanc de poulet cuit:130,Pâtes cuites:180,Carotte crue:70,Champignons de Paris:70|Porte un bouillon à ébullition avec carotte et champignons.;Ajoute les nouilles.;Termine avec le poulet cuit.
Pizza pita express|🍕|midi soir|12|e|Pain pita:100,Tomate:80,Mozzarella:60,Jambon blanc:45,Champignons de Paris:40|Étale la tomate sur les pitas.;Ajoute jambon, champignons et mozzarella.;Passe 8 minutes au four à 220 °C.
Quesadilla haricots, fromage|🫓|midi soir|10|e|Tortilla:80,Haricots rouges cuits:130,Emmental:35,Poivron rouge:50|Écrase les haricots sur une tortilla.;Ajoute fromage et poivron, referme.;Dore 3 minutes par face.
Porridge cacao, poire|🥣|matin|8|e|Flocons d'avoine:60,Lait demi-écrémé:250,Cacao:8,Poire:120,Amandes:10|Fais chauffer avoine, lait et cacao 5 minutes.;Ajoute la poire en lamelles et les amandes.
Porridge pomme, cannelle, noix|🥣|matin|8|e|Flocons d'avoine:60,Lait demi-écrémé:250,Pomme:120,Noix:12|Fais chauffer avoine et lait avec de la cannelle.;Ajoute la pomme en dés et les noix.
Chia pudding mangue|🥭|matin collation|5||Graines de chia:25,Lait demi-écrémé:200,Skyr nature:100,Mangue:100|Mélange chia, lait et skyr.;Laisse une nuit au frais.;Ajoute la mangue.
Smoothie bowl framboise|🍓|matin collation|5||Skyr nature:180,Framboises:120,Banane:80,Muesli:35|Mixe skyr, framboises et banane.;Verse dans un bol et ajoute le muesli.
Tartines ricotta, fraises|🍓|matin|5||Pain complet:80,Ricotta:70,Fraises:100,Miel:8|Grille le pain.;Étale la ricotta.;Ajoute fraises et miel.
Tartines jambon, œuf|🥪|matin|8|e|Pain complet:80,Jambon blanc:60,Œuf entier cuit:100|Grille le pain.;Pose le jambon puis les œufs.
Tartines cacahuète, banane|🍌|matin collation|4|e|Pain complet:80,Beurre de cacahuète:25,Banane:120|Grille le pain.;Étale le beurre de cacahuète.;Ajoute la banane en rondelles.
Muesli, fromage blanc, poire|🥣|matin|3|e|Muesli:60,Fromage blanc 0 %:200,Poire:120|Verse le fromage blanc dans un bol.;Ajoute muesli et poire.
Petit-déj sans lactose|🥣|matin|8|e|Flocons d'avoine:60,Boisson soja:250,Banane:120,Beurre de cacahuète:15|Fais chauffer avoine et boisson soja 5 minutes.;Ajoute banane et beurre de cacahuète.
Petits suisses, framboises|🍓|collation|2|e|Petits suisses 0 %:180,Framboises:100,Miel:8|Mélange dans un bol.
Skyr ananas, coco|🍍|collation|3||Skyr nature:200,Ananas:120,Lait de coco:15|Verse le skyr.;Ajoute l'ananas et le lait de coco.
Shake cacao, avoine|🥤|collation|4|e|Lait demi-écrémé:300,Whey protéine:25,Flocons d'avoine:30,Cacao:6|Mixe le tout une minute.
Smoothie soja, mangue|🥭|collation|4||Boisson soja:300,Mangue:120,Flocons d'avoine:30|Mixe le tout une minute.
Wrap jambon sec, ricotta|🌯|collation|4||Tortilla:60,Jambon sec:35,Ricotta:40|Étale la ricotta.;Ajoute le jambon et roule.
Œufs durs, tomates|🥚|collation|10|e|Œuf entier cuit:100,Tomate:120|Fais cuire les œufs 10 minutes.;Sers avec les tomates.
Pois chiches grillés|🫘|collation|15|e|Pois chiches cuits:120,Huile d'olive:4|Fais griller les pois chiches 12 minutes avec du paprika.
Riz, dinde, champignons|🍚|midi soir|20|e|Escalope de dinde cuite:140,Riz complet cuit:200,Champignons de Paris:150,Yaourt nature:60,Huile d'olive:8|Fais cuire le riz.;Fais dorer la dinde en morceaux jusqu'à ce qu'elle soit cuite à cœur.;Ajoute les champignons 5 minutes, puis le yaourt hors du feu.
Bol méditerranéen au poulet|🥙|midi soir|15|e|Blanc de poulet cuit:130,Boulgour:170,Concombre:80,Tomate:100,Feta:35,Huile d'olive:6|Fais cuire le boulgour et laisse-le tiédir.;Coupe les légumes et le poulet déjà cuit en dés.;Assemble avec la feta et du citron.
Bol crevettes, mangue, riz|🍤|midi soir|15||Crevettes cuites:140,Riz blanc cuit:200,Mangue:90,Concombre:70,Avocat:50|Fais cuire le riz et laisse-le tiédir.;Coupe la mangue, le concombre et l'avocat.;Assemble avec les crevettes et du citron vert.
Bol thon, riz, maïs|🐟|midi soir|10|e|Thon au naturel:130,Riz blanc cuit:200,Maïs doux:70,Tomate:100,Huile d'olive:10|Égoutte le thon et le maïs.;Coupe la tomate en dés.;Mélange avec le riz et l'huile d'olive.
Bol steak haché, riz, carotte|🥩|midi soir|20|e|Steak haché 5 % cuit:125,Riz blanc cuit:200,Carotte crue:80,Petits pois cuits:80,Huile d'olive:5|Fais cuire le riz et les petits pois.;Fais revenir la viande jusqu'à ce qu'elle soit bien cuite.;Ajoute la carotte râpée et un peu de sauce soja.
Bol végé pois chiches, avocat|🥑|midi soir|15|e|Pois chiches cuits:150,Quinoa cuit:150,Avocat:60,Tomate:100,Maïs doux:50,Salade verte:40|Fais cuire le quinoa.;Rince les pois chiches et coupe les légumes.;Assemble avec du citron et du cumin.
Bol porc, riz, ananas|🍍|midi soir|25|e|Filet mignon de porc cuit:130,Riz blanc cuit:190,Ananas:90,Poivron rouge:90,Oignon:40|Fais dorer le porc en cubes jusqu'à ce qu'il soit cuit à cœur.;Ajoute le poivron, l'oignon et l'ananas 6 minutes.;Sers sur le riz.
Bol truite, quinoa, betterave|🐟|midi soir|15||Truite:120,Quinoa cuit:170,Betterave:100,Concombre:70,Yaourt nature:50|Fais cuire la truite 4 minutes par face.;Fais cuire le quinoa.;Assemble avec les légumes et une sauce au yaourt.
Bol lentilles, œufs, avocat|🥚|midi soir|15|ev|Lentilles cuites:200,Œuf entier cuit:100,Avocat:50,Tomate:100,Carotte crue:60|Fais cuire les œufs 9 minutes à l'eau bouillante.;Mélange les lentilles et les légumes.;Ajoute les œufs coupés en deux et l'avocat.
Bol falafel, taboulé|🧆|midi soir|25|e|Pois chiches cuits:150,Semoule:130,Tomate:100,Concombre:80,Yaourt nature:60,Huile d'olive:8|Mixe les pois chiches avec de l'ail et du persil, forme des boulettes.;Fais-les dorer à la poêle avec l'huile.;Sers sur la semoule avec les légumes et le yaourt.
Bol nordique au maquereau|🐟|midi soir|15|e|Maquereau:100,Pomme de terre cuite:220,Betterave:80,Concombre:60,Yaourt nature:60|Coupe les pommes de terre déjà cuites.;Ajoute la betterave et le concombre.;Termine avec le maquereau et le yaourt à l'aneth.
Bol patate douce, haricots rouges|🍠|midi soir|25|e|Patate douce cuite:220,Haricots rouges cuits:140,Maïs doux:60,Avocat:50,Yaourt nature:50|Rôtis la patate douce en dés 20 minutes à 200 °C.;Réchauffe les haricots avec du paprika.;Assemble avec le maïs, l'avocat et le yaourt.
Pâtes, crevettes, tomate|🍤|midi soir|15|e|Pâtes cuites:220,Crevettes cuites:140,Tomate:150,Huile d'olive:10|Fais cuire les pâtes.;Fais revenir la tomate avec de l'ail 5 minutes.;Ajoute les crevettes 2 minutes et mélange.
Pâtes, ricotta, épinards|🍝|midi soir|15|ev|Pâtes complètes cuites:230,Ricotta:90,Épinards cuits:150,Parmesan:15|Fais cuire les pâtes.;Fais fondre les épinards avec de l'ail.;Mélange avec la ricotta et le parmesan.
Pâtes, lentilles, tomate|🍝|midi soir|20|ev|Pâtes cuites:180,Lentilles cuites:140,Tomate:150,Oignon:50,Huile d'olive:8|Fais revenir l'oignon puis la tomate.;Ajoute les lentilles et laisse mijoter 10 minutes.;Verse sur les pâtes.
Pâtes, dinde, champignons|🍝|midi soir|20|e|Pâtes cuites:210,Escalope de dinde cuite:130,Champignons de Paris:120,Ricotta:50|Fais cuire les pâtes.;Fais dorer la dinde en lanières jusqu'à ce qu'elle soit cuite à cœur, puis les champignons.;Lie avec la ricotta.
Pâtes, poulet, brocoli|🍝|midi soir|20|e|Pâtes complètes cuites:210,Blanc de poulet cuit:130,Brocoli cuit:150,Parmesan:12,Huile d'olive:8|Fais cuire les pâtes et ajoute le brocoli les 4 dernières minutes.;Fais dorer le poulet jusqu'à ce qu'il soit cuit à cœur.;Mélange avec le parmesan.
Pâtes, sardines, tomate|🍝|midi soir|15|e|Pâtes cuites:220,Sardines à l'huile:80,Tomate:150,Oignon:40|Fais revenir l'oignon et la tomate.;Ajoute les sardines écrasées à la fourchette.;Mélange avec les pâtes et du persil.
Pâtes froides, mozzarella, tomate|🍝|midi soir|12|ev|Pâtes cuites:220,Mozzarella:70,Tomate:150,Salade verte:40,Huile d'olive:8|Fais cuire les pâtes et passe-les sous l'eau froide.;Coupe la mozzarella et la tomate.;Mélange avec du basilic et l'huile d'olive.
Pâtes, petits pois, jambon|🍝|midi soir|12|e|Pâtes cuites:220,Jambon blanc:80,Petits pois cuits:120,Ricotta:50|Fais cuire les pâtes avec les petits pois.;Coupe le jambon en lanières.;Mélange avec la ricotta et du poivre.
Pâtes, chou-fleur, noix|🍝|midi soir|20|ev|Pâtes complètes cuites:210,Chou-fleur:180,Noix:15,Parmesan:20,Huile d'olive:8|Fais dorer le chou-fleur à la poêle 10 minutes.;Fais cuire les pâtes.;Mélange avec les noix et le parmesan.
Gnocchi, poulet, tomate|🥔|midi soir|15|e|Gnocchi:230,Blanc de poulet cuit:120,Tomate:150,Mozzarella:30|Fais dorer les gnocchi à la poêle.;Ajoute le poulet déjà cuit et la tomate.;Termine avec la mozzarella.
Riz sauté aux crevettes|🍤|midi soir|15||Crevettes cuites:140,Riz blanc cuit:200,Petits pois cuits:70,Œuf entier cuit:50,Huile de colza:8|Brouille l'œuf à la poêle et réserve.;Fais sauter le riz froid et les petits pois.;Ajoute les crevettes, l'œuf et de la sauce soja.
Riz cantonais au jambon|🍚|midi soir|15|e|Riz blanc cuit:210,Jambon blanc:80,Œuf entier cuit:100,Petits pois cuits:80,Huile de colza:6|Fais une omelette fine et coupe-la en lanières.;Fais sauter le riz avec les petits pois.;Ajoute le jambon et l'omelette.
Risotto aux champignons|🍚|midi soir|30|ev|Riz blanc cuit:230,Champignons de Paris:180,Parmesan:25,Oignon:40,Huile d'olive:8|Fais revenir l'oignon et les champignons.;Ajoute le riz et du bouillon petit à petit.;Hors du feu, ajoute le parmesan.
Risotto crevettes, asperges|🍤|midi soir|30||Riz blanc cuit:220,Crevettes cuites:130,Asperges:130,Parmesan:15,Huile d'olive:6|Fais cuire le riz dans du bouillon ajouté petit à petit.;Ajoute les asperges à mi-cuisson.;Termine avec les crevettes et le parmesan.
Riz, haricots rouges, poulet|🍛|midi soir|20|e|Riz blanc cuit:180,Haricots rouges cuits:120,Blanc de poulet cuit:120,Poivron rouge:80,Huile d'olive:6|Fais dorer le poulet jusqu'à ce qu'il soit cuit à cœur.;Ajoute le poivron et les haricots avec du paprika.;Sers avec le riz.
Riz complet, tofu, brocoli|🥦|midi soir|20|ev|Riz complet cuit:190,Tofu nature:160,Brocoli cuit:180,Huile de colza:8|Fais dorer le tofu en cubes 8 minutes.;Fais cuire le brocoli à la vapeur.;Assemble avec le riz et de la sauce soja.
Quinoa, saumon, asperges|🐟|midi soir|20||Saumon cuit:120,Quinoa cuit:180,Asperges:150,Huile d'olive:5|Fais cuire le quinoa.;Fais griller les asperges 6 minutes.;Fais cuire le saumon 4 minutes par face et assemble.
Quinoa, bœuf, poivron|🥩|midi soir|20||Rumsteck:130,Quinoa cuit:190,Poivron rouge:120,Oignon:40,Huile d'olive:6|Fais cuire le quinoa.;Fais sauter le poivron et l'oignon.;Saisis la viande en lanières et mélange.
Boulgour, saumon, épinards|🐟|midi soir|20||Saumon cuit:120,Boulgour:180,Épinards cuits:150,Yaourt nature:50|Fais cuire le boulgour.;Fais fondre les épinards.;Fais cuire le saumon et sers avec le yaourt citronné.
Boulgour aux légumes rôtis|🍆|midi soir|35|e|Boulgour:190,Aubergine:150,Poivron rouge:100,Pois chiches cuits:100,Feta:35,Huile d'olive:10|Rôtis l'aubergine et le poivron 25 minutes à 200 °C.;Fais cuire le boulgour.;Mélange avec les pois chiches et la feta.
Semoule, cabillaud, légumes|🐟|midi soir|20|e|Cabillaud cuit:160,Semoule:180,Courgette cuite:150,Carotte crue:60,Huile d'olive:10|Fais mijoter la courgette et la carotte 12 minutes.;Pose le poisson dessus et couvre 8 minutes.;Sers sur la semoule.
Couscous végétarien|🍲|midi soir|30|e|Semoule:180,Pois chiches cuits:150,Courgette cuite:120,Carotte crue:80,Butternut:80,Huile d'olive:8|Fais mijoter les légumes 20 minutes dans un bouillon épicé.;Ajoute les pois chiches.;Sers sur la semoule.
Tajine de poulet, carottes|🍲|midi soir|40|e|Blanc de poulet cuit:140,Semoule:150,Carotte crue:120,Oignon:60,Pois chiches cuits:60,Huile d'olive:8|Fais dorer le poulet et l'oignon.;Ajoute les carottes, des épices douces et un verre d'eau.;Laisse mijoter 30 minutes et sers avec la semoule.
Steak haché, pommes de terre, haricots|🥩|midi soir|25|e|Steak haché 5 % cuit:130,Pomme de terre cuite:260,Haricots verts cuits:180,Huile d'olive:10|Fais dorer les pommes de terre déjà cuites.;Fais cuire les haricots.;Fais cuire le steak haché à cœur.
Poulet rôti, patate douce, salade|🍗|midi soir|30|e|Blanc de poulet cuit:150,Patate douce cuite:260,Salade verte:50,Huile d'olive:12|Rôtis la patate douce 25 minutes à 200 °C.;Fais rôtir le poulet à côté jusqu'à ce qu'il soit cuit à cœur.;Sers avec la salade.
Dinde, purée de butternut|🍗|midi soir|30|e|Escalope de dinde cuite:150,Butternut:250,Pomme de terre cuite:120,Huile d'olive:10|Fais cuire la butternut 20 minutes et écrase-la avec la pomme de terre.;Fais dorer l'escalope jusqu'à ce qu'elle soit cuite à cœur.;Assaisonne de muscade.
Saumon, purée de brocoli|🐟|midi soir|25||Saumon cuit:130,Brocoli cuit:200,Pomme de terre cuite:180,Yaourt nature:40|Fais cuire le brocoli et la pomme de terre.;Écrase-les avec le yaourt.;Fais cuire le saumon 4 minutes par face.
Cabillaud, riz, tomate|🐟|midi soir|20|e|Cabillaud cuit:170,Riz blanc cuit:200,Tomate:150,Huile d'olive:12|Fais mijoter la tomate avec de l'ail 8 minutes.;Pose le poisson dedans et couvre 8 minutes.;Sers avec le riz.
Cabillaud, purée de carottes|🐟|midi soir|25|e|Cabillaud cuit:170,Carotte crue:200,Pomme de terre cuite:200,Beurre:12|Fais cuire les carottes 20 minutes.;Écrase-les avec les pommes de terre et le beurre.;Fais cuire le poisson 8 minutes à la vapeur.
Truite, riz, courgettes|🐟|midi soir|20|e|Truite:140,Riz complet cuit:180,Courgette cuite:180,Huile d'olive:8|Fais cuire le riz.;Fais dorer les courgettes en rondelles.;Fais cuire la truite 4 minutes par face.
Rumsteck, brocoli, pommes de terre|🥩|midi soir|25||Rumsteck:150,Brocoli cuit:180,Pomme de terre cuite:240,Huile d'olive:10|Fais dorer les pommes de terre déjà cuites.;Fais cuire le brocoli à la vapeur.;Saisis la viande selon ton goût.
Filet mignon, riz, champignons|🍖|midi soir|30|e|Filet mignon de porc cuit:140,Riz blanc cuit:190,Champignons de Paris:150,Yaourt nature:50,Huile d'olive:6|Fais dorer le porc jusqu'à ce qu'il soit cuit à cœur.;Ajoute les champignons 8 minutes.;Termine avec le yaourt et sers avec le riz.
Porc sauté, chou rouge, nouilles|🍜|midi soir|20|e|Filet mignon de porc cuit:120,Pâtes cuites:200,Chou rouge:120,Carotte crue:60,Huile de colza:8|Fais cuire les nouilles.;Fais sauter le porc en lanières jusqu'à ce qu'il soit cuit à cœur.;Ajoute les légumes 4 minutes et de la sauce soja.
Nouilles sautées au poulet|🍜|midi soir|20|e|Pâtes cuites:220,Blanc de poulet cuit:130,Poivron rouge:80,Carotte crue:60,Huile de colza:8|Fais cuire les nouilles.;Fais sauter le poulet jusqu'à ce qu'il soit cuit à cœur.;Ajoute les légumes et de la sauce soja.
Nouilles sautées au tofu|🍜|midi soir|20|ev|Pâtes cuites:210,Tofu nature:150,Champignons de Paris:100,Épinards cuits:80,Huile de colza:8|Fais dorer le tofu.;Ajoute les champignons et les épinards.;Mélange avec les nouilles et de la sauce soja.
Nouilles, bœuf, brocoli|🍜|midi soir|20||Pâtes cuites:200,Rumsteck:130,Brocoli cuit:150,Oignon:40,Huile de colza:8|Fais cuire les nouilles.;Saisis la viande en lanières à feu vif.;Ajoute le brocoli et de la sauce soja.
Curry de crevettes coco|🍛|midi soir|20||Crevettes cuites:140,Riz blanc cuit:190,Lait de coco:70,Poivron rouge:100,Épinards cuits:80|Fais revenir le poivron avec du curry.;Ajoute le lait de coco et les épinards 8 minutes.;Ajoute les crevettes 2 minutes et sers avec le riz.
Curry de dinde, petits pois|🍛|midi soir|25|e|Escalope de dinde cuite:140,Riz blanc cuit:190,Petits pois cuits:120,Yaourt nature:80,Huile d'olive:8|Fais dorer la dinde jusqu'à ce qu'elle soit cuite à cœur.;Ajoute du curry et les petits pois.;Hors du feu, ajoute le yaourt.
Curry de tofu, chou-fleur|🍛|midi soir|25|ev|Tofu nature:150,Chou-fleur:180,Riz complet cuit:160,Lait de coco:60|Fais dorer le tofu.;Fais mijoter le chou-fleur avec le lait de coco et du curry 15 minutes.;Assemble avec le riz.
Curry de cabillaud, courgettes|🍛|midi soir|25||Cabillaud cuit:160,Courgette cuite:150,Riz blanc cuit:190,Lait de coco:70|Fais mijoter la courgette avec du curry et le lait de coco.;Ajoute le poisson en morceaux 8 minutes.;Sers avec le riz.
Dahl aux épinards|🍛|midi soir|30|ev|Lentilles cuites:230,Épinards cuits:120,Riz blanc cuit:140,Lait de coco:40,Oignon:40|Fais revenir l'oignon avec du curcuma et du cumin.;Ajoute les lentilles et le lait de coco 15 minutes.;Ajoute les épinards et sers avec le riz.
Chili au poulet|🌶️|midi soir|30|e|Blanc de poulet cuit:130,Haricots rouges cuits:140,Riz blanc cuit:150,Tomate:130,Maïs doux:50|Fais dorer le poulet haché jusqu'à ce qu'il soit cuit à cœur.;Ajoute la tomate, les haricots et des épices.;Laisse mijoter 20 minutes et sers avec le riz.
Burrito bowl au poulet|🌯|midi soir|15|e|Blanc de poulet cuit:130,Riz blanc cuit:170,Haricots rouges cuits:80,Avocat:50,Tomate:80,Maïs doux:40|Fais cuire le riz.;Réchauffe le poulet cuit et les haricots avec du paprika.;Assemble avec les légumes.
Bowl coréen au bœuf|🥩|midi soir|25||Steak haché 5 % cuit:120,Riz blanc cuit:190,Épinards cuits:80,Carotte crue:60,Œuf entier cuit:50|Fais cuire la viande à cœur avec de la sauce soja et de l'ail.;Fais fondre les épinards et râpe la carotte.;Assemble et ajoute l'œuf.
Buddha bowl lentilles, butternut|🥗|midi soir|30|e|Lentilles cuites:180,Butternut:180,Chou rouge:80,Avocat:50,Noix:12|Rôtis la butternut en cubes 25 minutes à 200 °C.;Réchauffe les lentilles.;Assemble avec le chou râpé, l'avocat et les noix.
Buddha bowl tempeh, quinoa|🥗|midi soir|20||Tempeh:110,Quinoa cuit:160,Carotte crue:70,Chou rouge:70,Avocat:50|Fais dorer le tempeh avec de la sauce soja.;Fais cuire le quinoa.;Assemble avec les légumes râpés.
Poke thon, ananas|🥗|midi soir|12|e|Thon au naturel:130,Riz blanc cuit:200,Ananas:80,Concombre:70,Avocat:50|Fais cuire le riz et laisse-le tiédir.;Coupe l'ananas, le concombre et l'avocat.;Assemble avec le thon et de la sauce soja.
Poke tofu, mangue|🥗|midi soir|20|e|Tofu nature:150,Riz blanc cuit:180,Mangue:80,Carotte crue:60,Avocat:40|Fais dorer le tofu en cubes.;Coupe la mangue et l'avocat, râpe la carotte.;Assemble sur le riz.
Poke crevettes, avocat|🥗|midi soir|12||Crevettes cuites:140,Riz blanc cuit:200,Avocat:70,Concombre:70,Chou rouge:40|Fais cuire le riz et laisse-le tiédir.;Coupe les légumes.;Assemble avec les crevettes.
Wrap poulet, avocat|🌯|midi soir|10|e|Tortilla:80,Blanc de poulet cuit:130,Avocat:60,Tomate:70,Salade verte:30|Écrase l'avocat sur la tortilla.;Ajoute le poulet cuit, la tomate et la salade.;Roule serré et coupe en deux.
Wrap houmous, légumes|🌯|midi soir collation|8|e|Tortilla:80,Houmous:70,Carotte crue:60,Concombre:60,Chou rouge:40|Étale le houmous sur la tortilla.;Ajoute les légumes râpés ou en bâtonnets.;Roule serré.
Wrap saumon, concombre|🌯|midi soir|10||Tortilla:80,Saumon cuit:100,Concombre:80,Yaourt nature:50,Salade verte:30|Mélange le yaourt avec du citron et de l'aneth.;Étale-le sur la tortilla.;Ajoute le saumon émietté et les légumes, puis roule.
Wrap œufs, fromage|🌯|matin midi|10|ev|Tortilla:60,Œuf entier cuit:120,Emmental:20,Tomate:60|Brouille les œufs jusqu'à ce qu'ils soient bien pris.;Garnis la tortilla avec le fromage et la tomate.;Roule et fais dorer 1 minute.
Fajitas de bœuf|🌮|midi soir|20||Tortilla:80,Rumsteck:130,Poivron rouge:110,Oignon:50,Avocat:40|Fais sauter le poivron et l'oignon.;Saisis la viande en lanières avec du paprika.;Garnis les tortillas.
Fajitas de crevettes|🌮|midi soir|15||Tortilla:80,Crevettes cuites:140,Poivron rouge:100,Maïs doux:50,Avocat:40|Fais sauter le poivron avec du paprika.;Ajoute les crevettes 2 minutes.;Garnis les tortillas avec l'avocat.
Fajitas végé, haricots|🌮|midi soir|15|e|Tortilla:80,Haricots rouges cuits:140,Poivron rouge:100,Maïs doux:60,Avocat:50|Fais sauter le poivron.;Ajoute les haricots et du cumin.;Garnis les tortillas.
Quesadilla poulet, poivron|🫓|midi soir|15|e|Tortilla:80,Blanc de poulet cuit:110,Poivron rouge:70,Emmental:30|Répartis le poulet cuit, le poivron et le fromage sur la tortilla.;Plie-la en deux.;Fais dorer 3 minutes par face.
Pita bœuf, crudités|🥙|midi soir|15|e|Pain pita:90,Steak haché 5 % cuit:120,Tomate:70,Salade verte:30,Yaourt nature:50|Fais cuire la viande à cœur avec du cumin.;Réchauffe la pita.;Garnis avec les crudités et le yaourt.
Pita thon, œuf|🥙|midi soir|12|e|Pain pita:90,Thon au naturel:90,Œuf entier cuit:50,Concombre:60,Yaourt nature:40|Fais cuire l'œuf 9 minutes.;Mélange le thon et le yaourt.;Garnis la pita avec l'œuf et le concombre.
Pizza pita thon, tomate|🍕|midi soir|15|e|Pain pita:90,Thon au naturel:80,Tomate:100,Mozzarella:50|Étale la tomate sur la pita.;Ajoute le thon et la mozzarella.;Passe au four 10 minutes à 220 °C.
Pizza pita végé|🍕|midi soir|15|e|Pain pita:90,Tomate:100,Mozzarella:60,Champignons de Paris:60,Poivron rouge:40|Étale la tomate sur la pita.;Ajoute les légumes et la mozzarella.;Passe au four 10 minutes à 220 °C.
Salade poulet, mangue, avocat|🥗|midi soir|12||Blanc de poulet cuit:150,Mangue:100,Avocat:70,Salade verte:70,Noix:12|Coupe le poulet cuit, la mangue et l'avocat.;Dispose sur la salade.;Ajoute les noix et du citron vert.
Salade crevettes, ananas|🥗|midi soir|12||Crevettes cuites:160,Ananas:100,Avocat:70,Salade verte:70,Riz blanc cuit:100|Coupe l'ananas et l'avocat.;Mélange avec le riz froid et les crevettes.;Sers sur la salade.
Salade de pâtes au thon|🥗|midi soir|12|e|Pâtes cuites:200,Thon au naturel:120,Maïs doux:60,Tomate:100,Huile d'olive:10|Fais cuire les pâtes et refroidis-les.;Ajoute le thon, le maïs et la tomate.;Assaisonne avec l'huile et du vinaigre.
Salade pommes de terre, œufs|🥗|midi soir|15|ev|Pomme de terre cuite:280,Œuf entier cuit:120,Haricots verts cuits:100,Yaourt nature:60|Coupe les pommes de terre et les œufs durs.;Ajoute les haricots.;Mélange avec le yaourt et de la moutarde.
Salade quinoa, betterave, noix|🥗|midi soir|12|e|Quinoa cuit:180,Betterave:120,Feta:45,Noix:15,Salade verte:40|Fais cuire le quinoa et laisse-le tiédir.;Coupe la betterave en dés.;Mélange avec la feta et les noix.
Salade grecque au poulet|🥗|midi soir|12|e|Blanc de poulet cuit:140,Tomate:150,Concombre:120,Feta:50,Oignon:30,Pain complet:50|Coupe les légumes et le poulet cuit.;Ajoute la feta et l'oignon.;Sers avec le pain.
Salade haricots blancs, thon|🥗|midi soir|10|e|Haricots blancs:190,Thon au naturel:120,Tomate:120,Oignon:30,Huile d'olive:10|Rince les haricots.;Coupe la tomate et l'oignon.;Mélange avec le thon, l'huile et du persil.
Salade lentilles, saumon|🥗|midi soir|12||Lentilles cuites:200,Saumon cuit:110,Concombre:80,Salade verte:40,Yaourt nature:50|Émiette le saumon cuit.;Mélange les lentilles et le concombre.;Ajoute une sauce au yaourt et à la moutarde.
Salade boulgour, crevettes|🥗|midi soir|15||Boulgour:180,Crevettes cuites:130,Concombre:80,Tomate:100,Huile d'olive:10|Fais cuire le boulgour et refroidis-le.;Coupe les légumes en dés.;Ajoute les crevettes, de la menthe et du citron.
Soupe de légumes, pois chiches|🥣|midi soir|30|e|Pois chiches cuits:160,Carotte crue:100,Poireau:100,Pomme de terre cuite:120,Pain complet:50|Fais cuire les légumes 25 minutes dans du bouillon.;Ajoute les pois chiches.;Sers avec le pain.
Soupe miso, tofu, champignons|🥣|midi soir|12|e|Tofu nature:160,Champignons de Paris:100,Riz blanc cuit:150,Épinards cuits:60|Fais frémir le bouillon et les champignons 5 minutes.;Ajoute le tofu et les épinards.;Hors du feu, ajoute le miso et sers avec le riz.
Soupe de haricots rouges|🥣|midi soir|25|e|Haricots rouges cuits:200,Tomate:150,Maïs doux:60,Oignon:40,Yaourt nature:50|Fais revenir l'oignon avec du paprika.;Ajoute la tomate, les haricots et du bouillon 15 minutes.;Sers avec le yaourt.
Velouté de carottes, lentilles|🥕|midi soir|30|e|Carotte crue:220,Lentilles cuites:170,Lait de coco:40,Pain complet:50|Fais cuire les carottes 20 minutes dans du bouillon.;Mixe avec la moitié des lentilles et le lait de coco.;Ajoute le reste des lentilles et sers avec le pain.
Velouté de brocoli, œuf|🥦|soir|25|ev|Brocoli cuit:250,Pomme de terre cuite:120,Œuf entier cuit:100,Pain complet:50|Fais cuire le brocoli et la pomme de terre.;Mixe avec du bouillon.;Ajoute les œufs durs coupés et sers avec le pain.
Velouté de tomate, haricots blancs|🍅|midi soir|25|e|Tomate:280,Haricots blancs:170,Parmesan:15,Pain complet:60,Huile d'olive:8|Fais mijoter la tomate avec de l'ail 15 minutes.;Mixe avec la moitié des haricots.;Ajoute le reste, le parmesan et sers avec le pain.
Velouté poireau, pomme de terre|🥣|soir|30|ev|Poireau:200,Pomme de terre cuite:200,Fromage blanc 0 %:80,Pain complet:50,Emmental:20|Fais cuire le poireau et la pomme de terre dans du bouillon.;Mixe avec le fromage blanc.;Ajoute l'emmental et sers avec le pain.
Gratin de courgettes, dinde|🧀|midi soir|40|e|Courgette cuite:250,Escalope de dinde cuite:120,Pomme de terre cuite:120,Emmental:30|Fais dorer la dinde jusqu'à ce qu'elle soit cuite à cœur.;Alterne les légumes et la dinde dans un plat, ajoute le fromage.;Enfourne 20 minutes à 200 °C.
Gratin de pâtes, thon|🧀|midi soir|30|e|Pâtes cuites:220,Thon au naturel:110,Tomate:120,Mozzarella:40|Mélange les pâtes, le thon et la tomate.;Couvre de mozzarella.;Enfourne 15 minutes à 200 °C.
Gratin de patate douce, lentilles|🧀|midi soir|40|e|Patate douce cuite:240,Lentilles cuites:150,Emmental:30,Tomate:80|Écrase la patate douce.;Mélange les lentilles et la tomate dans un plat, couvre de purée.;Ajoute le fromage et enfourne 20 minutes à 200 °C.
Parmentier de patate douce au bœuf|🥧|midi soir|40|e|Steak haché 5 % cuit:125,Patate douce cuite:260,Oignon:50,Tomate:80,Emmental:15|Fais cuire la viande à cœur avec l'oignon et la tomate.;Couvre de patate douce écrasée et de fromage.;Enfourne 20 minutes à 200 °C.
Courgettes farcies au bœuf|🥒|midi soir|40|e|Courgette cuite:250,Steak haché 5 % cuit:125,Riz blanc cuit:130,Tomate:80,Parmesan:15|Creuse les courgettes.;Mélange la viande, le riz et la tomate, puis remplis-les.;Enfourne 30 minutes à 200 °C, viande bien cuite.
Poivrons farcis au quinoa|🫑|midi soir|40|e|Poivron rouge:220,Quinoa cuit:170,Haricots rouges cuits:80,Feta:40|Coupe les poivrons en deux et vide-les.;Remplis avec le quinoa, les haricots et la feta.;Enfourne 30 minutes à 200 °C.
Omelette champignons, fromage|🍳|midi soir|12|ev|Œuf entier cuit:160,Champignons de Paris:120,Emmental:25,Pain complet:70|Fais dorer les champignons.;Verse les œufs battus et couvre jusqu'à ce qu'ils soient pris.;Ajoute le fromage et sers avec le pain.
Omelette saumon, épinards|🍳|midi soir|12||Œuf entier cuit:150,Saumon cuit:70,Épinards cuits:100,Pain complet:60|Fais fondre les épinards.;Verse les œufs battus et ajoute le saumon émietté.;Couvre 4 minutes et sers avec le pain.
Omelette jambon, tomate|🍳|matin midi soir|10|e|Œuf entier cuit:150,Jambon blanc:60,Tomate:80,Pain complet:60|Fais revenir le jambon et la tomate.;Verse les œufs battus.;Couvre jusqu'à ce qu'ils soient pris.
Shakshuka épinards, feta|🍳|midi soir|20|ev|Œuf entier cuit:120,Épinards cuits:150,Tomate:150,Feta:40,Pain complet:60|Fais mijoter la tomate et les épinards 10 minutes.;Casse les œufs dedans et couvre 6 minutes.;Émiette la feta.
Burger maison au poulet|🍔|midi soir|20|e|Pain complet:90,Blanc de poulet cuit:130,Tomate:60,Salade verte:30,Emmental:20|Fais dorer le poulet jusqu'à ce qu'il soit cuit à cœur.;Fais griller le pain.;Monte le burger avec les crudités et une sauce au yaourt.
Burger maison aux lentilles|🍔|midi soir|25|e|Pain complet:90,Lentilles cuites:150,Œuf entier cuit:40,Tomate:60,Salade verte:30,Emmental:20|Mixe les lentilles avec l'œuf et des épices, forme une galette.;Fais-la dorer 5 minutes par face.;Monte le burger.
Tartines thon, avocat|🍞|midi soir|8|e|Pain complet:100,Thon au naturel:90,Avocat:70,Tomate:60|Écrase l'avocat avec du citron.;Étale-le sur le pain grillé.;Ajoute le thon et la tomate.
Tartines saumon, ricotta|🍞|matin midi soir|8||Pain complet:90,Saumon cuit:80,Ricotta:60,Concombre:50|Étale la ricotta sur le pain grillé.;Ajoute le saumon émietté et le concombre.;Termine avec du citron et de l'aneth.
Tartines houmous, œuf|🍞|matin midi|10|ev|Pain complet:90,Houmous:50,Œuf entier cuit:100,Tomate:60|Fais cuire les œufs 9 minutes.;Étale le houmous sur le pain grillé.;Ajoute les œufs en rondelles et la tomate.
Porridge fraises, amandes|🥣|matin|8|e|Flocons d'avoine:60,Lait demi-écrémé:250,Fraises:120,Amandes:12|Fais chauffer les flocons et le lait 5 minutes en remuant.;Ajoute les fraises coupées.;Parsème d'amandes.
Porridge mangue, coco|🥣|matin|8||Flocons d'avoine:60,Lait demi-écrémé:220,Mangue:100,Lait de coco:25|Fais chauffer les flocons, le lait et le lait de coco 5 minutes.;Ajoute la mangue en dés.
Overnight oats banane, cacao|🥣|matin|5|e|Flocons d'avoine:60,Skyr nature:120,Lait demi-écrémé:120,Banane:80,Cacao:8|Mélange les flocons, le skyr, le lait et le cacao.;Laisse une nuit au frais.;Ajoute la banane au matin.
Overnight oats kiwi, chia|🥝|matin|5|e|Flocons d'avoine:55,Fromage blanc 0 %:150,Lait demi-écrémé:100,Kiwi:120,Graines de chia:10|Mélange tout sauf le kiwi.;Laisse une nuit au frais.;Ajoute le kiwi au matin.
Bol skyr, mangue, muesli|🥭|matin collation|5||Skyr nature:200,Mangue:100,Muesli:45|Verse le skyr dans un bol.;Ajoute la mangue et le muesli.
Fromage blanc, pomme, noix|🍎|matin collation|5|e|Fromage blanc 0 %:220,Pomme:130,Noix:18,Miel:10|Coupe la pomme en dés.;Mélange avec le fromage blanc.;Ajoute les noix et le miel.
Yaourt, kiwi, amandes|🥝|matin collation|5|e|Yaourt nature:200,Kiwi:130,Amandes:18,Miel:8|Coupe les kiwis.;Ajoute-les au yaourt avec les amandes et le miel.
Skyr, orange, chocolat noir|🍊|collation|5||Skyr nature:200,Orange:130,Chocolat noir 70 %:15|Coupe l'orange en morceaux.;Ajoute-la au skyr.;Râpe le chocolat dessus.
Smoothie fraise, banane|🍓|matin collation|5|e|Lait demi-écrémé:250,Fraises:150,Banane:100,Flocons d'avoine:30|Mets tout dans le mixeur.;Mixe 40 secondes.`.split('\n').map((l, i) => { const a = l.split('|'); return { i, n: a[0], e: a[1], when: a[2].split(' '), min: +a[3], tags: a[4], it: a[5].split(',').map(x => { const k = x.lastIndexOf(':'); return { f: ing(x.slice(0, k)), n: x.slice(0, k), g: +x.slice(k + 1) }; }), steps: a[6].split(';') }; });
for (const r of REC) { r.k = norm(r.n + ' ' + r.it.map(x => x.n).join(' ')); const h = k => r.it.some(x => HAS[k].has(x.n)); r.tags = (r.tags.includes('e') ? 'e' : '') + (r.min <= 15 ? 'r' : '') + (h('viande') || h('poisson') ? '' : 'v'); }
REC.find(r => r.n.includes('feta')).n = 'Salade quinoa, pois chiches, mozzarella';
/* aliments pris au moins trois fois en 30 jours */
function habits() { const m = new Map(), t = day0(Date.now()); for (let i = 0; i < 30; i++) for (const r of rowsOf(addDays(t, -i))) m.set(r.id, (m.get(r.id) || 0) + 1); return new Set([...m].filter(x => x[1] >= 3).map(x => x[0])); }
const SHARE = { matin: .27, midi: .35, collation: .13, soir: .35 };
function scale(r, k) { const it = r.it.map(x => { const st = x.f.n.startsWith('Œuf') ? 50 : x.g <= 15 ? 1 : 5; return { id: x.f.id, n: x.n, e: x.f.e || '', g: Math.max(st, Math.round(x.g * (x.g <= 15 && k < 1 ? 1 : k) / st) * st) }; }), s = sum(it.map(x => per(find(x.id), x.g))); return { i: r.i, n: r.n, e: r.e, min: r.min, tags: r.tags, fav: prefs().fav.includes(r.n), why: '', kcal: r0(s.kcal), p: r0(s.p), g: r0(s.g), l: r0(s.l), items: it, steps: r.steps }; }
function recipes(o = {}) {
  const t = day0(Date.now()), T = targets(t), e = total(t), when = SHARE[o.when] ? o.when : mealAt(Date.now()), left = { kcal: Math.max(0, r0(T.kcal - e.kcal)), p: Math.max(0, r0(T.p - e.p)) };
  // au dîner, on vise ce qu'il reste ; sinon la part habituelle du repas
  const goal = when === 'soir' && left.kcal > 250 && e.kcal > 600 ? Math.min(left.kcal, T.kcal * .45) : T.kcal * SHARE[when], wp = when === 'soir' && e.kcal > 600 ? left.p : T.p * SHARE[when];
  const P = prefs(), tr = training(t), H = habits(), seen = new Set(rowsOf(addDays(t, -1)).map(r => r.n));
  const w = norm(o.q).split(' ').filter(Boolean), L = REC.filter(r => (w.length ? w.every(x => r.k.includes(x)) : r.when.includes(when)) && allowed(r, P) && [...String(o.tag || '')].every(x => x === 'f' ? P.fav.includes(r.n) : r.tags.includes(x))).map(r => {
    const b = sum(r.it.map(x => per(x.f, x.g))).kcal, x = scale(r, clamp(goal / b, .7, 1.4)), known = r.it.filter(y => H.has(y.f.id) && y.g >= 40), fit = Math.abs(x.kcal - goal) / goal + Math.max(0, wp - x.p) / Math.max(20, wp);
    // ce qu'on aime et ce qu'on mange déjà remonte ; ce qu'on a mangé hier redescend
    const d = fit - (x.fav ? .35 : 0) - Math.min(.3, known.length * .1) + r.it.filter(y => seen.has(y.f.n) && y.g >= 100).length * .08 - (P.cheap && r.tags.includes('e') ? .15 : 0);
    x.why = x.fav ? 'Une de tes préférées' : known.length >= 2 ? 'Avec ce que tu manges souvent : ' + known.slice(0, 2).map(y => y.n.replace(/ (cuite?s?|entier cuit|nature)$/, '').toLowerCase()).join(' et ') : wp > 15 && x.p >= wp * .9 ? 'Couvre tes protéines du repas' : tr && !tr.done && x.g >= 70 && ['midi', 'collation'].includes(when) ? 'Des glucides avant ' + tr.n : tr && tr.done && x.p >= 35 ? 'Bien après ' + tr.n : r.min <= 10 ? 'Prête en ' + r.min + ' minutes' : '';
    return { x, d };
  }).sort((a, b) => a.d - b.d);
  if (o.raw) return { L, goal, wp, P };
  return { when, left, hide: cfg().hide, total: REC.length, filtered: P.diet.length + P.no.length + (P.time ? 1 : 0) > 0, list: L.map(z => z.x) };
}
const courses = () => ({ list: (S().courses || []).map((x, i) => ({ i, n: x.n, g: +x.g || 0, ok: !!x.ok })) });
const ingNames = () => [...new Set(REC.flatMap(r => r.it.map(x => x.n)))].sort((a, b) => a.localeCompare(b, 'fr'));
function setPrefs(o) {
  const s = S(), p = s.nprefs = { ...prefs(), ...(s.nprefs || {}), set: true };
  if (Array.isArray(o.diet)) p.diet = o.diet.filter(x => AVOID[x]); if (Array.isArray(o.no)) p.no = o.no.map(String).slice(0, 60); if (o.time != null) p.time = [0, 10, 15, 20, 30].includes(+o.time) ? +o.time : 0; if (o.cheap != null) p.cheap = !!o.cheap;
  if (o.fav) { const n = String(o.fav); p.fav = p.fav.includes(n) ? p.fav.filter(x => x !== n) : [...p.fav, n]; } C().save(); return prefsView();
}
const prefsView = () => { const P = prefs(); return { ...P, names: ingNames(), left: REC.filter(r => allowed(r, P)).length, total: REC.length }; };
/* le détail des 30 derniers jours */
function stats(n) {
  n = [7, 30, 90].includes(+n) ? +n : 30; const t = day0(Date.now()), D = [], src = new Map(), part = { matin: 0, midi: 0, collation: 0, soir: 0 }, wd = Array.from({ length: 7 }, () => []);
  for (let i = n - 1; i >= 0; i--) { const d = addDays(t, -i), L = rowsOf(d), s = sum(L), T = targets(d), ok = i ? s.kcal >= 800 : s.kcal > 0; D.push({ t: d, kcal: r0(s.kcal), p: r0(s.p), g: r0(s.g), l: r0(s.l), tk: T.kcal, tp: T.p, ok, tr: !!training(d) });
    if (ok && i) { for (const r of L) { part[r.m] += r.kcal; const x = src.get(r.id) || { n: r.n, e: r.e, p: 0, c: 0 }; x.p += r.p; x.c++; src.set(r.id, x); } wd[(new Date(d).getDay() + 6) % 7].push(s.kcal); } }
  const F = D.filter(x => x.ok && x.t < t), avg = (L, k) => L.length ? r0(L.reduce((a, x) => a + x[k], 0) / L.length) : 0, A = needs(), tot = Object.values(part).reduce((a, b) => a + b, 0) || 1, ptot = [...src.values()].reduce((a, x) => a + x.p, 0) || 1;
  const on = F.filter(x => x.tr), off = F.filter(x => !x.tr), hit = F.filter(x => x.p >= x.tp * .9).length, near = F.filter(x => Math.abs(x.kcal - x.tk) <= x.tk * .1).length, W = wd.map((x, i) => ({ d: ['lun.', 'mar.', 'mer.', 'jeu.', 'ven.', 'sam.', 'dim.'][i], kcal: x.length ? r0(x.reduce((a, b) => a + b, 0) / x.length) : 0 }));
  const tops = [...src.values()].sort((a, b) => b.p - a.p).slice(0, 5).map(x => ({ n: x.n, e: x.e, p: r0(x.p / Math.max(1, F.length)), c: x.c, pct: r0(x.p / ptot * 100) }));
  const parts = MEALS.map(([k, nm]) => ({ k, n: nm, pct: r0(part[k] / tot * 100), kcal: r0(part[k] / Math.max(1, F.length)) })), say = [];
  if (F.length >= 5) {
    const we = [...wd[5], ...wd[6]], se = wd.slice(0, 5).flat(), m = a => a.reduce((x, y) => x + y, 0) / a.length, gp = avg(F, 'p') - A.p, last = F.slice(-7), prev = F.slice(-14, -7);
    if (hit / F.length >= .8) say.push({ e: '💪', t: 'Tes protéines sont solides', s: `${hit} jours sur ${F.length} dans ton repère.` }); else if (gp < -10) say.push({ e: '🥚', t: `Il te manque ${-gp} g de protéines par jour`, s: tops[0] ? `Une portion de plus de ${tops[0].n.toLowerCase()} suffirait presque.` : '' });
    if (we.length >= 2 && se.length >= 3 && Math.abs(m(we) - m(se)) > 250) say.push({ e: '📅', t: `Le week-end, tu manges ${r0(Math.abs(m(we) - m(se)) / 10) * 10} kcal de ${m(we) > m(se) ? 'plus' : 'moins'}`, s: 'Rien de grave : c\'est la moyenne de la semaine qui compte.', k: true });
    if (on.length >= 3 && off.length >= 3) { const d = avg(on, 'g') - avg(off, 'g'); say.push(d >= 15 ? { e: '🏋️', t: 'Tu manges plus les jours de séance', s: `${d} g de glucides en plus : exactement ce qu'il faut.` } : { e: '🏋️', t: 'Mange un peu plus les jours de séance', s: 'Tes glucides sont les mêmes qu\'au repos : ajoute une banane ou du riz avant.' }); }
    const big = parts.slice().sort((a, b) => b.pct - a.pct)[0]; if (big.pct >= 45) say.push({ e: '🍽️', t: `${big.n} : ${big.pct} % de ta journée`, s: 'Répartir un peu plus aide souvent à atteindre ses protéines.' });
    if (last.length >= 4 && prev.length >= 4 && Math.abs(avg(last, 'p') - avg(prev, 'p')) >= 8) say.push({ e: avg(last, 'p') > avg(prev, 'p') ? '📈' : '📉', t: `${Math.abs(avg(last, 'p') - avg(prev, 'p'))} g de protéines de ${avg(last, 'p') > avg(prev, 'p') ? 'plus' : 'moins'} que la semaine d'avant`, s: '' });
  }
  return { n, days: D.map(x => ({ t: x.t, kcal: x.kcal, p: x.p, tk: x.tk, tp: x.tp, ok: x.ok, tr: x.tr })), logged: F.length, avg: { kcal: avg(F, 'kcal'), p: avg(F, 'p'), g: avg(F, 'g'), l: avg(F, 'l') }, aim: { kcal: A.kcal, p: A.p, g: A.g, l: A.l }, hit, near, on: { n: on.length, kcal: avg(on, 'kcal'), g: avg(on, 'g') }, off: { n: off.length, kcal: avg(off, 'kcal'), g: avg(off, 'g') }, wd: W, parts, tops, say: say.filter(x => !(x.k && cfg().hide)).map(({ e, t, s }) => ({ e, t, s })), hide: cfg().hide };
}
function coursesAdd(items) { const s = S(); s.courses ||= []; for (const x of items || []) { const f = find(String(x.id)); if (!f) continue; const n = f.n.replace(/ (cuite?s?|entier cuit)\b/g, '').trim(), o = s.courses.find(y => y.n === n && !y.ok); if (o) o.g += r0(nb(x.g, 5000)); else s.courses.push({ n, g: r0(nb(x.g, 5000)) }); } C().save(); return courses(); }

/* ---------- « Pour toi » : ce que l'app a remarqué chez cette personne ---------- */
function forYou() {
  const s = S(), c = C(), now = Date.now(), t = day0(now), name = String(window.SYNC?.cfg?.().user?.name || '').split(' ')[0], logs = s.log, gym = logs.filter(l => kindOf(l) === 'gym').sort((a, b) => a.start - b.start), h = new Date().getHours(), out = [], eaten = Array.from({ length: 14 }, (_, i) => total(addDays(t, -i - 1))).filter(x => x.kcal >= 800);
  const push = (w, e, a, b, go) => out.push({ w, e, t: a, s: b, go }), frn = v => String(Math.round(v * 10) / 10).replace('.', ','), tr = training(t);
  // record en vue dans la séance du jour
  let ps = []; try { ps = window.VIEWS.plannedToday(); } catch (_) {}
  const tpl = !tr?.done && s.program.find(x => x.id === ps.find(p => p.kind === 'muscu')?.sid);
  if (tpl && c.REC) { let bst = null; for (const e of tpl.ex) { const r = c.REC().get(e.id), L = (c.lastSets(e.id) || []).filter(x => x.t !== 'e' && +x.kg > 0); if (!r || !(+r.kg > 0) || !L.length) continue; const q = best(L) / best([r]); if (q >= .94 && (!bst || q > bst.q)) bst = { q, r, n: e.n || c.allEx().get(e.id)?.n }; } if (bst) push(100, '🏆', 'Record en vue : ' + bst.n, `Ton record : ${frn(+bst.r.kg)} kg × ${bst.r.r || 1}. Une répétition de plus suffit.`, 'perf'); }
  // la suite d'un chiffre rond
  const nx = [10, 25, 50, 75, 100, 150, 200, 250, 300, 400, 500, 750, 1000].find(x => x > gym.length); if (nx && gym.length >= 5 && nx - gym.length <= 3) push(80, '🎯', nx - gym.length === 1 ? `Ta prochaine séance sera la ${nx}e` : `Plus que ${nx - gym.length} séances avant la ${nx}e`, 'Tu peux être fier du chemin parcouru.', 'calendar');
  // jour habituel, sans séance prévue
  const wd = new Date().getDay(), same = gym.filter(l => l.start > now - 56 * DAY && new Date(l.start).getDay() === wd); if (!tr && same.length >= 4) { const hh = r0(same.reduce((a, l) => a + new Date(l.start).getHours() + new Date(l.start).getMinutes() / 60, 0) / same.length); if (h <= hh + 1) push(90, '📅', `Le ${new Date().toLocaleDateString('fr-FR', { weekday: 'long' })}, c'est ton jour`, `${same.length} séances en 8 semaines, plutôt vers ${hh} h. On y va ?`, 'program'); }
  // muscle oublié
  const mu = new Map(); for (const l of gym) if (l.start > now - 70 * DAY) for (const e of l.ex || []) { const m = c.metaOf(e.id)?.m; if (m) { const x = mu.get(m) || { n: 0, t: 0 }; x.n++; x.t = Math.max(x.t, l.start); mu.set(m, x); } }
  const old = [...mu].filter(([, x]) => x.n >= 4 && now - x.t > 11 * DAY).sort((a, b) => a[1].t - b[1].t)[0]; if (old && gym.at(-1)?.start > now - 9 * DAY) push(70, '👀', `${old[0]} : rien depuis ${Math.floor((now - old[1].t) / DAY)} jours`, 'Tu les travaillais souvent. Une place dans ta prochaine séance ?', 'program');
  // ce mois-ci contre le mois dernier, à la même date
  const d = new Date(), m0 = +new Date(d.getFullYear(), d.getMonth(), 1), p0 = +new Date(d.getFullYear(), d.getMonth() - 1, 1), vol = (a, b) => gym.filter(l => l.start >= a && l.start < b).reduce((x, l) => x + (+l.vol || 0), 0), a = vol(m0, now), b = vol(p0, p0 + (now - m0)); if (d.getDate() >= 8 && b > 2000 && a > b * 1.08) push(50, '📈', `+${r0((a / b - 1) * 100)} % soulevés par rapport au mois dernier`, `${frn(a / 1000)} tonnes depuis le 1er.`, 'progress');
  // protéines
  if (eaten.length >= 5) { const P = eaten.reduce((x, y) => x + y.p, 0) / eaten.length, T = needs().p; if (P < T - 12) { const top = stats(30).tops[0]; push(75, '🥚', `Il te manque environ ${r0((T - P) / 5) * 5} g de protéines par jour`, top ? `Tu aimes ${top.n.toLowerCase()} : une portion de plus et c'est presque réglé.` : 'Regarde les recettes riches en protéines.', 'recipes'); } else if (P >= T * .95) push(40, '💪', 'Tes protéines sont au rendez-vous', `${r0(P)} g par jour en moyenne ces deux semaines.`, 'bilan'); }
  // idée de repas à son goût
  if (h >= 10 && h < 21 && (eaten.length >= 2 || prefs().set)) { const w = h < 14 ? 'midi' : h < 17 ? 'collation' : 'soir', r = recipes({ when: w }).list[0]; if (r) push(55, r.e, (w === 'midi' ? 'Ce midi : ' : w === 'soir' ? 'Ce soir : ' : 'Une collation : ') + r.n, r.why || `${r.p} g de protéines, ${r.min} minutes.`, 'recipes'); }
  const sl = window.SALLE?.hint?.(); if (sl) push(sl.w, sl.e, sl.t, sl.s, 'salle');
  if (!prefs().set) push(gym.length < 3 ? 60 : 30, '🍽️', 'Dis-moi ce que tu aimes manger', 'Tes recettes et tes idées de repas s\'adapteront à toi.', 'prefs');
  if (gym.length < 3) push(20, '🌱', 'On apprend à se connaître', `Encore ${3 - gym.length} séance${gym.length < 2 ? 's' : ''} et je commence à repérer tes habitudes.`, 'program');
  return { name, hello: h < 5 ? 'Bonne nuit' : h < 18 ? 'Bonjour' : 'Bonsoir', list: out.sort((x, y) => y.w - x.w).slice(0, 3).map(({ e, t, s, go }) => ({ e, t, s, go })) };
}

/* ---------- mes plats et ceux que j'ai enregistrés (S.plats) ---------- */
const hexid = () => { const a = new Uint8Array(12); crypto.getRandomValues(a); return [...a].map(x => x.toString(16).padStart(2, '0')).join(''); };
/* Valeurs d'une part, calculées depuis les ingrédients. */
function platCalc(a) { const it = (a.items || []).map(x => ({ f: find(String(x.id)), g: nb(x.g, 5000) })).filter(x => x.f && x.g), s = sum(it.map(x => per(x.f, x.g))), por = clamp(r0(nb(a.por, 20)) || 1, 1, 20); return { kcal: r0(s.kcal / por), p: r0(s.p / por), g: r0(s.g / por), l: r0(s.l / por), w: r0(it.reduce((x, y) => x + y.g, 0) / por) }; }
const platOut = p => ({ id: String(p.id), srv: String(p.srv || ''), u: String(p.u || ''), by: String(p.by || ''), mine: !!p.mine, vis: String(p.vis || 'me'), n: String(p.n || ''), ph: String(p.ph || ''), min: r0(+p.min || 0), por: r0(+p.por || 1), kcal: r0(+p.kcal || 0), p: r0(+p.p || 0), g: r0(+p.g || 0), l: r0(+p.l || 0), w: r0(+p.w || 0), when: (p.when || []).map(String), items: (p.items || []).map(x => ({ id: String(x.id || ''), n: String(x.n || ''), g: +x.g || 0 })), steps: (p.steps || []).map(String) });
const plats = () => ({ list: (S().plats || []).map(platOut) });
function platSave(a) {
  const s = S(), d = a.d || {}, n = String(d.n || '').trim().slice(0, 60); if (n.length < 3) return { err: 'Donne un nom à ton plat.' };
  const mine = !!d.mine, items = (d.items || []).slice(0, 30).map(x => ({ id: String(x.id || ''), n: String(x.n || '').slice(0, 60), g: r0(nb(x.g, 5000)) })).filter(x => x.g && x.n); if (!items.length) return { err: 'Ajoute au moins un ingrédient.' };
  s.plats ||= []; let o = s.plats.find(p => (d.id && p.id === d.id) || (d.srv && p.srv === d.srv)); if (!o && s.plats.length >= 400) return { err: 'Tu as atteint 400 plats.' };
  const calc = mine && items.some(x => find(x.id)) ? platCalc({ items, por: d.por }) : { kcal: r0(nb(d.kcal, 4000)), p: r0(nb(d.p, 400)), g: r0(nb(d.g, 600)), l: r0(nb(d.l, 400)), w: r0(nb(d.w, 5000)) };
  const v = { srv: String(d.srv || ''), u: String(d.u || ''), by: String(d.by || '').slice(0, 40), mine, vis: ['public', 'friends', 'me'].includes(d.vis) ? d.vis : 'me', n, ph: /^[0-9a-f]{24}$/.test(d.ph) ? d.ph : '', min: r0(nb(d.min, 600)), por: clamp(r0(nb(d.por, 20)) || 1, 1, 20), when: (d.when || []).filter(x => SHARE[x]), items, steps: (d.steps || []).slice(0, 15).map(x => String(x).trim().slice(0, 400)).filter(Boolean), ...calc };
  if (o) Object.assign(o, v); else { o = { id: hexid(), t: Date.now(), ...v }; s.plats.unshift(o); } C().save(); return { plat: platOut(o) };
}
function platDel(a) { const s = S(), n = (s.plats || []).length; s.plats = (s.plats || []).filter(p => p.id !== a.id && !(a.srv && p.srv === a.srv)); C().save(); return { ok: s.plats.length < n }; }
/* « J'ai mangé ça » : le plat devient un aliment à moi, avec sa part, pour pouvoir le corriger dans la journée. */
function platEat(a) {
  const d = a.d || {}, w = nb(d.w, 5000) || 300, s = S(), id = 'd' + String(d.srv || d.id || hexid()).replace(/[^0-9a-z]/gi, '').slice(0, 24), k = 100 / w, cap = (v, m) => r1(Math.min(nb(v, 5000) * k, m)); s.foods ||= [];
  const f = { id, n: String(d.n || 'Plat').slice(0, 60), e: '🍽️', brand: d.by && !d.mine ? 'Plat de ' + String(d.by).slice(0, 40) : 'Mon plat', pl: '1 part', pg: r0(w), kcal: cap(d.kcal, 900), p: cap(d.p, 100), g: cap(d.g, 100), l: cap(d.l, 100), su: 0, ags: 0, fi: 0, sel: 0, t: Date.now() };
  const o = s.foods.find(x => x.id === id); o ? Object.assign(o, f) : s.foods.push(f); const q = clamp(nb(a.q, 10) || 1, .25, 10); return add(Date.now(), a.meal, [{ id, g: w * q }]);
}
/* Ce qui ne va pas avec mes goûts ou mon régime. Une recette de membre peut nommer un ingrédient autrement : c'est une aide, pas une garantie. */
const WORDS = { viande: /poulet|dinde|b[oœ]e?uf|porc|jambon|lardon|bacon|veau|agneau|canard|saucis|chorizo|steak|viande|merguez/, poisson: /saumon|thon|cabillaud|poisson|crevette|sardine|maquereau|truite|colin|moule|crabe|surimi|anchois/, porc: /porc|jambon|lardon|bacon|chorizo|saucis|andouil/, lait: /\blait\b(?! (de |d.)?(coco|soja|amande|avoine|riz))|fromage|yaourt|skyr|beurre(?! de cacahu)|cr[eè]me|mozza|parmesan|feta|emmental|ricotta|whey/, gluten: /\bbl[eé]|p[aâ]tes|pain|farine|semoule|boulgour|couscous|tortilla|wrap|pita|biscuit|avoine|seitan|nouille/, coque: /noix|amande|noisette|cajou|pistache|p[eé]can/, oeuf: /[oœ]e?ufs?\b|omelette|mayonnaise/ };
const wordHit = (k, names) => (names || []).some(n => WORDS[k].test(String(n).toLowerCase()));
function platCheck(a) {
  const P = prefs(), L = []; for (const n of a.names || []) { const x = String(n).toLowerCase(), hit = P.no.some(y => norm(y) === norm(n)) || P.diet.flatMap(d => AVOID[d]).some(k => WORDS[k] && WORDS[k].test(x)); if (hit) L.push(String(n)); } return { list: [...new Set(L)], art: a.n ? artOf(a.n, a.names) : -1 };
}

/* Le dessin de l'app dont les ingrédients ressemblent le plus à ceux du plat (-1 : aucun). */
const STOP = new Set('cuit cuite cuits cuites cru crue nature frais fraiche rouge verts verte blanc blanche entier noir jaune haricots huile olive sel poivre eau de du la le les a au aux en et 5 0'.split(' '));
const wordsOf = L => new Set(L.flatMap(n => norm(n).split(' ')).map(x => x.replace(/s$/, '')).filter(x => x.length > 2 && !STOP.has(x) && !STOP.has(x + 's')));
let ARTS = null;
function artOf(name, names) {
  ARTS = ARTS || REC.map(r => ({ i: r.i, w: wordsOf(r.it.filter(x => x.g >= 15).map(x => x.n)), n: wordsOf([r.n]) })); const A = wordsOf(names || []), T = wordsOf([name]); let best = -1, top = .24;
  for (const r of ARTS) { let c = 0, t = 0; for (const x of A) if (r.w.has(x)) c++; for (const x of T) if (r.n.has(x)) t++; const v = c / (A.size + r.w.size - c || 1) + t * .18; if (v > top) { top = v; best = r.i; } } return best;
}
const mixCard = p => ({ id: String(p.id), srv: String(p.srv || ''), u: String(p.u || ''), by: String(p.by || ''), n: String(p.n || ''), kcal: +p.kcal || 0, p: +p.p || 0, min: +p.min || 0, ph: String(p.ph || ''), likes: +p.likes || 0, mine: !!p.mine, saved: !!p.saved, art: artOf(p.n, p.it || []), warn: platCheck({ names: p.it || [] }).list });
/* Une seule liste : recettes de l'app, mes plats et plats des membres, triés de la même façon. */
function mix(o) {
  const src = String(o.src || ''), w = norm(o.q).split(' ').filter(Boolean), has = p => w.every(x => norm(p.n + ' ' + (p.it || []).join(' ')).includes(x)), local = (S().plats || []).map(p => ({ ...platOut(p), it: (p.items || []).map(x => x.n), saved: !p.mine }));
  const tagOk = p => ![...String(o.tag || '')].some(x => x === 'r' ? !(p.min > 0 && p.min <= 15) : x === 'v' ? wordHit('viande', [p.n, ...(p.it || [])]) || wordHit('poisson', [p.n, ...(p.it || [])]) : x === 'e');
  const base = recipes({ when: o.when, q: o.q, tag: (src === 'f' ? 'f' : '') + String(o.tag || ''), raw: true }), T = recipes({ when: o.when }), when = T.when;
  const mine = local.filter(p => has(p) && (w.length || !p.when.length || p.when.includes(when)) && tagOk(p)), known = new Set(local.map(p => p.srv).filter(Boolean)), mem = (o.members || []).filter(p => !known.has(p.id) && has(p) && tagOk(p));
  const D = (p, add) => ({ c: mixCard(p), d: Math.abs((p.kcal || base.goal) - base.goal) / base.goal + Math.max(0, base.wp - p.p) / Math.max(20, base.wp) + add });
  let L = src === 'mine' ? local.filter(p => p.mine && has(p)).map(p => D(p, 0)) : src === 'members' ? mem.map((p, i) => ({ ...D(p, 0), d: i })) : src === 'f' ? [...base.L.map(z => ({ r: z.x, d: z.d })), ...local.filter(p => p.saved && has(p) && tagOk(p)).map(p => D(p, -.35))]
    // « Tout » : un plat qui contredit mes goûts n'entre pas ; les miens passent un peu devant
    : [...base.L.map(z => ({ r: z.x, d: z.d })), ...mine.map(p => D(p, p.mine ? -.3 : -.25)), ...mem.filter(p => !platCheck({ names: p.it || [] }).list.length && (!base.P.time || (p.min > 0 && p.min <= base.P.time))).map(p => D(p, -Math.min(.15, (p.likes || 0) / 100)))];
  if (src !== 'members') L.sort((a, b) => a.d - b.d); return { when, left: T.left, hide: cfg().hide, filtered: T.filtered, list: L.slice(0, 250).map(x => x.r ? { r: x.r } : { c: x.c }) };
}
/* ---------- rappels : collations, protéines et eau (Premium) ----------
   S.fuel = { set: réglages, d: { jour: { pre|post|rest: { s: 1 pris, 2 sauté, 0 plus tard, u: heure du rappel, t: lignes ajoutées au journal } } }, w: dernier verre }.
   L'app iPhone dit si Premium est ouvert ; sans lui, aucun rappel n'est programmé. */
const GLASS = 25, MIN = 6e4, SLOT = { matin: 8, midi: 12.25, apm: 17, soir: 19 };
let fuelOn = (() => { try { return localStorage.getItem('carnet-fuel') === '1'; } catch (_) { return false; } })();
const fuelSet = () => ({ pre: true, post: true, rest: false, prot: 'whey', water: false, goal: 0, ...(S().fuel?.set || {}) });
const fuelLog = (t, k) => (S().fuel?.d || {})[key(t)]?.[k] || null;
function fuelItems(kind) {
  const P = prefs(), no = n => P.no.some(x => norm(x) === norm(n)) || P.diet.some(d => AVOID[d].some(k => HAS[k].has(n))), it = (n, g, w) => ({ id: BYN.get(n).id, n, g, w });
  if (kind === 'pre') { const L = [it('Banane', 120, 'Banane'), it('Galette de riz', 20, 'galettes de riz')].filter(x => !no(x.n)); return L.length ? L : [it('Pomme', 150, 'Pomme')]; }
  const c = fuelSet().prot; if (c === 'whey' && !no('Whey protéine')) return [it('Whey protéine', 30, 'Whey')];
  if (c !== 'sans' && !no('Skyr nature')) return [it('Skyr nature', 200, 'Skyr')];
  if (!no('Œuf entier cuit')) return no('Pain complet') ? [it('Œuf entier cuit', 150, '3 œufs')] : [it('Œuf entier cuit', 100, '2 œufs'), it('Pain complet', 60, 'pain complet')];
  return [it('Tofu nature', 150, 'Tofu')];
}
/* les prises d'une journée, selon ce qui est prévu ou fait */
function takes(t) {
  const F = fuelSet(), d = day0(t), tr = training(t), out = [];
  const put = (k, at, why, start = 0) => { const L = fuelItems(k), s = sum(L.map(x => per(find(x.id), x.g))), l = fuelLog(d, k) || {}, n = L.map(x => x.w).join(', '); out.push({ k, at, start, n: n[0].toUpperCase() + n.slice(1), e: find(L[0].id).e || '🍽️', why, st: +l.s || 0, until: +l.u || 0, p: r0(s.p), kcal: r0(s.kcal), items: L.map(x => ({ id: String(x.id), n: x.n, g: x.g })) }); };
  if (tr) {
    const start = tr.at ? (tr.mo ? d + (SLOT[tr.mo] || 17) * H : tr.at) : d + 17 * H, end = start + (tr.min || 60) * MIN;
    // le matin tôt : jamais avant 6 h 30, et rien si la séance suit de trop près
    const pre = Math.max(start - 90 * MIN, d + 6.5 * H);
    if (F.pre && start - pre >= 30 * MIN) put('pre', pre, 'De l\'énergie avant ' + tr.n, start);
    if (F.post) put('post', end + 10 * MIN, 'Des protéines après ' + tr.n);
  } else if (F.rest) put('rest', d + 16 * H, 'Tes muscles se construisent aussi au repos');
  return { list: out, done: !!tr?.done };
}
/* la prise à confirmer maintenant : jamais une prise qui n'a pas encore eu lieu */
function fuelDue(T, now) {
  return T.list.find(x => { if (x.st || x.until > now || x.at > now) return false; return x.k === 'pre' ? !T.done && now < x.at + 3 * H : x.k === 'post' ? T.done : true; }) || null;
}
/* l'eau : repères européens (EFSA) pour les boissons seules, et 50 cl de plus les jours de séance */
function waterView(t) {
  const F = fuelSet(), auto = (needs().sex === 'h' ? 8 : 7), extra = training(t) ? 2 : 0, base = F.goal ? clamp(r0(F.goal), 4, 16) : auto;
  return { on: F.water, n: +(S().water || {})[key(t)] || 0, base, auto, extra, goal: base + extra, last: +S().fuel?.w || 0 };
}
/* ce qu'il est normal d'avoir bu à cette heure, de 8 h à 21 h */
const waterPace = (W, t) => W.goal * clamp((t - day0(t)) / H - 8, 0, 13) / 13;
function fuel(a) {
  const now = +a?.now || Date.now(), t = day0(now), T = takes(t), W = waterView(t), h = (now - t) / H, due = fuelDue(T, now);
  return { t, day: key(t), hide: cfg().hide, takes: T.list, due: due ? due.k : '', set: fuelSet(), lait: prefs().diet.includes('lait'),
    water: { ...W, due: W.on && W.n < W.goal && h >= 9 && h < 21 && W.n < waterPace(W, now) && now - W.last > 90 * MIN } };
}
function drink(t, n, now) {
  const s = S(), k = key(t); s.water ||= {}; s.water[k] = clamp((s.water[k] || 0) + n, 0, 40);
  if (n > 0) (s.fuel ||= {}).w = now; return s.water[k];
}
/* action venue de l'app ou d'une notification : { a: take | skip | later | undo | drink, k, at, n } */
function fuelAct(a) {
  const s = S(), now = clamp(+a.at || Date.now(), Date.now() - 2 * DAY, Date.now()), t = a.day && /^\d{4}-\d\d-\d\d$/.test(a.day) ? +new Date(a.day + 'T00:00:00') : day0(now), F = (s.fuel ||= {});
  if (a.a === 'drink') { drink(day0(now), clamp(r0(+a.n || 1), -4, 4), now); C().save(); return { ok: true }; }
  if (!['pre', 'post', 'rest'].includes(a.k)) return { ok: false };
  F.d ||= {}; const D = (F.d[key(t)] ||= {}), was = D[a.k];
  if (a.a === 'take') {
    if (was?.s === 1) return { ok: true };   // déjà confirmée, sur l'iPhone ou depuis la notification
    const L = fuelItems(a.k), e = ((s.eat ||= {})[key(t)] ||= []), rows = L.map((x, i) => ({ fid: String(x.id), g: x.g, t: now + i, m: mealAt(now) }));
    e.push(...rows); D[a.k] = { s: 1, t: rows.map(x => x.t) };
  } else if (a.a === 'undo') {
    const e = (s.eat || {})[key(t)]; if (e && was?.t) s.eat[key(t)] = e.filter(x => !was.t.includes(+x.t)); delete D[a.k];
  } else if (a.a === 'later') { if (was?.s) return { ok: true }; D[a.k] = { s: 0, u: now + 30 * MIN }; }
  else if (a.a === 'skip') { if (was?.s === 1) return { ok: true }; D[a.k] = { s: 2 }; }
  else return { ok: false };
  const old = key(addDays(Date.now(), -45)); for (const k of Object.keys(F.d)) if (k < old) delete F.d[k];
  C().save(); return { ok: true };
}
function setFuel(a) {
  const F = (S().fuel ||= {}), v = { ...(F.set || {}) }; for (const k of ['pre', 'post', 'rest', 'water']) if (typeof a[k] === 'boolean') v[k] = a[k];
  if (['whey', 'skyr', 'sans'].includes(a.prot)) v.prot = a.prot; if (a.goal != null) v.goal = +a.goal ? clamp(r0(+a.goal), 4, 16) : 0;
  F.set = v; C().save(); return { ok: true };
}
/* notifications à programmer : 7 jours pour les prises, 3 jours pour l'eau (iOS n'en garde qu'un nombre limité) */
function fuelReminders(now = Date.now()) {
  if (!fuelOn) return []; const s = S(), out = [], F = fuelSet(), hm = v => { const d = new Date(v), m = d.getMinutes(); return d.getHours() + ' h' + (m ? ' ' + String(m).padStart(2, '0') : ''); };
  for (let i = 0; i < 7; i++) {
    const d = addDays(day0(now), i), T = takes(d); if (i === 0 && s.draft) continue;
    for (const x of T.list) {
      // après la séance : seulement quand elle est vraiment finie
      if (x.st || (x.k === 'post' && !T.done)) continue; const at = x.until || x.at; if (at <= now + 3e4) continue;
      const b = x.k === 'pre' ? `${x.n}. Ta séance est prévue vers ${hm(x.start)}.` : `${x.n} : ${x.p} g de protéines.`;
      out.push({ id: `nut-${key(d)}-${x.k}`, at, title: x.k === 'pre' ? 'Ta collation avant la séance' : x.k === 'post' ? 'Bien joué, place aux protéines' : 'Ta collation du jour', body: b, cat: 'FUEL', day: key(d), k: x.k });
    }
  }
  if (F.water) for (let i = 0; i < 3; i++) {
    const d = addDays(day0(now), i), W = waterView(d); if (i === 0 && s.draft) continue;
    for (const h of [10, 12, 14, 16, 18, 20]) {
      const at = d + h * H; if (at <= now + 3e4) continue;
      // aujourd'hui : rien si l'objectif est atteint, si la personne est en avance ou vient de boire
      if (i === 0 && (W.n >= W.goal || W.n > waterPace(W, at) || at - W.last < 45 * MIN)) continue;
      const left = (W.goal - W.n) * GLASS / 100, L = String(Math.round(left * 100) / 100).replace('.', ',');
      out.push({ id: `eau-${key(d)}-${h}`, at, title: 'Une gorgée d\'eau ?', body: i === 0 ? `Encore ${L} L pour ton objectif du jour.` : 'Un verre maintenant, et tu gardes le rythme.', cat: 'EAU', day: key(d), k: 'eau' });
    }
  }
  return out;
}

/* ce que la montre garde pour compter toute seule, même sans l'iPhone */
function wrist(now = Date.now()) {
  if (!fuelOn) return null; const T = takes(day0(now)), W = waterView(day0(now)), hide = cfg().hide;
  return { day: key(now), n: r0(W.n), goal: W.goal, base: W.base, done: T.done, takes: T.list.map(x => ({ k: x.k, n: x.n, e: x.e, at: x.at, start: x.start, p: hide ? 0 : x.p, why: x.why, st: x.st, until: x.until, shake: x.items[0].n === 'Whey protéine' })) };
}

/* ---------- passerelle ---------- */
const API = {
  plats: () => plats(), platsave: a => platSave(a), platdel: a => platDel(a), plateat: a => platEat(a), platcalc: a => platCalc(a), platcheck: a => platCheck(a), mix: a => mix(a),
  day: a => dayView(+a.t), add: a => add(+a.t, a.meal, a.items), edit: a => edit(+a.t, +a.i, +a.at, +a.g), del: a => edit(+a.t, +a.i, +a.at, 0),
  usual: a => usual(+a.t, String(a.meal)), search: a => ({ list: search(a.q) }), food: a => { const f = find(String(a.id)); return { food: f ? out(f) : null }; }, code: a => byCode(a.code), preview: a => ({ food: out({ ...a.food, id: 'x', src: 'Open Food Facts' }) }), save: a => saveFood(a.food || {}), hide: a => hideFood(String(a.id)), alt: a => alt(a.q),
  water: a => { const s = S(), k = key(+a.t || Date.now()); s.water ||= {}; if (+a.d > 0 && k === key(Date.now())) (s.fuel ||= {}).w = Date.now(); s.water[k] = clamp((s.water[k] || 0) + (+a.d > 0 ? 1 : -1), 0, 40); C().save(); return { n: s.water[k] }; },
  fuel: a => fuel(a), fuelact: a => fuelAct(a), fuelset: a => setFuel(a), fuelpro: a => { fuelOn = !!a.on; try { localStorage.setItem('carnet-fuel', fuelOn ? '1' : '0'); } catch (_) {} return { ok: true }; },
  savemeal: a => { const s = S(), n = String(a.n || '').trim().slice(0, 40), it = (a.items || []).filter(x => find(String(x.id))).map(x => [String(x.id), r0(nb(x.g, 5000))]); if (!n || !it.length) return { ok: false }; (s.nmeals ||= []).unshift({ id: 'm' + Date.now().toString(36), n, it }); C().save(); return { ok: true }; },
  delmeal: a => { const s = S(); s.nmeals = (s.nmeals || []).filter(m => m.id !== a.id); C().save(); return { ok: true }; },
  goal: () => goalView(), setgoal: a => setGoal(a), review: () => review(), apply: a => applyReview(!!a.keep), around: () => around(), recipes: a => recipes(a), prefs: () => prefsView(), setprefs: a => setPrefs(a), stats: a => stats(a.n), foryou: () => forYou(), courses: () => courses(), coursesadd: a => coursesAdd(a.items),
  coursesok: a => { const x = (S().courses || [])[+a.i]; if (x) { x.ok = !x.ok; C().save(); } return courses(); }, coursesclear: a => { const s = S(); s.courses = a.all ? [] : (s.courses || []).filter(x => !x.ok); C().save(); return courses(); }
};
const WRITES = new Set(['platsave', 'platdel', 'plateat', 'add', 'edit', 'del', 'save', 'hide', 'water', 'savemeal', 'delmeal', 'setgoal', 'setprefs', 'apply', 'coursesadd', 'coursesok', 'coursesclear', 'fuelact', 'fuelset', 'fuelpro']);
Object.assign(N, { call: (fn, a) => { if (!Object.hasOwn(API, fn)) throw new Error('fonction inconnue'); return API[fn](a || {}); }, writes: fn => WRITES.has(fn), fuelReminders, wrist, fuelSig: () => JSON.stringify([fuelOn, S().fuel || 0, (S().water || {})[key(Date.now())] || 0, S().nprefs || 0]), find, day: dayView,
  // l'accueil et la recherche rapide lisent les mêmes chiffres
  full() { const d = dayView(Date.now()); return { kcal: d.kcal, p: d.p, g: d.g, l: d.l, tk: d.tk, tp: d.tp, tg: d.tg, tl: d.tl, water: d.water, rows: d.meals.flatMap(m => m.rows.map(r => ({ n: r.n, e: r.e, g: r.w, kcal: r.kcal, m: m.k }))) }; },
  today() { const d = dayView(Date.now()); return { kcal: d.kcal, p: d.p, tk: d.tk, tp: d.tp }; } });
window.calSummary = () => { try { const n = needs(); return { kcal: n.kcal, p: n.p }; } catch (_) { return { kcal: 0, p: 0 }; } };
}
