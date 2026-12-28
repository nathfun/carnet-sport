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

{
const C = () => window.CARNET;
const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const r25 = v => Math.round(v / 2.5) * 2.5;
const num = v => parseFloat(String(v ?? '').replace(',', '.')) || 0;
const gymLog = () => C().S().log.filter(l => l.kind !== 'run' && l.kind !== 'bike');
const topReps = reps => { const m = String(reps).match(/(\d+)\s*$/); return m ? +m[1] : 0; };

/* ---------- 1. surcharge progressive ---------- */
window.PROG = {
  // la dernière fois, toutes les séries de travail au haut de la fourchette → +2,5 kg (isolation légère : +1 kg)
  suggest(ex) {
    if (!/^\d+(?:\s*[-–]\s*\d+)?$/.test(String(ex.reps).trim())) return null;
    const top=topReps(ex.reps);
    if(!top || window.DELOAD?.active()) return null;
    const last=gymLog().filter(l=>l.ex?.some(e=>e.id===ex.id)).sort((a,b)=>b.start-a.start)[0];
    if(['Épuisé','Difficile'].includes(last?.feel) || last?.deload)return null;
    const rows=last?.ex.find(e=>e.id===ex.id)?.sets.filter(x=>x.t!=='e') || [];
    if (!rows.length || rows.some(x=>x.t || x.deload || x.ok===false || num(x.kg)<=0 || num(x.r)<top)) return null;
    const kg=num(rows[0].kg);
    if(rows.length < Math.max(1,Number(ex.sets)||2) || rows.some(x=>num(x.kg)!==kg)) return null;
    const next=Math.round((kg+(kg<15?1:2.5))*100)/100;
    return {kg:next,from:kg,msg:`${rows.length} série${rows.length>1?'s':''} à ${kg} kg avec au moins ${top} répétitions. Si tu te sens prêt, essaie ${next} kg.`};
  },
  review(entry) {
    if(!entry) return [];
    const templates=C().S().program.find(x=>x.id===entry.sid)?.ex || [];
    return (entry.ex||[]).flatMap(e=>{
      const work=e.sets.filter(x=>x.t!=='e');
      if(!work.length) return [];
      const target=templates.find(x=>x.id===e.id);
      const latest=!gymLog().some(l=>l.start>entry.start && l.ex?.some(x=>x.id===e.id));
      const up=target && latest && this.suggest(target);
      const reps=work.reduce((a,x)=>a+num(x.r),0);
      const hint=['Épuisé','Difficile'].includes(entry.feel) ? 'Séance ressentie comme difficile. Pas de hausse proposée.' : up?.msg || (entry.deload || work.some(x=>x.deload) ? 'Séance de décharge.' :
        target ? `${reps} répétitions au total. Objectif du modèle · ${target.sets} × ${target.reps}.` : `${reps} répétitions au total.`);
      return [{n:e.n,hint}];
    });
  },
  recovery(now=Date.now()) {
    const groups=new Map();
    for(const l of gymLog()){
      const hours=(now-(l.end||l.start))/3600000;
      if(hours<0 || hours>=72) continue;
      for(const ex of l.ex||[]){
        const name=C().metaOf(ex.id)?.m;
        if(!name)continue;
        const count=ex.sets.filter(x=>x.t!=='e').length;
        if(!count)continue;
        const row=groups.get(name)||{name,hours:72,sets:0};
        row.hours=Math.min(row.hours,Math.floor(hours));row.sets+=count;groups.set(name,row);
      }
    }
    return [...groups.values()].sort((a,b)=>a.hours-b.hours);
  },
  /* ---------- 2. stagnation : pas de progrès sur 3 séances ---------- */
  stagnant(id) {
    const h = gymLog().filter(s => (s.ex || []).some(e => e.id === id)).map(s => { const w = s.ex.find(e => e.id === id).sets.filter(x => x.t !== 'e'); return Math.max(0, ...w.map(x => num(x.kg) * (1 + Math.min(+x.r || 1, 12) / 30))); });
    if (h.length < 4) return null;
    const last3 = h.slice(-3), before = Math.max(...h.slice(0, -3));
    if (Math.max(...last3) > before * 1.005) return null;
    const m = C().metaOf(id), alt = (window.LIBRARY || []).filter(e => e.id !== id && window.SALLE?.ok(e.id) !== false && e.m === m.m && (e.eq === 'M' || e.eq === 'S' || e.eq === 'P') && e.sets >= 3).slice(0, 2);
    return { alt, msg: `Pas de progrès depuis 3 séances. Deux pistes : baisse de 10 % et remonte en 2 semaines, ou change de variante${alt.length ? ' (' + alt.map(a => a.n).join(', ') + ')' : ''}.` };
  },
  stagnantList() { const ids = [...new Set(gymLog().slice(-12).flatMap(s => (s.ex || []).map(e => e.id)))]; return ids.map(id => ({ id, s: this.stagnant(id) })).filter(x => x.s); }
};

/* ---------- 3. semaine de décharge ---------- */
window.DELOAD = {
  cfg() { const S = C().S(); S.deload = { every: 7, from: S.deload?.from || Date.now(), on: false, until: 0, ...S.deload }; return S.deload; },
  week() { const d = this.cfg(); return Math.floor((Date.now() - d.from) / (7 * 864e5)) % d.every + 1; },
  due() { const d = this.cfg(); return this.week() === d.every && !this.active(); },
  active() { const d = this.cfg(); return d.on && Date.now() < d.until; },
  start() { const d = this.cfg(); d.on = true; const t = new Date(); t.setHours(0, 0, 0, 0); t.setDate(t.getDate() - ((t.getDay() + 6) % 7) + 7); d.until = t.getTime(); C().save(); },
  stop() { const d = this.cfg(); d.on = false; d.from = Date.now(); C().save(); },
  apply(sets) { return sets.slice(0, Math.max(2, sets.length - 1)).map(s => ({ ...s, kg: s.kg === '' ? '' : r25(num(s.kg) * .6), deload: true })); }
};

}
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
