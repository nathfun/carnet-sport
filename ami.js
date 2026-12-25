/* Refaire la séance d'un ami : ses exercices, avec mes charges à moi, reprises de mes dernières séances. */
(() => {
const C = () => window.CARNET, S = () => C().S(), num = v => parseFloat(String(v ?? '').replace(',', '.')) || 0;
const flat = n => String(n || '').toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/[^a-z0-9]+/g, ' ').trim();
/* Son exercice, chez moi : même identifiant s'il vient de la bibliothèque, sinon le même nom. */
function local(e) {
  const all = C().allEx(), id = String(e.i || ''); if (id && !/^c_/.test(id) && all.has(id)) return all.get(id);
  const n = flat(e.n); for (const x of all.values()) if (flat(x.n) === n) return x;
  return null;
}
const reps = s => { const r = (s || []).map(x => Math.round(num(x.r))).filter(x => x > 0), a = Math.min(...r), b = Math.max(...r); return !r.length ? '' : a === b ? String(a) : a + '-' + b; };
function rows(L) {
  return (Array.isArray(L) ? L : []).slice(0, 15).filter(e => e && String(e.n || '').trim()).map(e => {
    const x = local(e), last = x ? (C().lastSets(x.id) || []).filter(s => s.t !== 'e' && num(s.r) > 0) : [], sets = Math.min(12, Math.max(1, (e.s || []).length || Math.round(num(e.sets)) || x?.sets || 3));
    return { id: x ? String(x.id) : '', n: String(x?.n || e.n).slice(0, 60), sets, reps: reps(e.s) || String(x?.reps || '10'), rest: +x?.rest || 90,
      his: Math.max(0, ...(e.s || []).map(s => num(s.kg))), mine: Math.max(0, ...last.map(s => num(s.kg))), done: last.length > 0 };
  });
}
function add(a) {
  const L = rows(a.exos); if (!L.length) throw new Error('Cette séance n\'a pas d\'exercices.');
  const ex = L.map(r => {
    // Exercice inventé par l'ami et inconnu ici : il est créé, avec son nom.
    if (!r.id) { r.id = 'c_' + Date.now().toString(36) + Math.random().toString(36).slice(2, 6); S().lib.push({ id: r.id, n: r.n, sets: r.sets, reps: r.reps, rest: r.rest, m: '', eq: '' }); }
    return { id: r.id, n: r.n, sets: r.sets, reps: r.reps, rest: r.rest };
  });
  const who = String(a.who || '').trim().slice(0, 20), base = String(a.name || 'Séance').trim().slice(0, 40) || 'Séance', id = 's_' + Date.now().toString(36);
  S().program.push({ id, name: base, sub: who ? 'La séance de ' + who : '', kind: '', ex }); C().save(); C().render?.();
  return { id, n: ex.length, sets: ex.reduce((t, e) => t + e.sets, 0) };
}
/* Les semaines validées, pour la carte à partager. */
function weeks() {
  const W = 7 * 864e5, d = new Date(); d.setHours(0, 0, 0, 0); d.setDate(d.getDate() - (d.getDay() + 6) % 7); const out = [];
  for (let i = 7; i >= 0; i--) { const a = new Date(d); a.setDate(a.getDate() - 7 * i); const b = new Date(a); b.setDate(b.getDate() + 7); out.push(S().log.filter(l => l.start >= +a && l.start < +b).length); }
  return out;
}
const top = l => { let b = null; for (const e of l.ex || []) for (const s of e.sets || []) { const kg = num(s.kg); if (s.t !== 'e' && kg > 0 && (!b || kg > b.kg)) b = { n: e.n, kg, r: Math.round(num(s.r)) }; } return b; };
function card(a) {
  const l = S().log.find(x => String(x.id) === String(a.id)); if (!l) throw new Error('Séance introuvable.');
  const ex = (l.ex || []).filter(e => (e.sets || []).some(s => s.t !== 'e')), pr = ex.find(e => (l.prs || []).includes(e.n));
  let rec = null; if (pr) { const b = top({ ex: [pr] }); if (b) { let old = 0; for (const x of S().log) if (x.start < l.start) for (const e of x.ex || []) if (e.id === pr.id) for (const s of e.sets || []) if (s.t !== 'e') old = Math.max(old, num(s.kg)); rec = { ...b, old }; } }
  return { id: String(l.id), name: String(l.name || 'Séance'), at: +l.start, min: Math.max(1, Math.round(((l.end || l.start) - l.start) / 60000)), sets: ex.reduce((t, e) => t + e.sets.filter(s => s.t !== 'e').length, 0), nex: ex.length, vol: Math.round(num(l.vol)),
    best: top(l), rec, streak: C().streak().n, weeks: weeks() };
}
const fns = { amiprep: a => ({ rows: rows(a.exos) }), amiadd: add, amicard: card };
window.AMI = { call: (fn, a) => { if (!fns[fn]) throw new Error('Fonction inconnue'); return fns[fn](a || {}); }, writes: fn => fn === 'amiadd' };
})();
