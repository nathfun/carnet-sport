'use strict';
/* « Ma salle » : le matériel que l'utilisateur a vraiment, les exercices faisables avec, et le meilleur remplaçant quand il manque quelque chose. */
{
const C = () => window.CARNET, S = () => C().S();
const LIB = window.LIBRARY || [], MAP = new Map(LIB.map(e => [e.id, e])), IDX = new Map(LIB.map((e, i) => [e.id, i]));
const KIT = [
  ['Stations de musculation', [['unica', 'Technogym Unica', '⚙️']]],
  ['Musculation guidée', [['machines', 'Machines guidées', '⚙️'], ['plaques', 'Machines à disques', '🛞'], ['smith', 'Smith (barre guidée)', '🏗️'], ['poulies', 'Poulies', '🪢'], ['hack', 'Hack squat ou V-squat', '🦵'], ['hipth', 'Machine à hip thrust', '🍑']]],
  ['Poids libres', [['halteres', 'Haltères et disques', '🏋️'], ['banc', 'Banc', '🛋️'], ['barre', 'Barre et rack', '💪'], ['kettlebell', 'Kettlebells', '🔔'], ['trap', 'Trap bar', '⬡'], ['landmine', 'Base landmine', '📐']]],
  ['Poids du corps', [['tractions', 'Barre de traction', '🙌'], ['dips', 'Barres à dips', '🤸'], ['banc45', 'Banc à lombaires', '📏'], ['ghd', 'Banc GHD', '🪑'], ['sangles', 'Sangles (type TRX)', '🪜']]],
  ['Accessoires', [['elastique', 'Élastiques', '➰'], ['ballon', 'Swiss ball', '🔵'], ['medball', 'Medecine ball', '🏀'], ['box', 'Box de saut', '📦'], ['petit', 'Roulette, corde, rouleau', '🧰'], ['battle', 'Battle ropes', '🌊'], ['sac', 'Sac de frappe', '🥊']]],
  ['Cardio', [['cardio', 'Tapis, vélos, elliptiques', '🚴'], ['rameur', 'Rameur', '🚣'], ['stepper', 'Escalier ou stepper', '🪜'], ['airbike', 'Air bike ou BikeErg', '🌬️'], ['skierg', 'SkiErg', '⛷️'], ['traineau', 'Traîneau', '🛷']]],
];
/* À la maison : le matériel courant d'abord. Tout le reste est rangé dans « Autre matériel », replié. */
const HOME = [['Ton matériel', 'elastique halteres kettlebell banc barre tractions sangles unica'], ['Petit matériel', 'ballon medball petit box'], ['Cardio', 'cardio rameur airbike stepper']];
const KEYS = new Map(KIT.flatMap(g => g[1].map(x => [x[0], x])));
/* Points de départ par genre de salle. Ce sont des listes types, pas un relevé club par club : l'utilisateur coche ce qu'il a vraiment. */
const T = {
  grande: ['Grande salle', 'machines plaques smith poulies hack hipth halteres banc barre kettlebell landmine tractions dips banc45 sangles elastique ballon medball box petit cardio rameur stepper'],
  club: ['Club de quartier', 'machines smith poulies halteres banc barre tractions dips banc45 elastique ballon petit cardio rameur'],
  studio: ['Studio', 'halteres banc kettlebell sangles elastique medball box petit battle rameur airbike'],
  ecole: ['Salle d\'école', 'machines poulies halteres banc barre tractions dips petit cardio'],
  maison: ['Chez toi', 'halteres elastique'],
};
const CHAIN = { 'On Air': 'grande', 'Basic-Fit': 'grande', 'Fitness Park': 'grande', 'Neoness': 'grande', 'CMG Sports Club': 'grande', 'Keep Cool': 'club', "L'Orange Bleue": 'club', 'Magic Form': 'club', 'Episod': 'studio', 'Salle de mon école': 'ecole', 'Salle indépendante': 'club', 'Chez moi': 'maison' };

/* Marques de machines annoncées par les enseignes elles-mêmes (sites Basic-Fit et Life Fitness, présentation des clubs On Air de Bordeaux). Les autres : non trouvé, donc rien d'affiché. */
const BRANDS = { 'On Air': 'Hammer Strength, Life Fitness, Technogym, Gym80 et Eleiko', 'Basic-Fit': 'Matrix et Technogym' };
const EXTRA = { 'On Air': 'sac battle' };
/* ---------- ce que demande chaque exercice ---------- */
const ID = { hack: 'hack', pendsq: 'hack', vsq: 'hack', beltsq: 'hack', mhip: 'hipth', rowt: 'plaques', rameur: 'rameur', rameurfrac: 'rameur', skierg: 'skierg', airbike: 'airbike', velosalle: 'cardio', tapisinc: 'cardio', elliptique: 'cardio', tapiscourse: 'cardio', tapisfrac: 'cardio', velofrac: 'cardio', spinning: 'cardio', stepper: 'stepper', stairmaster: 'stepper', sledpush: 'traineau', sledpull: 'traineau', tract: 'tractions', tractsup: 'tractions', tractneutre: 'tractions', leg: 'tractions', toes: 'tractions', windshield: 'tractions', hang: 'tractions', dips: 'dips', genoux: 'dips', lomb: 'banc45', obliquesbanc: 'banc45', ghr: 'ghd', legcurlballon: 'ballon', wallball: 'medball', platepinch: 'halteres', pompes: 'halteres', wristroller: 'petit', gripper: 'petit', corde: 'petit', roue: 'petit', landmine: 'landmine,barre', landpress: 'landmine,barre', landminerot: 'landmine,barre', squeezep: 'halteres,banc', bench: 'barre,banc' };
const BASE = { M: 'machines', S: 'smith', P: 'poulies', H: 'halteres', B: 'barre', K: 'kettlebell', E: 'elastique', C: '' };
/* Stations « tout-en-un » : une seule machine, mais une liste précise d'exercices. Aucune n'ajoute les presses ni les leg curls des vraies machines.
   Unica : les exercices du manuel de Technogym (21, avec une pile de 90 kg) qui ont leur équivalent dans la bibliothèque. */
const STATION = { unica: new Set('tirvert tirsupi mrowbas rowp upright mchest pecdeck mshoul tribarre kickpou mcurl curlpouliebarre legext crpoudeb abductpoulie adductpou kickfess pullo'.split(' ')) };
const NEED = new Map();
function need(id) {
  if (NEED.has(id)) return NEED.get(id); const e = MAP.get(id); let r = [];
  if (e) {
    const own = e.need || ID[id];
    if (own) r = own.split(','); else { r = [e.eq === 'M' && /Hammer|convergente/.test(e.n) ? 'plaques' : BASE[e.eq]].filter(Boolean); if ('HBCSP'.includes(e.eq) && /\bbancs?\b|couché|incliné|décliné/i.test(e.n + ' ' + e.tip) && !/mur ou un banc|barre basse/.test(e.tip) && e.k !== 'e') r.push('banc'); }
    if (r.includes('landmine') && !r.includes('barre')) r.push('barre'); if (r.includes('rouleau')) r = r.map(x => x === 'rouleau' ? 'petit' : x);
  }
  NEED.set(id, r); return r;
}
/* Mouvements techniques ou avancés : jamais proposés d'office dans un programme. */
const HARD = new Set('tractlest tractlarge muscleup handstand pistol snatch cleanjerk powerclean hangclean overheadsq zercher dragonflag kbsnatch turkish pompesclap pompesarcher tractneg soulevesumo souledeficit bradford copenhague benchpause squatpause boxsquat milbarreass rowbsupi rowkroc soulevetrap boxjump fentessaut lsit devilpress manmaker cubanpress nordic jumpsq'.split(' '));

/* ---------- état ---------- */
const cfg = () => S().set.salle || null, kit = () => { const s = cfg(); return s && Array.isArray(s.kit) ? new Set(s.kit) : null; };
let K = null, Kfrom = null; const cur = () => { const k = cfg()?.kit; if (k !== Kfrom) { Kfrom = k; K = kit(); } return K; };
const can = (id, k) => !k || need(id).every(x => k.has(x)) || Object.keys(STATION).some(x => k.has(x) && STATION[x].has(id)), ok = id => can(id, cur());
const atHome = () => cfg()?.chain === 'Chez moi';
/* Le matériel en toutes lettres, pour le coach. null : la personne ne l'a pas encore indiqué (chez soi, la liste de départ n'est qu'une supposition). */
const gear = k => { if (!k) { k = cur(); if (atHome() && !cfg().sure) return null; } return !k ? null : k.size ? [...k].map(x => KEYS.get(x)?.[1]).filter(Boolean) : ['aucun, poids du corps seulement']; };
const lacks = id => { const k = cur(); return k && !can(id, k) ? need(id).filter(x => !k.has(x)).map(x => KEYS.get(x)?.[1] || x) : []; };
const guided = () => { const k = cur(); return !k || k.has('unica') || k.has('machines') || k.has('smith') || k.has('poulies') || k.has('plaques'); };
/* À la maison, le générateur prend tout ce qui est coché, la station d'abord, et complète au poids du corps. */
const home = () => { const k = cur(); return !!k && (atHome() || !k.has('machines') && Object.keys(STATION).some(x => k.has(x))); };
const station = id => { const k = cur(); return !!k && Object.keys(STATION).some(x => k.has(x) && STATION[x].has(id)); };
const name = () => { const s = cfg(); return s && s.kit ? (s.chain === 'Chez moi' ? 'ton matériel' : s.chain || '') : ''; };

/* ---------- remplaçants ---------- */
const MOVE = ['inclin', 'déclin', 'écarté|fly|pec deck', 'couché|chest press|floor press|pompes', 'dips', 'tirage vertical|traction|chin-up', 'rowing|row\\b', 'shrug', 'pull-over|bras tendus poulie', 'latéral', 'frontal', 'oiseau|face pull|pull-apart', 'épaules|militaire|arnold|push press', 'rotation externe', 'marteau', 'pupitre|spider', 'tête|front ', 'extension triceps', 'kickback|extension de hanche', 'presse|squat', 'fente|split|step-up', 'leg extension|extension de jambe', 'leg curl|nordic', 'roumain|good morning|jambes tendues', 'soulevé de terre', 'hip thrust|pont fessier', 'abduct|abduction|marche latérale', 'adduct', 'mollets debout', 'mollets assis', 'crunch|relevé de buste', 'planche|gainage|hollow', 'jambes|genoux', 'rotation|bûcheron|twist', 'pallof', 'lombaire|superman', 'curl', 'marche', 'poignet', 'rameur|skierg', 'vélo|bike', 'tapis|escalier|stepper'].map(x => new RegExp(x, 'i'));
const moves = e => MOVE.map(r => r.test(e.n));
function alts(id, n = 4, skip = new Set()) {
  const m = MAP.get(id) || C().metaOf(id) || {}, src = MAP.get(id) || { n: C().allEx().get(id)?.n || '', m: m.m, k: m.k, eq: m.eq }, A = moves(src);
  if (!src.m) return [];
  return LIB.filter(e => e.id !== id && e.m === src.m && e.k !== 'e' === (src.k !== 'e') && !HARD.has(e.id) && !skip.has(e.id) && ok(e.id)).map(e => { const B = moves(e); let s = 0; A.forEach((x, i) => { if (x && B[i]) s += 4; else if (x !== B[i]) s -= .5; });
    if (e.k === src.k) s += 3; else if ('sc'.includes(e.k || '-') && 'sc'.includes(src.k || '-')) s += 2.5; if (e.eq === src.eq) s += 1.5; if ('CE'.includes(e.eq) && !'CE'.includes(src.eq || 'C')) s -= 5; return { e, s: s - IDX.get(e.id) / 1e4 }; }).sort((a, b) => b.s - a.s).slice(0, n).map(({ e }) => ({ id: e.id, n: e.n, eq: window.EQUIP[e.eq] || '' }));
}
/* Exercices des séances impossibles dans cette salle, avec un remplaçant proposé pour chacun. */
function issues() {
  if (!cur()) return []; const out = [];
  for (const p of S().program || []) { const used = new Set((p.ex || []).map(e => e.id)); (p.ex || []).forEach((e, i) => { if (!MAP.has(e.id) || ok(e.id)) return; const L = alts(e.id, 4, used); if (L[0]) used.add(L[0].id); out.push({ sid: String(p.id), p: String(p.name || ''), i, id: e.id, n: String(e.n), why: lacks(e.id).join(', '), alts: L }); }); }
  return out;
}

/* ---------- passerelle avec l'app ---------- */
const uses = () => { const u = new Map(Object.entries(STATION).map(([x, L]) => [x, L.size])); for (const e of LIB) for (const x of need(e.id)) u.set(x, (u.get(x) || 0) + 1); return u; };
function groups(home, k) {
  const u = uses(), item = ([key, n, e]) => ({ k: key, n, e, on: !!k?.has(key), x: u.get(key) || 0 });
  // en salle, une station de maison n'a rien à faire dans la liste, sauf si elle est déjà cochée
  if (!home) return KIT.map(([t, L]) => ({ t, more: false, items: L.filter(x => !STATION[x[0]] || k?.has(x[0])).map(item) })).filter(g => g.items.length);
  const L = HOME.map(([t, x]) => [t, x.split(' ')]), seen = new Set(L.flatMap(g => g[1])); L.push(['Autre matériel', [...KEYS.keys()].filter(x => !seen.has(x))]);
  return L.map(([t, x], i) => ({ t, more: i === L.length - 1, items: x.map(y => item(KEYS.get(y))) }));
}
/* La liste à cocher quand on choisit « À la maison » : vide tant que la personne n'a rien indiqué. */
const house = () => ({ home: atHome(), groups: groups(true, atHome() && cfg().sure ? cur() : null) });
function view() {
  const s = cfg() || {}, k = cur();
  return { set: !!k, home: atHome(), sure: !!s.sure, chain: String(s.chain || ''), club: String(s.club || ''), kind: T[CHAIN[s.chain] || 'club'][0], brands: BRANDS[s.chain] || '', can: LIB.filter(e => ok(e.id)).length, total: LIB.length,
    groups: groups(atHome(), k), issues: issues() };
}
/* Matériel décrit au coach, puis validé avec le programme : il remplace la liste, sans toucher au club choisi. Une station de maison fait passer « À la maison ». */
const setKit = L => { const k = L.filter(x => KEYS.has(x)), s = cfg() || { chain: 'Chez moi', club: '' }; if (k.length) write({ ...(k.some(x => STATION[x]) ? { chain: 'Chez moi', club: '' } : s), kit: k, sure: true }); };
const write = o => { S().set.salle = o; C().save(); };
function setChain(a) {
  const chain = String(a.chain || '').trim().slice(0, 60), club = String(a.club || '').trim().slice(0, 80), s = cfg(); if (!chain) throw new Error('Choisis ta salle');
  // à la maison, la personne a coché ce qu'elle a (rien du tout est une réponse : poids du corps)
  if (chain === 'Chez moi' && Array.isArray(a.kit)) { write({ chain, club: '', kit: [...new Set(a.kit.map(String))].filter(x => KEYS.has(x)), sure: true }); return view(); }
  // même enseigne : on garde le matériel déjà corrigé
  if (s?.kit && s.chain === chain) write({ ...s, club }); else write({ chain, club, kit: (T[CHAIN[chain] || 'club'][1] + (EXTRA[chain] ? ' ' + EXTRA[chain] : '')).split(' '), sure: false });
  return view();
}
function toggle(a) { const k = String(a.k); if (!KEYS.has(k)) throw new Error('Matériel inconnu'); const s = cfg() || { chain: '', club: '' }, L = new Set(s.kit || T.club[1].split(' ')); a.on ? L.add(k) : L.delete(k); write({ ...s, kit: [...L], sure: true }); return view(); }
function swap(a) {
  let n = 0; for (const x of (Array.isArray(a.list) ? a.list : []).slice(0, 100)) { const p = S().program.find(q => String(q.id) === String(x.sid)), e = p?.ex?.[+x.i], t = MAP.get(String(x.to)); if (!e || !t || e.id !== x.id || !ok(t.id) || p.ex.some(y => y.id === t.id)) continue; const { stag, ...rest } = e; p.ex[+x.i] = { ...rest, id: t.id, n: t.n, q: t.q }; n++; }
  if (n) C().save(); return view();
}
const API = { salle: view, sallehouse: house, salleset: setChain, sallekit: toggle, sallesure: () => { if (cfg()) write({ ...cfg(), sure: true }); return view(); }, sallealts: a => { const id = String(a.id); return { set: !!cur(), ok: ok(id), why: lacks(id).join(', '), list: alts(id) }; }, salleswap: swap };
const W = new Set(['salleset', 'sallekit', 'salleswap']);
function hint() {
  if (!window.PROFILE?.has?.('gym')) return null; const n = issues().length;
  if (n) return { w: 78, e: '🔁', t: n === 1 ? 'Un exercice n\'est pas faisable avec ton matériel' : `${n} exercices ne sont pas faisables avec ton matériel`, s: 'Je te propose des équivalents. À toi de valider.' };
  if (atHome() && !cfg().sure) return { w: 60, e: '🏠', t: 'Quel matériel as-tu à la maison ?', s: 'Coche ce que tu as : les exercices et Braizy s\'y adapteront.' };
  if (!cur()) return { w: 45, e: '📍', t: 'Dis-moi où tu t\'entraînes', s: 'Les exercices et tes programmes s\'adapteront à ton matériel.' };
  return null;
}
window.SALLE = { call: (fn, a) => { if (!Object.hasOwn(API, fn)) throw new Error('fonction inconnue'); return API[fn](a || {}); }, writes: fn => W.has(fn), ok, can, gear, setKit, need, guided, home, station, name, hint, HARD, KEYS };
}
