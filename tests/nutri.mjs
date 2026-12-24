/* Tests du moteur Nutrition : node tests/nutri.mjs */
import fs from 'fs'; import vm from 'vm';
let bad = 0; const ok = (n, c, x) => { if (!c) bad++; console.log((c ? '  ok  ' : '  NON ') + n + (c ? '' : ' → ' + JSON.stringify(x))); };
const DAY = 864e5, d0 = (() => { const d = new Date(); d.setHours(0, 0, 0, 0); return +d; })(), back = n => { const d = new Date(d0); d.setDate(d.getDate() - n); return +d; };
function app(S, body = { w: 80, h: 180, age: 30 }, plan = []) {
  S = { log: [], program: [], body: { weights: [] }, tools: {}, ...S }; const w = { VIEWS: { plannedToday: () => plan, plansAll: () => [] } }; w.window = w;
  Object.assign(w, { crypto: globalThis.crypto, document: { addEventListener() {}, getElementById: () => null }, console, setTimeout, CARNET: { S: () => S, body: () => body, save() {}, allEx: () => new Map([['sq', { n: 'Squat' }]]) } });
  vm.createContext(w); for (const f of ['nutri.js', 'ciqual.js', 'nutri2.js']) { if (f === 'nutri2.js') vm.runInContext(fs.readFileSync('tools.js', 'utf8').match(/const NEAT = [\s\S]*?const GOAL = .*\n/)[0] + fs.readFileSync('tools.js', 'utf8').match(/function calCalc[\s\S]*?\n}\n/)[0] + 'window.CAL_CALC=calCalc;', w); vm.runInContext(fs.readFileSync(f, 'utf8'), w); }
  return { S, n: (f, a) => JSON.parse(JSON.stringify(w.NUTRI.call(f, a))), N: w.NUTRI };
}
let A = app({}), g;
// recettes : tous les ingrédients existent
let R = ['matin', 'midi', 'collation', 'soir'].map(when => A.n('recipes', { when }).list); ok('recettes à chaque repas', R.every(l => l.length >= 12 && l.every(r => r.kcal > 80 && r.steps.length && r.items.every(i => i.id && i.g > 0))), R.map(l => l.length));
// recherche
const s = q => A.n('search', { q }).list.map(x => x.n); for (const q of ['skyr', 'riz', 'oeuf', 'poulet', 'pates', 'banane', 'magret']) console.log('      ', q, '→', s(q).slice(0, 4).join(' | '));
ok('recherche sans accent', s('oeuf').length > 5 && s('pates')[0].startsWith('Pâtes') && s('magret').length > 0); ok('recherche vide bornée', s('').length === 50 && s('zzzz').length === 0);
// journée
A.n('add', { t: d0, meal: 'midi', items: [{ id: A.n('search', { q: 'riz blanc cuit' }).list[0].id, g: 200 }, { id: 'inconnu', g: 100 }, { id: 'f1', g: -5 }] });
let D = A.n('day', {}); const row = D.meals[1].rows; ok('ajout au bon repas, entrées invalides ignorées', row.length === 1 && D.kcal > 200 && D.meals[1].kcal === D.kcal, D);
ok('modifier et supprimer', !A.n('edit', { t: d0, i: 0, at: 1, g: 50 }).ok && A.n('edit', { t: d0, i: 0, at: row[0].at, g: 100 }).ok && A.n('day', {}).meals[1].rows[0].w === 100 && A.n('del', { t: d0, i: 0, at: row[0].at }).ok && A.n('day', {}).kcal === 0);
// objectif
for (const goal of ['prise', 'stable', 'seche']) { g = A.n('setgoal', { goal }); console.log('      ', goal, g.kcal, 'kcal, P', g.p, 'G', g.g, 'L', g.l, 'dépense', g.tdee); ok('macros = calories (' + goal + ')', Math.abs(g.p * 4 + g.g * 4 + g.l * 9 - g.kcal) < 8, g); }
ok('sèche sous la dépense, prise au-dessus', A.n('setgoal', { goal: 'seche' }).kcal < g.tdee && A.n('setgoal', { goal: 'prise' }).kcal > g.tdee);
ok('sèche plafonnée', A.n('setgoal', { goal: 'seche', rate: 5 }).rate <= .75);
g = app({ nset: { goal: 'seche', rate: .5 } }, { w: 60, h: 175, age: 16 }).n('goal'); ok('mineur : pas de sèche', g.goal === 'stable' && g.block === 'mineur' && g.kcal >= g.tdee - 10, g);
g = app({ nset: { goal: 'seche', rate: .5 } }, { w: 55, h: 176, age: 25 }).n('goal'); ok('poids déjà bas : pas de sèche', g.block === 'poids', g);
g = app({ nset: { goal: 'seche', rate: .75 }, tools: { cal: { sex: 'f', sess: 0, neat: 'assis' } } }, { w: 62, h: 160, age: 60 }).n('goal'); ok('jamais sous le minimum', g.kcal >= 1300, g);
// jours de séance
const wk = (new Date(d0).getDay() + 6) % 7, log = [{ id: 'a', start: d0 + 1, end: d0 + 36e5, ex: [{ id: 'sq', sets: [{ kg: 100, r: 5 }] }] }]; A = app({ log }); D = A.n('day', {}); ok('plus de glucides le jour de séance', D.more > 0 && D.train.done, D.more);
let avg = 0; for (let i = 0; i < 7; i++) avg += A.n('day', { t: back(wk - i) }).tk / 7; ok('moyenne de la semaine conservée', Math.abs(avg - A.n('goal').kcal) < 15, [avg, A.n('goal').kcal]);
// produits
A = app({}); let P = { code: '3017620422003', from: 'off', n: 'Barre', pg: 60, kcal: 366, p: 33, g: 30, su: 3.3, l: 13, ags: 5, fi: 5, sel: .5, nova: 4, ns: 'c', adds: ['e955', 'e471', 'e322', 'e960'], ing: true, img: 'https://mechant.example/x.png' };
let F = A.n('save', { food: P }).food; console.log('       barre :', F.score); ok('produit enregistré et retrouvé', F.id === 'b3017620422003' && A.n('code', { code: P.code }).food.n === 'Barre' && A.n('search', { q: 'barre' }).list[0].id === F.id && F.img === '');
ok('pas de doublon', (A.n('save', { food: P }), A.S.foods.length === 1)); ok('étiquette impossible refusée', !!A.n('save', { food: { n: 'x', p: 80, g: 80 } }).err); ok('deux notes bien distinctes', F.score.obj >= 70 && F.score.q < 60, F.score);
A.n('add', { t: d0, meal: 'soir', items: [{ id: F.id, g: 60 }] }); A.n('hide', { id: F.id }); ok('produit retiré : le repas reste', A.n('day', {}).kcal > 200 && !A.n('search', { q: 'barre' }).list.some(x => x.id === F.id));
// bilan : quelqu'un qui dépense vraiment 2 900 et mange 2 700
const mk = (eat, kgDay, days = 14) => { const S = { eat: {}, body: { weights: [] }, nset: { goal: 'stable' }, foods: [{ id: 'z', n: 'Z', pg: 100, kcal: 100, p: 5, g: 10, l: 4 }] }; for (let i = 1; i <= 21; i++) { const d = new Date(back(i)); if (i <= days) S.eat[d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0')] = [{ fid: 'z', g: eat, t: +d + 72e5 * 6 }]; if (i % 2) S.body.weights.push({ t: +d + 288e5, kg: 80 - kgDay * i + (i % 4 ? .3 : -.3) }); } return app(S); };
let V = mk(2700, -200 / 7700).n('review'); console.log('       dépense trouvée', V.tdee, 'poids/sem', V.delta, 'proposé', V.sug, 'actuel', V.cur); ok('bilan prêt et plausible', V.ready && V.tdee > 2700 && V.delta < 0, V);
ok('changement limité à 200', !V.sug || Math.abs(V.sug - V.cur) <= 225, V.sug); A = mk(2700, -200 / 7700); const before = A.n('review'); A.n('apply', {}); g = A.n('goal'); ok('appliquer change l\'objectif', !before.sug || (Math.abs(g.kcal - before.sug) <= 10 && g.measured), [g.kcal, before.sug]);
ok('pas assez de données : pas de conseil', !mk(2700, 0, 4).n('review').ready && !app({}).n('review').ready);
// stagnation
const lg = []; for (let i = 0; i < 9; i++) lg.push({ id: 'l' + i, start: back(56 - i * 7) + 36e6, end: back(56 - i * 7) + 396e5, ex: [{ id: 'sq', sets: [{ kg: Math.min(100, 85 + i * 3), r: 5 }] }] }); let X = app({ log: lg }).n('around'); ok('stagnation repérée', X.st?.n === 'Squat' && X.st.kg === 100 && X.st.wk.length === 7, X.st);
ok('progression : pas d\'alerte', !app({ log: lg.map((l, i) => ({ ...l, ex: [{ id: 'sq', sets: [{ kg: 80 + i * 3, r: 5 }] }] })) }).n('around').st);
// préférences et analyses
A = app({}); R = f => ['matin', 'midi', 'collation', 'soir'].flatMap(when => A.n('recipes', { when }).list); let all = R(); console.log('      ', A.n('prefs').total, 'recettes ;', ['vege', 'porc', 'poisson', 'lait', 'gluten', 'coque', 'oeuf'].map(d => d + ' ' + A.n('setprefs', { diet: [d] }).left).join(', '));
A.n('setprefs', { diet: ['vege'] }); ok('végétarien : ni viande ni poisson', R().length > 20 && R().every(r => !r.items.some(i => /poulet|dinde|bœuf|steak|porc|jambon|lardon|saumon|thon|sardine|cabillaud|truite|maquereau|crevette|rumsteck/i.test(i.n))));
A.n('setprefs', { diet: ['lait', 'gluten'], no: ['Avocat'], time: 20 }); ok('évictions cumulées', R().length > 5 && R().every(r => r.min <= 20 && !r.items.some(i => /avocat|lait demi|yaourt|skyr|fromage|emmental|parmesan|feta|ricotta|pain|pâtes|semoule|avoine/i.test(i.n))), R().map(r => r.n));
A.n('setprefs', { diet: [], no: [], time: 0, fav: 'Chili végétarien' }); ok('préférée en tête avec sa raison', A.n('recipes', { when: 'soir', tag: 'f' }).list[0].why === 'Une de tes préférées');
let Z = mk(2700, 0, 20).n('stats', { n: 30 }); ok('analyses', Z.logged === 20 && Z.avg.kcal === 2700 && Z.wd.length === 7 && Z.tops.length === 1 && Z.say.length > 0, [Z.logged, Z.avg]); ok('analyses vides', app({}).n('stats', {}).logged === 0);
g = A.n('goal'); ok('trois objectifs et projection', g.alts.prise.kcal > g.alts.stable.kcal && g.alts.seche.kcal < g.alts.stable.kcal && g.plan.length === 13 && A.S.nset === undefined, g.alts);
// divers
ok('fonction inconnue refusée', (() => { try { A.n('constructor'); return false; } catch { return true; } })()); ok('courses', (A.n('coursesadd', { items: [{ id: 'f1', g: 100 }, { id: 'f1', g: 50 }] }).list[0].g === 150));
A.n('add', { t: back(1), meal: 'soir', items: [{ id: 'f1', g: 120 }] }); let U = A.n('usual', { meal: 'soir' }); ok('habituels et « comme hier »', U.list[0].g0 > 0 && U.last && U.list.length >= 6, U.last);
A.n('savemeal', { n: 'Mon midi', items: [{ id: 'f1', g: 150 }] }); ok('repas enregistré', A.n('usual', { meal: 'midi' }).saved[0].n === 'Mon midi');
{ const B = app({}), it = ['riz', 'saumon'].map(q => ({ ...B.n('search', { q }).list[0], g: 150 })).map(x => ({ id: x.id, n: x.n, g: 150 }));
  ok('plat vide refusé', B.n('platsave', { d: { n: 'ab', items: it } }).err && B.n('platsave', { d: { n: 'Mon bol', items: [] } }).err);
  const c = B.n('platcalc', { items: it, por: 2 }), v = B.n('platsave', { d: { mine: true, n: 'Mon bol', items: it, por: 2, kcal: 9999, when: ['midi', 'zz'], steps: ['Cuire'] } }).plat; ok('une part calculée depuis les ingrédients', v.kcal === c.kcal && c.w === 150 && v.kcal > 100 && v.when.length === 1, [c, v]);
  B.n('plateat', { d: v, meal: 'midi', q: 2 }); const J = B.n('day', {}); ok('mangé : ajouté à la journée', Math.abs(J.kcal - 2 * v.kcal) <= 12, [J.kcal, v.kcal]);
  B.n('platsave', { d: { srv: 'f'.repeat(24), u: 'lea', by: 'Léa', n: 'Plat de Léa', items: [{ n: 'Pâtes', g: 200 }], kcal: 700, p: 30, g: 80, l: 20, w: 400 } }); B.n('platsave', { d: { srv: 'f'.repeat(24), n: 'Plat de Léa', items: [{ n: 'Pâtes', g: 200 }], kcal: 700 } }); ok('enregistré une seule fois', B.n('plats').list.length === 2 && B.n('plats').list[0].kcal === 700);
  B.n('setprefs', { diet: ['vege', 'lait'] }); ok('alerte régime', B.n('platcheck', { names: ['Saumon fumé', 'Riz', 'Lait de coco', 'Beurre de cacahuète', 'Crème'] }).list.join() === 'Saumon fumé,Crème', B.n('platcheck', { names: ['Saumon fumé', 'Riz', 'Lait de coco', 'Beurre de cacahuète', 'Crème'] }).list);
  B.n('platdel', { srv: 'f'.repeat(24) }); ok('plat retiré', B.n('plats').list.length === 1); }
{ const B = app({}), D = (id, o = {}) => ({ id, u: 'lea', by: 'Léa', n: 'Bol poulet et brocoli', kcal: 650, p: 45, min: 15, ph: '', likes: 5, it: ['Blanc de poulet cuit', 'Riz blanc cuit', 'Brocoli cuit'], ...o }), M = [D('a'), D('b', { n: 'Saumon rôti', it: ['Saumon', 'Riz'] })];
  let L = B.n('mix', { when: 'midi', members: M }).list; ok('liste commune', L.filter(x => x.c).length === 2 && L.filter(x => x.r).length > 60, L.length); ok('dessin proche trouvé', L.find(x => x.c?.id === 'a').c.art === 0, L.find(x => x.c?.id === 'a').c.art);
  B.n('setprefs', { diet: ['poisson'] }); L = B.n('mix', { when: 'midi', members: M }).list; ok('régime respecté par les plats des membres', L.filter(x => x.c).map(x => x.c.id).join() === 'a' && B.n('mix', { when: 'midi', src: 'members', members: M }).list[1].c.warn.length === 1);
  B.n('platsave', { d: { srv: 'a', u: 'lea', by: 'Léa', n: 'Bol poulet et brocoli', items: [{ n: 'Riz', g: 200 }], kcal: 650 } }); B.n('platsave', { d: { mine: true, n: 'Ma soupe', items: [{ n: 'Tomate', g: 200 }], kcal: 200 } }); L = B.n('mix', { when: 'midi', members: M }).list; ok('un plat enregistré n\'apparaît qu\'une fois', L.filter(x => x.c?.n === 'Bol poulet et brocoli').length === 1);
  ok('mes plats, préférées', B.n('mix', { src: 'mine' }).list.length === 1 && B.n('mix', { src: 'f' }).list.length === 1); L = B.n('mix', { when: 'matin', q: 'curry pois' }).list; ok('recherche sur tous les repas', L.length >= 1 && L.every(x => x.r), L.length); ok('végé', B.n('mix', { when: 'midi', tag: 'v', members: M }).list.every(x => !x.c || x.c.mine)); }
{ // rappels : collations, protéines et eau
  const H = 36e5, plan = [{ kind: 'muscu', sid: 'p1', moment: 'soir' }], prog = [{ id: 'p1', name: 'Push', ex: [{ id: 'sq', sets: 4, rest: 90 }] }], at = h => d0 + h * H;
  let B = app({ program: prog }, undefined, plan), f = B.n('fuel', { now: at(12) }), k = f.takes.map(x => x.k).join(); ok('jour de séance : avant et après', k === 'pre,post' && f.takes[0].at === at(17.5) && f.takes[1].p >= 20 && f.due === '', f.takes);
  ok('rien à confirmer avant l\'heure, puis la collation, jamais l\'après sans séance faite', B.n('fuel', { now: at(18) }).due === 'pre' && B.n('fuel', { now: at(22) }).due === '');
  ok('sans Premium, aucun rappel', B.N.fuelReminders(at(9)).length === 0); B.n('fuelpro', { on: true }); let L = B.N.fuelReminders(at(9)); ok('un seul rappel, eau désactivée', L.length === 1 && L[0].k === 'pre' && L[0].at === at(17.5), L);
  ok('heure annoncée', /vers 19 h\./.test(L[0].body), L[0].body);
  B.n('fuelact', { a: 'later', k: 'pre', day: f.day }); ok('plus tard : 30 minutes', Math.abs(B.n('fuel').takes[0].until - Date.now() - 18e5) < 5e3 && B.n('day', {}).kcal === 0);
  B.n('fuelact', { a: 'take', k: 'pre', day: f.day }); const kc = B.n('day', {}).kcal; B.n('fuelact', { a: 'take', k: 'pre', day: f.day }); ok('prise ajoutée au journal, une seule fois', kc > 100 && B.n('day', {}).kcal === kc && B.n('fuel').takes[0].st === 1, kc);
  ok('prise confirmée : plus de rappel', B.N.fuelReminders(at(9)).length === 0); B.n('fuelact', { a: 'undo', k: 'pre', day: f.day }); ok('annuler retire du journal', B.n('day', {}).kcal === 0 && B.n('fuel').takes[0].st === 0);
  B.n('fuelact', { a: 'skip', k: 'pre', day: f.day }); ok('sauter ne touche pas au journal', B.n('fuel').takes[0].st === 2 && B.n('day', {}).kcal === 0); ok('action inconnue refusée', !B.n('fuelact', { a: 'x', k: 'pre' }).ok && !B.n('fuelact', { a: 'take', k: 'constructor' }).ok);
  const fin = d0 + 10 * H, dn = app({ log: [{ id: 'a', name: 'Push', start: fin - H, end: fin, ex: [{ id: 'sq', sets: [{ kg: 100, r: 5 }] }] }] }); dn.n('fuelpro', { on: true }); L = dn.N.fuelReminders(fin + 1); ok('séance finie : protéines 10 min après', L.length === 1 && L[0].k === 'post' && L[0].at === fin + 6e5, L); ok('protéines à confirmer', dn.n('fuel', { now: fin + 7e5 }).due === 'post');
  B = app({}); B.n('fuelpro', { on: true }); ok('repos : rien par défaut', B.n('fuel').takes.length === 0); B.n('fuelset', { rest: true, prot: 'skyr' }); f = B.n('fuel', { now: at(17) }); ok('repos activé : 16 h, skyr', f.due === 'rest' && f.takes[0].at === at(16) && f.takes[0].n === 'Skyr', f.takes);
  B.n('setprefs', { diet: ['lait'] }); f = B.n('fuel'); ok('sans lait : ni whey ni skyr', !/Whey|Skyr/.test(JSON.stringify(f.takes)) && f.takes[0].p >= 15, f.takes); B.n('setprefs', { diet: ['lait', 'oeuf'] }); ok('sans lait ni œuf', B.n('fuel').takes[0].n === 'Tofu');
  B = app({}, undefined, plan); B.n('fuelpro', { on: true }); B.n('fuelset', { water: true, pre: false, post: false }); f = B.n('fuel', { now: at(15) }); ok('objectif d\'eau : 2 L, et 50 cl de plus avec une séance', f.water.goal === 10 && f.water.extra === 2 && f.water.due, f.water);
  L = B.N.fuelReminders(at(9)); ok('eau : 3 jours, jamais la nuit', L.length === 18 && L.every(x => { const h = new Date(x.at).getHours(); return h >= 10 && h <= 20; }), L.length);
  for (let i = 0; i < 5; i++) B.n('fuelact', { a: 'drink', n: 2 }); ok('objectif atteint : plus de rappel aujourd\'hui', B.n('fuel', { now: at(15) }).water.n === 10 && !B.n('fuel', { now: at(15) }).water.due && B.N.fuelReminders(at(9)).every(x => x.day !== f.day));
  ok('retirer un verre', (B.n('water', { t: d0, d: -1 }), B.n('fuel').water.n === 9)); B.n('fuelset', { goal: 99 }); ok('objectif borné', B.n('fuel').water.base === 16); B.n('fuelset', { goal: 0 }); ok('retour au repère', B.n('fuel').water.base === 8);
  ok('femme : 1,75 L', app({ tools: { cal: { sex: 'f' } } }).n('fuel').water.goal === 7); }
console.log(bad ? bad + ' échec(s)' : 'tout passe'); process.exit(bad ? 1 : 0);
