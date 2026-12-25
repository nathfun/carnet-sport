/* Braize Solo : reprise des séances de l'ancienne app solo, lues sur son serveur (jamais modifié).
   Rien n'est écrit avant l'accord de la personne, rien n'est doublé, et la reprise peut être annulée. */
(() => {
const C = () => window.CARNET, S = () => C().S();
const cardio = l => l.kind === 'run' || l.kind === 'bike';
const kind = l => cardio(l) ? l.kind : 'gym';
const day = t => new Date(t).toDateString();
/* Ce qui a été soulevé, série par série : deux séances identiques ont la même empreinte. */
const print = l => (l.ex || []).map(e => e.id + ':' + (e.sets || []).map(s => s.kg + 'x' + s.r).join(',')).join('|');
/* Range chaque ancienne séance : à ajouter, déjà là, effacée exprès, ou trop ressemblante pour décider seul. */
function compare(now, old, erased = []) {
  const ids = new Set(now.map(l => String(l.id))), from = new Set(now.map(l => l.from).filter(Boolean)), gone = new Set(erased.map(String)), seen = new Set();
  const out = { add: [], same: [], gone: [], doubt: [] };
  for (const l of old) {
    const id = String(l?.id || ''); if (!id || !(+l.start > 0) || seen.has(id)) continue; seen.add(id);
    if (ids.has(id) || from.has(id)) { out.same.push(l); continue; }
    if (gone.has(id)) { out.gone.push(l); continue; }
    const peers = now.filter(x => kind(x) === kind(l));
    if (cardio(l)) { (peers.some(x => Math.abs(x.start - l.start) < 120000) ? out.same : out.add).push(l); continue; }
    const p = print(l), near = x => Math.abs(x.start - l.start) < 15 * 60e3;
    if (peers.some(x => near(x) && print(x) === p)) out.same.push(l);
    else if (peers.some(x => near(x) || (day(x.start) === day(l.start) && (x.name === l.name || print(x) === p)))) out.doubt.push(l);
    else out.add.push(l);
  }
  return out;
}
const count = L => ({ n: L.length, gym: L.filter(l => !cardio(l)).length, run: L.filter(l => l.kind === 'run').length, bike: L.filter(l => l.kind === 'bike').length });

let old = null;
const state = () => ({ done: S().soloImp?.n || 0 });
async function check() {
  if (!window.SYNC?.on()) throw new Error("Connecte-toi d'abord à ton compte.");
  await window.SYNC.run(); // comparer avec l'état le plus récent du compte
  const r = await window.SYNC.api('/solo/log', { method: 'POST' }), j = await r.json().catch(() => ({}));
  if (!r.ok || !Array.isArray(j.log)) throw new Error(r.status === 404 && !j.why ? "Le serveur de Braize doit d'abord être mis à jour." : j.error || 'Réessaie dans un moment.');
  old = j; const c = compare(S().log, old.log, S()._ldel || []);
  return { ...state(), add: count(c.add), same: c.same.length, gone: c.gone.length, doubt: c.doubt.length };
}
function take(a = {}) {
  if (!old) throw new Error('Relance la recherche.');
  if (S().soloImp) throw new Error('Tes anciennes séances sont déjà reprises.');
  const c = compare(S().log, old.log, S()._ldel || []), batch = Date.now().toString(36);
  // Nouvel identifiant pour ce qu'on pourra annuler. Une sortie Strava ou Santé garde le sien : il sert à retrouver sa carte.
  const L = [...c.add, ...(a.doubt ? c.doubt : [])].map(l => {
    const x = { ...l, hide: true }; delete x.pub; // rien n'apparaît chez les amis, et les photos publiées sont restées sur l'ancien serveur
    if (!/^(strava_|imp_hk_)/.test(String(l.id))) Object.assign(x, { id: l.id + '~' + batch, from: String(l.id), imp: batch });
    return x;
  });
  if (!L.length) return state();
  // Exercices créés à la main dans l'ancienne app : sans eux, l'historique perdrait leur muscle.
  const have = C().allEx(), used = new Set(L.flatMap(l => (l.ex || []).map(e => e.id)));
  S().lib.push(...(old.lib || []).filter(e => e?.id && used.has(e.id) && !have.has(e.id)));
  S().log.push(...L); S().log.sort((x, y) => x.start - y.start);
  S().soloImp = { b: batch, n: L.length };
  C().refreshRec(); C().save(); C().render(); window.SYNC.run();
  return state();
}
function undo() {
  const b = S().soloImp?.b; if (!b) return state();
  S().log = S().log.filter(l => l.imp !== b);
  S().soloImp = null; // vidé et pas effacé : une rubrique absente reviendrait du serveur
  C().refreshRec(); C().save(); C().render(); window.SYNC.run();
  return state();
}
const FN = { solostate: state, solocheck: check, solotake: take, soloundo: undo };
window.SOLO = { compare, writes: f => f === 'solotake' || f === 'soloundo', call: (f, a) => { if (!FN[f]) throw new Error('Action inconnue.'); return FN[f](a || {}); } };
})();
