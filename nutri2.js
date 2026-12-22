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
  const s = S(), d = day0(t), done = s.log.filter(l => !l.hide && day0(l.start) === d).sort((a, b) => a.start - b.start), gym = done.find(l => kindOf(l) === 'gym') || done[0];
  if (gym) return { n: gym.name || 'Séance', at: gym.start, done: true, sets: (gym.ex || []).reduce((n, e) => n + (e.sets || []).filter(x => x.ok !== false).length, 0), min: r0(((gym.end || gym.start) - gym.start) / 6e4), kind: kindOf(gym) };
  if (d < day0(Date.now())) return null;
  let ps = []; try { ps = d === day0(Date.now()) ? window.VIEWS.plannedToday() : window.VIEWS.plansAll(d); } catch (_) {}
  const p = ps.find(x => x.kind === 'muscu') || ps.find(x => x.kind !== 'repos'); if (!p) return null;
  const tpl = s.program.find(x => x.id === p.sid), hour = p.hour ?? { matin: 8, midi: 12, apm: 16, soir: 18 }[p.moment];
  return { n: tpl?.name || p.name || 'Séance', at: hour != null ? d + hour * H : 0, done: false, sets: tpl ? tpl.ex.reduce((n, e) => n + (+e.sets || 0), 0) : 0, min: tpl ? r0(tpl.ex.reduce((n, e) => n + (+e.sets || 3) * (45 + (+e.rest || 60)), 0) / 60) : 0, kind: p.kind === 'muscu' ? 'gym' : p.kind };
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
const goalView = () => { const n = needs(), c = cfg(); return { ...n, follow: c.follow, hide: c.hide }; };

