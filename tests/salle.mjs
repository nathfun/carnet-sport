/* Tests du moteur « Ma salle » : node tests/salle.mjs */
import fs from 'fs'; import vm from 'vm';
let bad = 0; const ok = (n, c, x) => { if (!c) bad++; console.log((c ? '  ok  ' : '  NON ') + n + (c ? '' : ' → ' + JSON.stringify(x))); };
function app(program = [], src = 'library.js salle.js gen.js') { const S = { set: {}, log: [], program, lib: [], plans: [] }, w = { VIEWS: {}, AFTER: {}, PROFILE: { has: () => true, goal: () => 0, goalTxt: () => '' }, document: { addEventListener() {} }, console, setTimeout }; w.window = w;
  w.CARNET = { S: () => S, save() {}, metaOf: id => w.LIBRARY.find(e => e.id === id) || {}, allEx: () => new Map(w.LIBRARY.map(e => [e.id, e])), toast() {} }; vm.createContext(w); for (const f of src.split(' ')) vm.runInContext(fs.readFileSync(f, 'utf8'), w); return { S, w, c: (f, a) => JSON.parse(JSON.stringify(w.SALLE.call(f, a))) }; }
let A = app(), L = A.w.LIBRARY, SL = A.w.SALLE;
ok('bibliothèque complète', L.length > 480 && new Set(L.map(e => e.id)).size === L.length && L.every(e => e.n && e.m && e.sets && e.reps && e.tip && A.w.EQUIP[e.eq] && A.w.MUSCLES.includes(e.m)), L.length);
ok('besoins connus', L.every(e => SL.need(e.id).every(k => SL.KEYS.has(k))), L.filter(e => SL.need(e.id).some(k => !SL.KEYS.has(k))).map(e => [e.id, SL.need(e.id)]));
ok('sans salle : tout est faisable', L.every(e => SL.ok(e.id)) && !A.c('salle').set);
console.log('       sans matériel :', L.filter(e => !SL.need(e.id).length).length, '· avec banc :', L.filter(e => SL.need(e.id).includes('banc')).length);
for (const ch of ['On Air', 'Keep Cool', 'Episod', 'Salle de mon école', 'Chez moi', 'Inconnue']) { const v = A.c('salleset', { chain: ch }); console.log('      ', ch, v.kind, v.can + '/' + v.total);
  for (const eq of ['machines', 'all']) for (const level of ['debutant', 'confirme']) for (const days of [[1], [1, 3, 5], [1, 2, 4, 5]]) { const G = A.w.GEN.native.gen({ kind: 'gym', eq, level, days, dur: 60, goal: 'muscle', prio: ['Bras'] }), ids = G.sess.flatMap(s => s.ex.map(e => L.find(x => x.n === e.n)));
    if (!ids.every(e => SL.ok(e.id) && !SL.HARD.has(e.id)) || G.sess.some(s => s.ex.length < 4)) ok('programme ' + ch, false, G.sess.map(s => s.ex.map(e => e.n))); } }
A.c('salleset', { chain: 'Chez moi' }); console.log('       chez soi :', A.w.GEN.native.gen({ kind: 'gym', eq: 'machines', days: [1, 4], dur: 60, goal: 'muscle', level: 'debutant' }).sess.map(s => s.ex.map(e => e.n).join(' / ') + ' | ' + s.sub));
const P = [{ id: 'a', name: 'Haut', ex: ['mchest', 'tirvert', 'curlh', 'legext', 'presse'].map(id => { const e = L.find(x => x.id === id); return { id, n: e.n, sets: 4, reps: '6-8', rest: 150, stag: 'x' }; }) }, { id: 'b', name: 'Perso', ex: [{ id: 'maison1', n: 'Mon exo', sets: 3, reps: '10', rest: 60 }] }];
A = app(P); A.c('salleset', { chain: 'Chez moi', club: '' }); let v = A.c('salle'); ok('exercices infaisables repérés, exos perso ignorés', v.issues.length === 4, v.issues.map(i => i.n)); v.issues.forEach(i => console.log('      ', i.n, '(' + i.why + ') →', i.alts.map(a => a.n).join(' | ')));
ok('conseil affiché', A.w.SALLE.hint().w === 78);
ok('échange refusé si la cible demande du matériel absent', A.c('salleswap', { list: [{ sid: 'a', i: 0, id: 'mchest', to: 'bench' }] }).issues.length === 4);
v = A.c('salleswap', { list: v.issues.map(i => ({ sid: i.sid, i: i.i, id: i.id, to: i.alts[0].id })) }); ok('échange en une fois, réglages gardés', !v.issues.length && P[0].ex.every(e => e.sets === 4 && e.reps === '6-8') && P[0].ex[0].id !== 'mchest' && !P[0].ex[0].stag && new Set(P[0].ex.map(e => e.id)).size === 5, P[0].ex);
A.c('sallekit', { k: 'poulies', on: true }); ok('matériel coché', SL && A.w.SALLE.ok('tirvert') && A.c('salle').sure); A.c('salleset', { chain: 'Chez moi', club: 'Bordeaux' }); ok('même salle : matériel gardé', A.w.SALLE.ok('tirvert') && A.c('salle').club === 'Bordeaux');
let e = 0; try { A.c('sallekit', { k: 'xx' }); } catch (_) { e++; } try { A.c('constructor'); } catch (_) { e++; } ok('demandes invalides refusées', e === 2);
A = app(); for (const id of ['hack', 'minclp', 'rowt', 'pecdeck', 'legcurl', 'mlat', 'tricorde', 'hipthrust']) { A.c('salleset', { chain: 'Keep Cool' }); console.log('      ', id, '→', A.c('sallealts', { id }).list.map(x => x.n).join(' | ')); }
console.log(bad ? bad + ' échec(s)' : 'tout passe'); process.exit(bad ? 1 : 0);
