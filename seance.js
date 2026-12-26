/* Corriger ou supprimer une séance déjà enregistrée. Une seule porte d'entrée : l'app iPhone (natif) et l'ancien journal web passent par ici.
   Records, volume, semaines de suite et condition physique se recalculent à partir du journal. */
(() => {
const C = () => window.CARNET, S = () => C().S(), num = v => parseFloat(String(v ?? '').replace(',', '.')) || 0;
const cardio = l => l.kind === 'run' || l.kind === 'bike', find = id => S().log.find(x => String(x.id) === String(id));
const imported = l => !!l.health || ['file', 'strava', 'health'].includes(l.src);
const volume = L => (L || []).reduce((a, e) => a + e.sets.filter(s => s.t !== 'e').reduce((b, s) => b + num(s.kg) * num(s.r) + (s.d || []).reduce((c, p) => c + num(p.kg) * num(p.r), 0), 0), 0);
/* L'empreinte de ce qui se modifie : si la séance a changé ailleurs pendant la correction, on ne l'écrase pas. */
const mark = l => { let h = 5381; for (const c of JSON.stringify([l.name, l.start, l.end, l.note, l.km, l.ex])) h = (h * 33 ^ c.charCodeAt(0)) >>> 0; return String(h); };

/* Les records battus à chaque séance, relus dans l'ordre : ils dépendent de toutes les séances d'avant. */
function records(log) {
  const best = new Map();
  return log.map(l => {
    if (!l.ex?.length) return l;
    const prs = [], tops = [];
    for (const e of l.ex) { const kg = Math.max(0, ...e.sets.filter(s => s.t !== 'e').map(s => num(s.kg))); if (best.has(e.id) && kg > best.get(e.id)) prs.push(e.n); if (kg > 0) tops.push([e.id, kg]); }
    for (const [id, kg] of tops) best.set(id, Math.max(best.get(id) || 0, kg));
    return JSON.stringify(l.prs || []) === JSON.stringify(prs) ? l : { ...l, prs };
  });
}
/* Une sortie supprimée peut revenir sous un autre nom (Apple Santé, Strava) : on retient aussi son heure, parmi les suppressions synchronisées. */
const trace = l => '@' + l.kind + ':' + l.start;
const erased = (l, del = S()._ldel) => (del || []).some(x => { const m = /^@(run|bike):(\d+)$/.exec(x); return m && m[1] === l.kind && Math.abs(m[2] - l.start) < 120000; });

/* Remplace une séance, ou la retire si « next » est vide. Tout ou rien : sans place sur l'appareil, rien ne change. */
function commit(old, next) {
  const c = C(), s = S(), log = s.log, del = s._ldel, best = s.best, coach = s.coach, day = s.coachIA?.day?.[old.id], top = () => { s.best = 0; try { return c.bestStreak?.().n || 0; } finally { s.best = best; } };
  const before = top(), rest = log.filter(x => x.id !== old.id);
  s.log = records([...rest, ...(next ? [next] : [])].sort((a, b) => a.start - b.start));
  if (!next) s._ldel = [...new Set([...(del || []), old.id, ...(cardio(old) && !rest.some(x => x.kind === old.kind && Math.abs(x.start - old.start) < 120000) ? [trace(old)] : [])])];
  // le record de semaines de suite ne baisse que s'il venait de cette séance
  const after = top(); if (after < before && best === before) s.best = after;
  // une charge conseillée à la suite de cette séance n'a plus de sens si l'exercice a changé
  const ids = (old.ex || []).filter(e => JSON.stringify(e.sets) !== JSON.stringify(next?.ex?.find(x => x.id === e.id)?.sets)).map(e => e.id).filter(id => coach?.next?.[id]?.t >= old.start && !rest.some(x => x.start > old.start && (x.ex || []).some(e => e.id === id)));
  if (ids.length) s.coach = { ...coach, next: Object.fromEntries(Object.entries(coach.next).filter(([id]) => !ids.includes(id))) };
  // l'analyse écrite par le coach parlait de l'ancienne version
  if (day && (!next || JSON.stringify(old.ex) !== JSON.stringify(next.ex))) delete s.coachIA.day[old.id];
  if (c.save() === false) {
    s.log = log; s._ldel = del; s.best = best; s.coach = coach; if (day) s.coachIA.day[old.id] = day; c.save();
    throw new Error("Plus assez de place sur l'appareil. Rien n'a été modifié.");
  }
  c.refreshRec();
}
function done() { C().render(); window.SYNC?.run?.(); }

function get(id) {
  const l = find(id); if (!l) throw new Error('Séance introuvable.');
  return { id: String(l.id), v: mark(l), name: String(l.name || 'Séance'), kind: cardio(l) ? l.kind : 'gym', start: +l.start, minutes: Math.max(1, Math.round(((l.end || l.start) - l.start) / 6e4)), note: String(l.note || ''), km: num(l.km), locked: imported(l), strava: !!l.strava,
    ex: (l.ex || []).map((e, i) => ({ k: i, id: String(e.id), n: String(e.n || C().allEx().get(e.id)?.n || 'Exercice'), sets: (e.sets || []).map((s, j) => ({ k: j, t: ['e', 'd', 'f'].includes(s.t) ? s.t : '', kg: num(s.kg), r: Math.round(num(s.r)), d: (s.d || []).map(p => ({ kg: num(p.kg), r: Math.round(num(p.r)) })) })) })) };
}
const kgOf = v => Math.min(2000, Math.max(0, Math.round(num(v) * 100) / 100)), repsOf = v => Math.min(9999, Math.max(0, Math.round(num(v))));
function save(a) {
  const l = find(a.id); if (!l) throw new Error('Cette séance a été supprimée ailleurs.');
  if (mark(l) !== String(a.v)) throw new Error('Cette séance a changé entre-temps. Ferme et rouvre-la avant de la modifier.');
  const x = { ...l }, name = String(a.name || '').trim().slice(0, 80), note = String(a.note || '').trim().slice(0, 2000);
  if (!name) throw new Error('Donne un nom à la séance.');
  if (name !== String(l.name || 'Séance')) x.name = name;
  if (note !== String(l.note || '')) x.note = note;
  if (!cardio(l)) {
    const L = (Array.isArray(a.ex) ? a.ex : []).map(e => {
      const o = Number.isInteger(e.k) ? l.ex?.[e.k] : null, from = o && String(o.id) === String(e.id) ? o : null, lib = from ? null : C().allEx().get(String(e.id)); if (!from && !lib) throw new Error('Exercice introuvable.');
      const sets = (Array.isArray(e.sets) ? e.sets : []).map(s => {
        const was = from && Number.isInteger(s.k) ? from.sets[s.k] : null, z = { ...(was || {}), kg: kgOf(s.kg), r: repsOf(s.r) }; delete z.t; delete z.d;
        if (['e', 'd', 'f'].includes(s.t)) z.t = s.t; const d = s.t === 'd' ? (s.d || []).map(p => ({ kg: kgOf(p.kg), r: repsOf(p.r) })).filter(p => p.kg || p.r) : []; if (d.length) z.d = d;
        return z;
      });
      return { ...(from || { id: lib.id, n: lib.n }), sets };
    }).filter(e => e.sets.length);
    if (l.ex?.length && !L.length) throw new Error('Garde au moins une série, ou supprime la séance.');
    const plain = L2 => JSON.stringify((L2 || []).map(e => [e.id, e.sets.map(s => [s.t || '', num(s.kg), num(s.r), (s.d || []).map(p => [num(p.kg), num(p.r)])])]));
    if (plain(L) !== plain(l.ex)) { x.ex = L; x.vol = volume(L); delete x.watchLayout; }
  }
  // les horaires et les mesures d'une sortie importée restent ceux de la montre
  if (!imported(l)) {
    const was = Math.max(1, Math.round(((l.end || l.start) - l.start) / 6e4)), min = Math.round(num(a.minutes)), start = +a.start;
    if (!(start > 0)) throw new Error('Vérifie la date.'); if (!(min >= 1 && min <= 1440)) throw new Error('Vérifie la durée.');
    // le sélecteur donne la minute : sans changement, les secondes d'origine restent
    const gap = Math.floor(start / 6e4) === Math.floor(l.start / 6e4) ? 0 : start - l.start; if (gap && start > Date.now()) throw new Error('La séance ne peut pas être dans le futur.');
    if (gap || min !== was) {
      x.start = l.start + gap; x.end = min === was ? (l.end || l.start) + gap : x.start + min * 6e4;
      if (gap && l.pulse) x.pulse = l.pulse.map(([t, ...r]) => [t + gap, ...r]);
      if (gap && x.ex) x.ex = x.ex.map(e => ({ ...e, sets: e.sets.map(s => s.at ? { ...s, at: s.at + gap } : s) }));
    }
    if (cardio(l)) {
      const km = Math.round(num(a.km) * 1000) / 1000; if (km < 0 || km > 2000) throw new Error('Vérifie la distance.');
      if (km !== num(l.km) || min !== was) { const sec = min === was && l.sec ? l.sec : min * 60; x.km = km; x.sec = sec; if (l.kind === 'run') x.pace = km ? Math.round(sec / km) : 0; else x.kmh = Math.round(km * 36000 / sec) / 10; }
    }
  }
  if (JSON.stringify(x) === JSON.stringify(l)) return { ok: true };
  x.editedAt = Date.now(); commit(l, x); done(); return { ok: true };
}
async function remove(id) {
  const l = find(id); if (!l) return { ok: true }; // déjà supprimée sur un autre appareil
  const ph = (l.pub?.ph || []).map(String); commit(l, null); done();
  // le tracé GPS part avec la sortie
  if (cardio(l)) try { const m = C().media; await m.ready(); const L = await m.list('act:' + l.id); if (L.length) await m.tx(st => { for (const x of L) st.delete(x.k); }, true); } catch (_) { }
  return { ok: true, ph }; // photos publiées, à retirer du serveur
}
const FN = { seanceget: a => get(a.id), seancesave: save, seancedel: a => remove(a.id) };
window.SEANCE = { commit, erased, writes: f => f === 'seancesave' || f === 'seancedel', call: (f, a) => { if (!FN[f]) throw new Error('Action inconnue.'); return FN[f](a || {}); } };
})();