/* ---------- autour de la séance ---------- */
const best = l => Math.max(0, ...l.map(s => (+s.kg || 0) * (1 + Math.min(12, parseInt(s.r) || 1) / 30)));
function stall() {
  const s = S(), now = Date.now(), H7 = new Map();
  for (const l of s.log) if (!l.hide && l.start > now - 70 * DAY) for (const e of l.ex || []) { const w = (e.sets || []).filter(x => x.ok !== false && x.t !== 'e' && +x.kg > 0); if (w.length) { if (!H7.has(e.id)) H7.set(e.id, []); H7.get(e.id).push({ t: l.start, b: best(w), kg: Math.max(...w.map(x => +x.kg)) }); } }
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
Houmous, carottes, pain|🥕|collation|3|rev|Houmous:50,Carotte crue:120,Pain complet:40|Coupe les carottes en bâtonnets et trempe-les.`.split('\n').map((l, i) => { const a = l.split('|'); return { i, n: a[0], e: a[1], when: a[2].split(' '), min: +a[3], tags: a[4], it: a[5].split(',').map(x => { const k = x.lastIndexOf(':'); return { f: BYN.get(x.slice(0, k)), n: x.slice(0, k), g: +x.slice(k + 1) }; }), steps: a[6].split(';') }; });
REC.find(r => r.n.includes('feta')).n = 'Salade quinoa, pois chiches, mozzarella';
const SHARE = { matin: .27, midi: .35, collation: .13, soir: .35 };
function scale(r, k) { const it = r.it.map(x => { const st = x.f.n.startsWith('Œuf') ? 50 : x.g <= 15 ? 1 : 5; return { id: x.f.id, n: x.f.n, e: x.f.e || '', g: Math.max(st, Math.round(x.g * (x.g <= 15 && k < 1 ? 1 : k) / st) * st) }; }), s = sum(it.map(x => per(find(x.id), x.g))); return { i: r.i, n: r.n, e: r.e, min: r.min, tags: r.tags, kcal: r0(s.kcal), p: r0(s.p), g: r0(s.g), l: r0(s.l), items: it, steps: r.steps }; }
function recipes(o = {}) {
  const t = day0(Date.now()), T = targets(t), e = total(t), when = SHARE[o.when] ? o.when : mealAt(Date.now()), left = { kcal: Math.max(0, r0(T.kcal - e.kcal)), p: Math.max(0, r0(T.p - e.p)) };
  // au dîner, on vise ce qu'il reste ; sinon la part habituelle du repas
  const goal = when === 'soir' && left.kcal > 250 && e.kcal > 600 ? Math.min(left.kcal, T.kcal * .45) : T.kcal * SHARE[when], wp = when === 'soir' && e.kcal > 600 ? left.p : T.p * SHARE[when];
  const L = REC.filter(r => r.when.includes(when) && [...String(o.tag || '')].every(x => r.tags.includes(x))).map(r => { const b = sum(r.it.map(x => per(x.f, x.g))).kcal, x = scale(r, clamp(goal / b, .7, 1.4)); return { x, d: Math.abs(x.kcal - goal) / goal + Math.max(0, wp - x.p) / Math.max(20, wp) }; }).sort((a, b) => a.d - b.d).map(z => z.x);
  return { when, left, hide: cfg().hide, list: L };
}
const courses = () => ({ list: (S().courses || []).map((x, i) => ({ i, n: x.n, g: +x.g || 0, ok: !!x.ok })) });
function coursesAdd(items) { const s = S(); s.courses ||= []; for (const x of items || []) { const f = find(String(x.id)); if (!f) continue; const n = f.n.replace(/ (cuite?s?|entier cuit)\b/g, '').trim(), o = s.courses.find(y => y.n === n && !y.ok); if (o) o.g += r0(nb(x.g, 5000)); else s.courses.push({ n, g: r0(nb(x.g, 5000)) }); } C().save(); return courses(); }

/* ---------- passerelle ---------- */
const API = {
  day: a => dayView(+a.t), add: a => add(+a.t, a.meal, a.items), edit: a => edit(+a.t, +a.i, +a.at, +a.g), del: a => edit(+a.t, +a.i, +a.at, 0),
  usual: a => usual(+a.t, String(a.meal)), search: a => ({ list: search(a.q) }), food: a => { const f = find(String(a.id)); return { food: f ? out(f) : null }; }, code: a => byCode(a.code), preview: a => ({ food: out({ ...a.food, id: 'x', src: 'Open Food Facts' }) }), save: a => saveFood(a.food || {}), hide: a => hideFood(String(a.id)), alt: a => alt(a.q),
  water: a => { const s = S(), k = key(+a.t || Date.now()); s.water ||= {}; s.water[k] = clamp((s.water[k] || 0) + (+a.d > 0 ? 1 : -1), 0, 40); C().save(); return { n: s.water[k] }; },
  savemeal: a => { const s = S(), n = String(a.n || '').trim().slice(0, 40), it = (a.items || []).filter(x => find(String(x.id))).map(x => [String(x.id), r0(nb(x.g, 5000))]); if (!n || !it.length) return { ok: false }; (s.nmeals ||= []).unshift({ id: 'm' + Date.now().toString(36), n, it }); C().save(); return { ok: true }; },
  delmeal: a => { const s = S(); s.nmeals = (s.nmeals || []).filter(m => m.id !== a.id); C().save(); return { ok: true }; },
  goal: () => goalView(), setgoal: a => setGoal(a), review: () => review(), apply: a => applyReview(!!a.keep), around: () => around(), recipes: a => recipes(a), courses: () => courses(), coursesadd: a => coursesAdd(a.items),
  coursesok: a => { const x = (S().courses || [])[+a.i]; if (x) { x.ok = !x.ok; C().save(); } return courses(); }, coursesclear: a => { const s = S(); s.courses = a.all ? [] : (s.courses || []).filter(x => !x.ok); C().save(); return courses(); }
};
const WRITES = new Set(['add', 'edit', 'del', 'save', 'hide', 'water', 'savemeal', 'delmeal', 'setgoal', 'apply', 'coursesadd', 'coursesok', 'coursesclear']);
Object.assign(N, { call: (fn, a) => { if (!Object.hasOwn(API, fn)) throw new Error('fonction inconnue'); return API[fn](a || {}); }, writes: fn => WRITES.has(fn), find, day: dayView,
  // l'accueil et la recherche rapide lisent les mêmes chiffres
  full() { const d = dayView(Date.now()); return { kcal: d.kcal, p: d.p, g: d.g, l: d.l, tk: d.tk, tp: d.tp, tg: d.tg, tl: d.tl, water: d.water, rows: d.meals.flatMap(m => m.rows.map(r => ({ n: r.n, e: r.e, g: r.w, kcal: r.kcal, m: m.k }))) }; },
  today() { const d = dayView(Date.now()); return { kcal: d.kcal, p: d.p, tk: d.tk, tp: d.tp }; } });
window.calSummary = () => { try { const n = needs(); return { kcal: n.kcal, p: n.p }; } catch (_) { return { kcal: 0, p: 0 }; } };
}
