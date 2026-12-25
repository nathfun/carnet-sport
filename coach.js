'use strict';
/* Coach, partie calculée (sans IA, sans réseau) : avant la séance, pendant, analyse, suivi et bilan de la semaine.
   Rien n'est inventé : chaque phrase vient des séries notées. Les hausses de charge viennent de PROG.suggest (extras.js), jamais d'ici.
   Les analyses sont recalculées à la demande : même les anciennes séances en ont une, et rien n'est à stocker. */
{
const C = () => window.CARNET, S = () => C().S(), DAY = 864e5;
const num = v => parseFloat(String(v ?? '').replace(',', '.')) || 0, r1 = v => Math.round(v * 10) / 10, r25 = v => Math.round(v / 2.5) * 2.5, fr = v => String(r1(v)).replace('.', ',');
const kindOf = l => l.kind === 'run' ? 'run' : l.kind === 'bike' ? 'bike' : 'gym', gymLog = () => S().log.filter(l => kindOf(l) === 'gym').sort((a, b) => a.start - b.start);
const e1 = x => num(x.kg) * (1 + Math.min(num(x.r) || 1, 12) / 30), work = e => (e?.sets || []).filter(x => x.t !== 'e' && x.ok !== false && num(x.r) > 0), top = L => L.reduce((m, x) => !m || e1(x) > e1(m) ? x : m, null);
const range = t => { const m = String(t || '').match(/(\d+)(?:\s*[-–]\s*(\d+))?/); return m ? [+m[1], +(m[2] || m[1])] : [0, 0]; }, plain = t => /^\d+(?:\s*[-–]\s*\d+)?$/.test(String(t || '').trim());
const pl = (n, w) => `${n} ${w}${n > 1 ? 's' : ''}`, set = x => `${fr(num(x.kg))} kg × ${num(x.r)}`, rest = s => s >= 60 ? `${Math.floor(s / 60)} min${s % 60 ? ' ' + String(s % 60).padStart(2, '0') : ''}` : `${s} s`, low = t => t.charAt(0).toLowerCase() + t.slice(1), short = n => String(n || '').replace(/\s*\(.*?\)/g, '');
const cfg = () => { const c = S().coach || {}; return { tone: ['direct', 'doux', 'tech'].includes(c.tone) ? c.tone : 'direct', before: c.before !== false, during: c.during !== false, after: c.after !== false, sunday: c.sunday !== false, sens: String(c.sens || ''), pref: String(c.pref || ''), next: c.next || {} }; };
const say = (direct, doux, tech) => ({ direct, doux: doux || direct, tech: tech || direct })[cfg().tone];
const d0 = t => { const d = new Date(t); d.setHours(0, 0, 0, 0); return +d; }, addD = (t, n) => { const d = new Date(t); d.setDate(d.getDate() + n); return +d; }, monday = t => { const d = new Date(d0(t)); d.setDate(d.getDate() - (d.getDay() + 6) % 7); return +d; };
const tplEx = (sid, id) => S().program.find(p => p.id === sid)?.ex?.find(e => e.id === id) || S().program.flatMap(p => p.ex || []).find(e => e.id === id);
const occur = (id, before = Infinity) => gymLog().filter(l => l.start < before).map(l => ({ l, w: work((l.ex || []).find(e => e.id === id)) })).filter(x => x.w.length);

/* Repos entre deux séries validées, sans la durée de la série (environ 40 s). Les pauses de plus de 6 minutes ne comptent pas. */
function rests(w) { const L = []; for (let i = 1; i < w.length; i++) if (w[i].at && w[i - 1].at) { const s = (w[i].at - w[i - 1].at) / 1000 - 40; if (s > 5 && s < 360) L.push(s); } if (L.length < 2) return 0; L.sort((a, b) => a - b); return Math.round(L[L.length >> 1] / 5) * 5; }

/* ---------- la prochaine fois, pour un exercice ---------- */
function nextOf(id, sid) {
  const t = tplEx(sid, id), H = occur(id), last = H.at(-1); if (!last) return null;
  const w = last.w, kg = Math.max(...w.map(x => num(x.kg))), [lo, hi] = range(t?.reps), same = w.filter(x => num(x.kg) === kg), avg = same.reduce((a, x) => a + num(x.r), 0) / same.length;
  const up = t && window.PROG?.suggest(t), chosen = cfg().next[id], out = { id, n: String(t?.n || last.l.ex.find(e => e.id === id)?.n || ''), kg, from: kg, reps: lo || Math.round(avg), rest: +t?.rest || 90, why: 'Comme la dernière fois', up: false, down: false };
  if (chosen && chosen.t > last.l.start) return { ...out, kg: chosen.kg, up: chosen.kg > kg, down: chosen.kg < kg, why: chosen.kg === kg ? out.why : 'Conseil appliqué' };
  if (up) return { ...out, kg: up.kg, up: true, why: `Tu as fait ${same.map(x => num(x.r)).join(', ')} à ${fr(kg)} kg` };
  if (lo && kg > 0 && plain(t?.reps) && same.length >= 2 && avg < lo * .75) { const d = kg < 15 ? Math.max(1, kg - 1) : Math.min(kg - 2.5, r25(kg * .92)); return { ...out, kg: r1(d), down: true, why: `${Math.round(avg)} répétitions en moyenne : un peu trop lourd` }; }
  if (hi && kg > 0) out.why = `Vise ${hi} répétitions partout pour monter`;
  return out;
}

/* ---------- analyse d'une séance ---------- */
function analyse(l) {
  const P = [], rows = [], adv = [], hard = ['Épuisé', 'Difficile'].includes(l.feel);
  for (const e of l.ex || []) {
    const w = work(e); if (!w.length) continue; const H = occur(e.id, l.start), prev = H.at(-1), b = top(w), t = tplEx(l.sid, e.id), bestB = H.length ? top(H.map(x => top(x.w))) : null, name = short(e.n), kg = num(b.kg);
    const same = w.filter(x => num(x.kg) === num(w[0].kg) && !x.t), drop = same.length >= 3 ? num(same[0].r) - num(same.at(-1).r) : 0, rs = rests(w), goal = +t?.rest || 0, reps = L => L.reduce((a, x) => a + num(x.r), 0);
    const row = { id: String(e.id), n: String(e.n), w, prev: prev?.w || null, at: prev?.l.start || 0, score: 0 };
    const heavier = bestB && kg > 0 && Math.max(...w.map(x => num(x.kg))) > Math.max(...H.flatMap(x => x.w.map(y => num(y.kg))));
    if (bestB && kg > 0 && e1(b) > e1(bestB) * 1.005) { row.score = 5; P.push({ p: 90 + (heavier ? 5 : 0), k: 'good', id: e.id, t: `${heavier ? 'Nouveau record' : 'Tu n\'as jamais été aussi fort'} : ${low(name)}, ${set(b)}`, s: `Ta force estimée passe de ${fr(e1(bestB))} à ${fr(e1(b))} kg.`, h: heavier ? `${fr(kg)} kg, c'est passé` : `Un cap au ${low(name)}` }); }
    else if (prev && num(top(prev.w).kg) === kg && w.length >= prev.w.length && reps(w) >= reps(prev.w) + 2) { row.score = 3; P.push({ p: 60, k: 'good', id: e.id, t: `${pl(reps(w) - reps(prev.w), 'répétition')} de plus : ${low(name)}`, s: kg ? `À la même charge, ${fr(kg)} kg.` : 'Au poids du corps.', h: 'Tu tiens mieux la charge' }); }
    else if (prev && kg > 0 && !l.deload && !w.some(x => x.deload) && e1(b) < e1(top(prev.w)) * .94) { row.score = 2; P.push({ p: 40, k: 'watch', id: e.id, t: `Un peu moins bien : ${low(name)}`, s: `${set(b)}, contre ${set(top(prev.w))} la dernière fois. Une séance en dessous n'est pas une tendance.`, h: 'Une séance plus dure que d\'habitude' }); }
    if (rs && goal >= 60 && rs < goal * .75 && drop >= 2) { row.score += 2; P.push({ p: 70, k: 'watch', id: e.id, t: `Repos courts : ${low(name)}`, s: `Environ ${rest(rs)} au lieu de ${rest(goal)}. C'est sans doute là que tu perds ${pl(drop, 'répétition')}.`, h: 'La fin a coûté cher' }); adv.push({ k: 'rest', id: e.id, n: name, v: goal, t: `Prendre ${rest(goal)} de repos : ${low(name)}` }); }
    else if (drop >= 3 && !hard) { P.push({ p: 35, k: 'watch', id: e.id, t: `Baisse sur la fin : ${low(name)}`, s: `De ${num(same[0].r)} à ${num(same.at(-1).r)} répétitions. Repose-toi un peu plus, ou commence un peu moins lourd.`, h: 'La fin a coûté cher' }); }
    rows.push(row);
  }
  // hausses méritées : la règle de PROG, appliquée à cette séance précise
  for (const r of rows) { const t = tplEx(l.sid, r.id), [, hi] = range(t?.reps); if (!t || !hi || !plain(t.reps) || hard || l.deload) continue; const kg = num(r.w[0].kg); if (kg > 0 && r.w.length >= (+t.sets || 2) && r.w.every(x => num(x.kg) === kg && num(x.r) >= hi && !x.t && !x.deload)) { const to = r1(kg + (kg < 15 ? 1 : 2.5)); P.push({ p: 50, k: 'up', id: r.id, t: `Prêt à monter : ${low(short(r.n))}`, s: `${r.w.length} × ${hi} à ${fr(kg)} kg sans baisser. La prochaine fois, essaie ${fr(to)} kg.`, h: 'Prêt pour la suite' }); adv.push({ k: 'up', id: r.id, n: short(r.n), v: to, t: `Passer à ${fr(to)} kg : ${low(short(r.n))}` }); } }
  if (hard) P.push({ p: 80, k: 'watch', id: '', t: `Séance ressentie « ${low(l.feel)} »`, s: 'Pas de hausse de charge cette fois. Dors bien et mange assez avant la prochaine.', h: 'Séance dure, mais faite' });
  if (l.deload) P.push({ p: 85, k: 'good', id: '', t: 'Décharge respectée', s: 'Des charges légères cette semaine : ton corps récupère, et tu reviens plus fort.', h: 'Semaine légère, comme prévu' });
  if (!rows.length) return { title: 'Séance enregistrée', points: [], adv: [], rows, main: null };
  P.sort((a, b) => b.p - a.p); const good = P.find(x => x.k === 'good'), watch = P.find(x => x.k === 'watch'), first = P[0], prev = gymLog().filter(x => x.start < l.start && x.sid && x.sid === l.sid).at(-1);
  // au plus trois points, avec au moins une réussite et un axe de travail quand ils existent
  const pick = [...new Set([good, watch, ...P].filter(Boolean))].slice(0, 3);
  if (!pick.length) pick.push({ k: 'good', id: '', t: 'Séance régulière', s: prev ? 'Des charges proches de la dernière fois. La régularité fait le plus gros du travail.' : 'C\'est ta première ici : elle servira de point de départ.' });
  const title = !first ? (prev ? say('Séance solide', 'Bien joué, séance faite', 'Séance stable') : 'Premier passage, base posée') : good?.h && watch?.h && first.p >= 60 && good !== watch && watch.p >= 60 ? `${good.h}. ${watch.h}.` : first.h;
  const main = rows.filter(r => r.prev).sort((a, b) => b.score - a.score || b.w.length - a.w.length)[0] || null;
  return { title, points: pick.map(({ k, id, t, s }) => ({ k, id: String(id), t, s })), adv, rows, main };
}

/* ---------- conseils passés : suivis ou pas ---------- */
function advices(limit = 8) {
  const G = gymLog(), out = [], seen = new Set();
  for (let i = G.length - 1; i >= 0 && out.length < limit && G[i].start > Date.now() - 120 * DAY; i--) for (const a of analyse(G[i]).adv) {
    if (seen.has(a.k + a.id)) continue; seen.add(a.k + a.id); const nx = occur(a.id).find(x => x.l.start > G[i].start); let st = 'wait', s = 'À la prochaine séance';
    if (nx) { if (a.k === 'up') { const kg = Math.max(...nx.w.map(x => num(x.kg))); st = kg >= a.v ? 'ok' : 'no'; s = kg >= a.v ? `${fr(kg)} kg la fois suivante` : `Resté à ${fr(kg)} kg`; } else { const r = rests(nx.w); if (!r) { st = 'wait'; s = 'Pas de temps de repos mesuré depuis'; } else { st = r >= a.v * .85 ? 'ok' : 'no'; s = `Environ ${rest(r)} la fois suivante`; } } }
    out.push({ t: a.t, at: G[i].start, st, s });
  }
  return out.slice(0, limit);
}

/* ---------- avant la séance ---------- */
function before() {
  const ps = (() => { try { return window.VIEWS.plannedToday(); } catch (_) { return []; } })(), p = S().program.find(x => x.id === ps.find(q => q.kind === 'muscu')?.sid); if (!p || !(p.ex || []).length) return null;
  const light = !!window.DELOAD?.active(), N = p.ex.map(e => ({ e, x: nextOf(e.id, p.id) })), known = N.filter(z => z.x && z.x.kg > 0), ups = known.filter(z => z.x.up), downs = known.filter(z => z.x.down), a = ups[0], c = cfg();
  const row = z => ({ n: String(z.e.n), s: z.x.up || z.x.down ? `La dernière fois ${fr(z.x.from)} kg` : z.x.why, v: `${fr(z.x.kg)} kg × ${z.x.reps}`, k: z.x.up ? 'up' : z.x.down ? 'down' : '', why: z.x.why });
  const back = (() => { const l = gymLog().at(-1); return l ? Math.floor((Date.now() - l.start) / DAY) : 0; })();
  let t, s; if (light) { t = 'Séance légère aujourd\'hui'; s = 'Tu es en semaine de décharge : 60 % de tes charges, une série en moins.'; }
  else if (back >= 14 && known.length) { t = 'Reprends en douceur'; s = `${back} jours sans muscu : retire environ 10 % sur les premières séries, puis remonte si tout va bien.`; }
  else if (a) { t = say(`Passe à ${fr(a.x.kg)} kg : ${low(short(a.e.n))}`, `Tu es prêt pour ${fr(a.x.kg)} kg : ${low(short(a.e.n))}`, `${short(a.e.n)} : ${fr(a.x.from)} → ${fr(a.x.kg)} kg`); s = `${a.x.why} la dernière fois.${ups.length > 1 ? ` ${pl(ups.length - 1, 'autre hausse')} dans la séance.` : ''}`; }
  else if (downs[0]) { t = `Allège un peu : ${low(short(downs[0].e.n))}`; s = `${downs[0].x.why}. Mieux vaut des répétitions propres.`; }
  else if (known.length) { const z = known.find(q => plain(q.e.reps)) || known[0], hi = range(z.e.reps)[1]; t = say('Mêmes charges, plus de répétitions', 'On consolide aujourd\'hui', 'Même charge, objectif haut de fourchette'); s = hi ? `Fais ${hi} répétitions sur toutes tes séries (${low(short(z.e.n))}) et tu pourras monter.` : 'Reprends les charges de la dernière fois.'; }
  else { t = 'On trouve tes charges'; s = 'Première fois sur cette séance : commence léger, et monte tant que la série te paraît facile.'; }
  if (c.sens && !light) s += ` Pense à ton point sensible (${low(c.sens)}).`;
  const R = [...ups, ...downs, ...known.filter(z => !z.x.up && !z.x.down)].map(row); return { sid: String(p.id), name: String(p.name || ''), t, s, rows: light ? [] : R.slice(0, 3), all: light ? [] : R };
}

/* ---------- pendant : une phrase, seulement quand elle est utile ---------- */
function during(d) {
  if (!d || !cfg().during || d.back || d.kind === 'pr') return null; const e = d.ex?.[d.cur]; if (!e) return null; const W = e.sets.filter(x => x.t !== 'e'), ok = W.filter(x => x.ok), left = W.length - ok.length, L = ok.at(-1); if (!L) return null;
  const [lo, hi] = plain(e.reps) ? range(e.reps) : [0, 0], kg = num(L.kg), r = num(L.r), H = occur(e.id), best = H.length ? top(H.map(x => top(x.w))) : null, earlier = ok.slice(0, -1), light = L.deload;
  const same = W.find(x => !x.ok), nextKg = same ? num(same.kg) : 0;
  if (best && kg > 0 && !light && e1(L) > e1(best) * 1.005 && !earlier.some(x => e1(x) >= e1(L))) return { k: 'good', t: say('Nouveau record', 'Bravo, c\'est ton record', `Record : ${fr(e1(L))} kg estimés`), s: `${set(L)}, contre ${set(best)} avant.${left ? ` Prends ${rest(Math.max(120, Math.round((+e.rest || 90) * 1.25 / 15) * 15))} avant la suivante.` : ''}` };
  if (!left || light || !lo || !kg) return null;
  if (r < lo * .75 && nextKg >= kg) { const to = kg < 15 ? Math.max(1, kg - 1) : Math.min(kg - 2.5, r25(kg * .92)); return { k: 'watch', t: `Descends à ${fr(to)} kg`, s: `${r} répétitions sur ${lo} prévues : mieux vaut finir tes séries proprement.` }; }
  if (ok.length === 1 && r >= hi + 3 && nextKg <= kg) return { k: 'up', t: `Monte à ${fr(kg + (kg < 15 ? 1 : 2.5))} kg`, s: `${r} répétitions au lieu de ${hi} : cette charge est devenue facile.` };
  const a = ok.at(-2); if (a?.at && L.at && r <= num(a.r) - 2 && num(a.kg) === kg) { const s = (L.at - a.at) / 1000 - 40; if (s > 5 && s < (+e.rest || 90) * .7) return { k: 'watch', t: `Souffle un peu plus : ${rest(+e.rest || 90)}`, s: `Environ ${rest(Math.round(s / 5) * 5)} de repos, et ${pl(num(a.r) - r, 'répétition')} de moins.` }; }
  return null;
}

/* ---------- courses et vélo : une ligne, comparée à ses propres sorties ---------- */
function cardio(l) {
  const run = l.kind === 'run', v = x => run ? (+x.pace || x.sec / x.km) : (+x.kmh || x.km / (x.sec / 3600)), P = S().log.filter(x => x.kind === l.kind && x.start < l.start && +x.km > 0 && +x.sec > 0 && Math.abs(x.km - l.km) <= l.km * .3).slice(-6), mm = s => { s = Math.round(s); return Math.floor(s / 60) + ':' + String(s % 60).padStart(2, '0'); };
  const far = S().log.filter(x => x.kind === l.kind && x.start < l.start).reduce((m, x) => Math.max(m, +x.km || 0), 0); if (far && l.km > far * 1.02) return `Ta plus longue sortie : ${fr(l.km)} km`;
  if (P.length < 2 || !(l.sec > 0)) return run ? 'Course enregistrée' : 'Sortie enregistrée'; const m = P.reduce((a, x) => a + v(x), 0) / P.length, d = run ? m - v(l) : v(l) - m;
  if (run) return d > 5 ? `${Math.round(d)} s/km plus vite que d'habitude` : d < -10 ? `Plus tranquille : ${mm(v(l))}/km` : `Allure régulière : ${mm(v(l))}/km`; return d > .7 ? `${fr(d)} km/h de mieux que d'habitude` : d < -1 ? 'Sortie plus tranquille' : `Rythme habituel : ${fr(v(l))} km/h`;
}

/* ---------- bilan d'une semaine ---------- */
const BIG = new Set(['Dos', 'Pecs', 'Quadriceps', 'Ischios', 'Épaules', 'Fessiers']), ORD = [...BIG];
/* « le dos », « les pecs » : avec le verbe accordé */
const THE = { Dos: 'le dos', Triceps: 'les triceps', Biceps: 'les biceps', Trapèzes: 'les trapèzes' }, the = m => THE[m] || 'les ' + low(m), late = m => the(m).startsWith('le ') ? the(m) + ' est en retard' : the(m) + ' sont en retard';
function week(t) {
  const a = monday(t), b = addD(a, 7), L = S().log.filter(l => l.start >= a && l.start < b), G = L.filter(l => kindOf(l) === 'gym'), goal = Math.max(1, +S().set.goal || 1), run = L.filter(l => l.kind === 'run').reduce((x, l) => x + (+l.km || 0), 0), bike = L.filter(l => l.kind === 'bike').reduce((x, l) => x + (+l.km || 0), 0);
  const cnt = (x, y) => { const m = new Map(); for (const l of S().log) if (l.start >= x && l.start < y && kindOf(l) === 'gym') for (const e of l.ex || []) { const k = C().metaOf(e.id)?.m, n = work(e).length; if (k && n && !['Cardio', 'Mobilité'].includes(k)) m.set(k, (m.get(k) || 0) + n); } return m; };
  // on ne juge que les muscles que la personne travaille : ceux de son programme et des 4 semaines d'avant
  const now = cnt(a, b), old = cnt(addD(a, -28), a), mine = new Set([...now.keys(), ...old.keys(), ...S().program.filter(p => p.kind !== 'pr').flatMap(p => (p.ex || []).map(e => C().metaOf(e.id)?.m))].filter(m => m && !['Cardio', 'Mobilité', 'Avant-bras'].includes(m)));
  const mus = [...mine].map(m => ({ n: m, v: now.get(m) || 0, o: m === 'Dos' || m === 'Pecs' || m === 'Quadriceps' ? 10 : BIG.has(m) ? 8 : 6 })).sort((x, y) => (BIG.has(y.n) - BIG.has(x.n)) || y.v - x.v), lack = mus.filter(m => BIG.has(m.n) && m.v < m.o * .7).sort((x, y) => x.v / x.o - y.v / y.o || ORD.indexOf(x.n) - ORD.indexOf(y.n)), over = Date.now() >= addD(b, -1); // dimanche compris
  let prot = 0, pd = 0; try { const st = window.NUTRI?.call('stats', { n: 30 }); const D = (st?.days || []).filter(d => d.t >= a && d.t < b && d.ok); pd = D.length; if (pd >= 3) prot = Math.round(D.reduce((x, d) => x + d.p, 0) / pd); } catch (_) {}
  const prs = [...new Set(G.flatMap(l => l.prs || []))], n = G.length, W = over ? lack[0] : null, best = [...mus].filter(m => m !== W).sort((x, y) => y.v - x.v)[0];
  const title = !over ? `${pl(n, 'séance')} sur ${goal} pour l'instant` : !L.length ? 'Semaine de pause' : n >= goal && !W ? say('Semaine pleine', 'Superbe semaine', 'Objectif et volume atteints') : n >= goal ? `${say('Bonne semaine', 'Belle semaine', 'Fréquence atteinte')}, mais ${late(W.n)}` : n ? `${pl(n, 'séance')} sur ${goal} prévues` : 'Du cardio, mais pas de muscu';
  const T = []; if (prs.length) T.push(`${pl(prs.length, 'record')} : ${prs.slice(0, 3).map(short).map(low).join(', ')}.`);
  if (W && n) T.push(`${W.n} : ${pl(W.v, 'série')}${best && best.v > W.v ? `, contre ${best.v} pour ${the(best.n)}` : ''}. Le repère est d'environ ${W.o} séries par semaine.`); else if (n && over) T.push('Tes muscles principaux ont tous eu assez de travail.');
  if (prot) T.push(`${prot} g de protéines par jour en moyenne, sur ${pd} jours notés.`); if (!L.length) T.push('Ça arrive. Une seule séance cette semaine suffit pour relancer la machine.');
  // propositions pour la semaine qui suit, seulement sur le dernier bilan
  const props = [], cur = a >= addD(monday(Date.now()), -7);
  if (cur) {
    const from = d0(Date.now()), days = []; for (let i = b > Date.now() ? 1 : 0; i < 8 && days.length < 7; i++) days.push(addD(from, i)); const busy = t2 => { try { return window.VIEWS.plansAll(t2); } catch (_) { return []; } };
    if (W) { const planned = new Set(days.flatMap(x => busy(x).map(p => p.sid))), c = S().program.filter(p => p.kind !== 'pr' && !planned.has(p.id)).map(p => ({ p, n: (p.ex || []).filter(e => C().metaOf(e.id)?.m === W.n).reduce((x, e) => x + (+e.sets || 3), 0) })).filter(x => x.n >= 3).sort((x, y) => y.n - x.n)[0], day = days.find(x => x > Date.now() - DAY && !busy(x).length); if (c && day) props.push({ k: 'plan', sid: String(c.p.id), d: day, t: `Ajouter ${c.p.name} ${new Date(day).toLocaleDateString('fr-FR', { weekday: 'long' })}`, s: `${pl(c.n, 'série')} pour ${the(W.n)}`, on: true }); }
    if (window.DELOAD?.due?.()) props.push({ k: 'deload', sid: '', d: 0, t: 'Faire une semaine légère', s: `${window.DELOAD.cfg().every} semaines d'affilée : charges à 60 %, une série en moins`, on: false });
  }
  return { at: a, to: addD(a, 6), title, over, sessions: n, goal, run: r1(run), bike: r1(bike), prot, mus: mus.slice(0, 8), text: T.join(' '), props };
}

/* ---------- passerelle ---------- */
const hist = () => { const L = S().log.slice().sort((a, b) => b.start - a.start).slice(0, 60).map(l => { const k = kindOf(l); return { id: String(l.id), k, at: +l.start, t: k === 'gym' ? S().coachIA?.day?.[String(l.id)]?.t || analyse(l).title : cardio(l), s: k === 'gym' ? `${l.name || 'Séance'}${l.prs?.length ? ` · ${pl(l.prs.length, 'record')}` : ''}` : `${l.name || (k === 'run' ? 'Course' : 'Vélo')} · ${fr(+l.km || 0)} km` }; });
  const now = monday(Date.now()), first = L.at(-1)?.at || Date.now(); for (let i = 1; i <= 10; i++) { const t = addD(now, -7 * i); if (addD(t, 7) < first) break; const w = week(t); if (w.sessions || w.run || w.bike) L.push({ id: 'w' + t, k: 'week', at: addD(t, 7) - 1, t: S().coachIA?.week?.[String(w.at)]?.t || w.title, s: `Bilan · ${pl(w.sessions, 'séance')}${w.run ? `, ${fr(w.run)} km` : ''}` }); } return L.sort((a, b) => b.at - a.at); };
function follow() {
  const m = new Map(); for (const l of gymLog().filter(l => l.start > Date.now() - 180 * DAY)) for (const e of l.ex || []) { const b = top(work(e)); if (b && num(b.kg) > 0) { const x = m.get(e.id) || { n: e.n, L: [] }; x.L.push({ t: l.start, v: r1(e1(b)) }); m.set(e.id, x); } }
  const c = [...m.values()].filter(x => x.L.length >= 4).sort((a, b) => b.L.length - a.L.length)[0]; return { graph: c ? { n: String(c.n), pts: c.L.slice(-16), d: r1(c.L.at(-1).v - c.L.slice(-16)[0].v) } : null, adv: advices(6), hist: hist() };
}
const chart = m => m ? { n: short(m.n), kg: fr(num(top(m.w).kg)), pkg: fr(num(top(m.prev).kg)), at: m.at, now: m.w.slice(0, 6).map(x => num(x.r)), old: m.prev.slice(0, 6).map(x => num(x.r)) } : null;
/* Ce que « Appliquer » changerait vraiment : une charge plus basse, ou un repos plus long dans le modèle. Les hausses sont déjà automatiques. */
function changes(l, a) { const out = [], c = cfg().next; for (const e of l.ex || []) { const t = tplEx(l.sid, e.id), n = t && nextOf(e.id, l.sid); if (n?.down && !(c[e.id]?.t > l.start)) out.push({ k: 'kg', id: e.id, v: n.kg }); } for (const x of a.adv) if (x.k === 'rest') { const t = tplEx(l.sid, x.id), v = Math.round((x.v * 1.15) / 15) * 15; if (t && +t.rest < v && !(S().coach?.rest?.[x.id] > l.start)) out.push({ k: 'rest', id: x.id, v }); } return out; }
function dayView(id, raw) {
  const l = S().log.find(x => String(x.id) === String(id)); if (!l) throw new Error('Séance introuvable'); const k = kindOf(l), min = Math.max(1, Math.round(((l.end || l.start) - l.start) / 6e4));
  if (k !== 'gym') return { id: String(l.id), k, name: String(l.name || ''), at: +l.start, min, title: cardio(l), points: [], chart: null, next: [], todo: 0, latest: false };
  const a = analyse(l), latest = !gymLog().some(x => x.start > l.start && x.sid === l.sid && l.sid), ch = latest ? changes(l, a) : [], rst = new Map(ch.filter(x => x.k === 'rest').map(x => [x.id, x.v]));
  const next = latest ? (l.ex || []).map(e => nextOf(e.id, l.sid)).filter(x => x && x.kg > 0).slice(0, 8).map(x => ({ n: x.n, s: rst.has(x.id) ? `Même charge, ${rest(rst.get(x.id))} de repos` : x.up ? `+ ${fr(x.kg - x.from)} kg` : x.down ? `− ${fr(x.from - x.kg)} kg, pour finir tes séries` : x.why, v: `${fr(x.kg)} kg × ${x.reps}`, k: x.up ? 'up' : x.down ? 'down' : '' })) : [];
  const ia = raw ? null : S().coachIA?.day?.[String(l.id)]; // texte écrit par l'IA, s'il existe ; les chiffres restent ceux de l'app
  return { id: String(l.id), k, name: String(l.name || 'Séance'), sid: String(l.sid || ''), at: +l.start, min, ia: !!ia, follow: ia ? ia.f : '', title: ia ? ia.t : a.title, points: ia ? ia.p.map(p => ({ k: p.k, id: '', t: p.t, s: p.s })) : a.points, chart: chart(a.main), next, todo: ch.length, latest };
}
function apply(id) { const l = S().log.find(x => String(x.id) === String(id)); if (!l) throw new Error('Séance introuvable'); const s = S(), ch = changes(l, analyse(l)); s.coach = { ...(s.coach || {}) }; s.coach.next = { ...(s.coach.next || {}) }; s.coach.rest = { ...(s.coach.rest || {}) };
  for (const x of ch) { if (x.k === 'kg') s.coach.next[x.id] = { kg: x.v, t: Date.now() }; else { for (const p of s.program) for (const e of p.ex || []) if (e.id === x.id && p.id === l.sid) e.rest = x.v; s.coach.rest[x.id] = Date.now(); } } if (ch.length) C().save(); return dayView(id); }
function act(a) { const s = S(), L = Array.isArray(a.list) ? a.list : []; let n = 0; for (const x of L.slice(0, 5)) { if (x.k === 'deload') { window.DELOAD?.start(); n++; } if (x.k === 'plan' && s.program.some(p => String(p.id) === String(x.sid))) { const d = new Date(+x.d); if (!(+d >= d0(Date.now()) && +d < Date.now() + 15 * DAY)) continue; (s.plans ||= []).push({ id: 'p_c' + Date.now().toString(36) + n, kind: 'muscu', sid: String(x.sid), name: '', days: [d.getDay()], repeat: 'once', date: d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0'), moment: 'apm' }); n++; } } if (n) C().save(); return { ok: true, n }; }
/* Les baisses annoncées sur la carte d'accueil sont reprises quand la personne lance la séance depuis cette carte. */
function take(sid) { const s = S(), p = s.program.find(x => String(x.id) === String(sid)); if (!p) throw new Error('Séance introuvable'); if (window.DELOAD?.active()) return { ok: true }; const c = { ...(s.coach || {}), next: { ...(s.coach?.next || {}) } }; let n = 0; for (const e of p.ex || []) { const x = nextOf(e.id, p.id); if (x?.down) { c.next[e.id] = { kg: x.kg, t: Date.now() }; n++; } } if (n) { s.coach = c; C().save(); } return { ok: true }; }
/* ---------- fin de séance (pour tout le monde, avec ou sans Premium) ---------- */
const FEEL = ['Épuisé', 'Difficile', 'Correct', 'En forme', 'Au top'];
function end(id, test) {
  const s = S(), l = s.log.find(x => String(x.id) === String(id)); if (!l) throw new Error('Séance introuvable'); const prev = l.sid ? s.log.filter(x => x.sid === l.sid && x.start < l.start).at(-1) : null, st = C().streak?.() || { n: 0, ok: false }, won = +l.end - 6e4;
  const meal = (() => { try { return window.NUTRI?.afterWorkout() || null; } catch (_) { return null; } })();
  const rec = record(l);
  return { rec, ...proposal(String(l.id), rec, ['free', 'after', 'record'].includes(test) ? test : ''), id: String(l.id), name: String(l.name || 'Séance'), min: Math.max(1, Math.round((l.end - l.start) / 6e4)), sets: (l.ex || []).reduce((a, e) => a + work(e).length, 0), vol: Math.round(+l.vol || 0), diff: prev ? Math.round((+l.vol || 0) - (+prev.vol || 0)) : 0, prs: [...new Set(l.prs || [])].map(String), flame: +st.n || 0, week: !!st.ok, feel: String(l.feel || ''), feels: FEEL,
    badges: (window.BADGES2 || []).filter(b => +(s.badges?.[b.id] || 0) >= Math.max(won, Date.now() - 12 * 36e5)).map(b => String(b.n)).slice(0, 4), meal: meal ? { i: +meal.i, n: String(meal.n), items: String(meal.items), kcal: +meal.kcal || 0, p: +meal.p || 0 } : null };
}
/* ---------- sans Premium : 3 analyses offertes, puis une proposition au bon moment ----------
   L'analyse est calculée ici : l'offrir ne coûte rien. Le compte est rangé avec les données de la personne, donc il suit son compte.
   Une proposition par semaine au plus, jamais tant qu'il reste une analyse offerte. */
const GIFTS = 3, gifts = () => { const o = S().offert || {}; return { ids: Array.isArray(o.ids) ? o.ids.map(String) : [], at: +o.at || 0, on: String(o.on || ''), end: !!o.end }; };
/* Le record le plus net de la séance : la charge la plus lourde, celle d'avant, et la force estimée. */
function record(l) {
  let m = null; const P = new Set((l.prs || []).map(String));
  for (const e of l.ex || []) {
    const w = work(e); if (!P.has(String(e.n)) || !w.length) continue; const kg = Math.max(...w.map(x => num(x.kg))), old = occur(e.id, l.start).flatMap(x => x.w), was = Math.max(0, ...old.map(x => num(x.kg))); if (!(kg > 0)) continue;
    const g = was > 0 ? kg / was : 1, est = Math.round(e1(top(w))), before = old.length ? Math.round(e1(top(old))) : 0; if (!m || g > m.g) m = { g, n: short(e.n), kg: r1(kg), old: was > 0 && was < kg ? r1(was) : 0, r: Math.max(...w.filter(x => num(x.kg) === kg).map(x => num(x.r))), e: est, oe: before < est ? before : 0 };
  }
  if (m) delete m.g; return m;
}
function proposal(id, rec, test) {
  if (test) return { left: test === 'free' ? GIFTS : 0, used: false, offer: test === 'free' ? '' : test };
  const o = gifts(), used = o.ids.includes(id), left = Math.max(0, GIFTS - o.ids.length), ok = !used && !left && (o.on === id || Date.now() - o.at > 7 * DAY);
  return { left, used, offer: !ok ? '' : rec ? 'record' : !o.end || o.on === id ? 'after' : '' };
}
function free(a) {
  if (a.reset) { delete S().offert; C().save(); return { left: GIFTS, used: false }; }
  const id = String(a.id), o = gifts(); if (a.use && !o.ids.includes(id) && o.ids.length < GIFTS && S().log.some(x => String(x.id) === id && kindOf(x) === 'gym')) { o.ids.push(id); S().offert = o; C().save(); }
  return { left: Math.max(0, GIFTS - o.ids.length), used: o.ids.includes(id) };
}
function offered(a) { const o = gifts(); S().offert = { ...o, at: o.on === String(a.id) ? o.at : Date.now(), on: String(a.id), end: o.end || a.k === 'after' }; C().save(); return { ok: true }; }
/* Pour revoir l'écran de fin depuis la page de test : la dernière séance, et la dernière avec un record. */
const samples = () => { const G = gymLog(); return { last: String(G.at(-1)?.id || ''), rec: String(G.filter(l => record(l)).at(-1)?.id || '') }; };
function feel(a) { const l = S().log.find(x => String(x.id) === String(a.id)); if (!l || !FEEL.includes(a.feel)) throw new Error('Demande invalide'); l.feel = a.feel; C().save(); return { ok: true }; }
function eat(i) { const m = window.NUTRI?.afterWorkout(); if (!m || m.i !== +i) throw new Error('Repas introuvable'); window.NUTRI.ate(m.i); C().save(); return { ok: true }; }
const me = () => { const c = cfg(); return { tone: c.tone, before: c.before, during: c.during, after: c.after, sunday: c.sunday, sens: c.sens, pref: c.pref, obj: String(S().set.obj || ''), salle: window.SALLE?.name?.() || '', goal: +S().set.goal || 1 }; };
function setMe(a) { const s = S(), c = s.coach = { ...(s.coach || {}) }; for (const k of ['before', 'during', 'after', 'sunday']) if (typeof a[k] === 'boolean') c[k] = a[k]; if (['direct', 'doux', 'tech'].includes(a.tone)) c.tone = a.tone; for (const k of ['sens', 'pref']) if (typeof a[k] === 'string') c[k] = a[k].trim().slice(0, 160); if (typeof a.obj === 'string') { const t = a.obj.trim().slice(0, 200); if (t) s.set.obj = t; else delete s.set.obj; } C().save(); return me(); }
function home() { const c = cfg(), G = gymLog(), l = G.at(-1), w = new Date().getDay(), t = w === 0 ? Date.now() : addD(monday(Date.now()), -7), wk = week(t); return { brief: c.before ? before() : null, last: l ? { id: String(l.id), t: S().coachIA?.day?.[String(l.id)]?.t || analyse(l).title, name: String(l.name || 'Séance'), at: +l.start } : null, week: c.sunday && (w === 0 || w <= 2) && (wk.sessions || wk.run || wk.bike) ? { at: wk.at, t: wk.title } : null }; }
const API = { coachhome: home, coachday: a => dayView(a.id, a.raw), coachapply: a => apply(a.id), coachfollow: follow, coachweek: a => { const w = week(+a.t || Date.now()), x = S().coachIA?.week?.[String(w.at)]; return { ...w, ia: !!x, ...(x ? { title: x.t, text: x.x } : {}) }; }, coachdo: act, coachtake: a => take(a.sid), coachend: a => end(a.id, a.test), coachfree: free, coachoffer: offered, coachsamples: samples, coachfeel: feel, coachmeal: a => eat(a.i), coachme: me, coachset: setMe, coachclear: () => { delete S().coach; C().save(); return me(); } };
const W = new Set(['coachfree', 'coachoffer', 'coachapply', 'coachdo', 'coachtake', 'coachfeel', 'coachmeal', 'coachset', 'coachclear']);
window.COACH = { call: (fn, a) => { if (!Object.hasOwn(API, fn)) throw new Error('fonction inconnue'); return API[fn](a || {}); }, writes: fn => W.has(fn), during, analyse, next: nextOf, load: id => { const c = cfg().next[id], l = occur(id).at(-1); return c && (!l || c.t > l.l.start) ? c.kg : null; } };
}
