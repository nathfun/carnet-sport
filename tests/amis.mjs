/* S'entraîner avec ses amis : réponses, comparaison, séance refaite avec mes charges, carte de fin. node tests/amis.mjs */
import vm from 'node:vm'; import fs from 'node:fs';
let bad = 0; const ok = (n, c, x) => { if (!c) bad++; console.log((c ? '  ok  ' : '  NON ') + n + (c ? '' : ' → ' + JSON.stringify(x))); };
const { default: W } = await import('../worker/index.js'), m = new Map(); let ip = 0;
const KV = { async get(k, t) { const v = m.get(k); return v == null ? null : t === 'json' ? JSON.parse(v) : v; }, async getWithMetadata(k) { return { value: m.get(k) ?? null, metadata: null }; }, async put(k, v) { m.set(k, v); }, async delete(k) { m.delete(k); }, async list({ prefix = '' } = {}) { return { keys: [...m.keys()].filter(k => k.startsWith(prefix)).map(name => ({ name })), list_complete: true }; } };
const env = { KV, DEV: '1', SYNC_KEY: 'k'.repeat(20) };
const call = async (p, t, method = 'GET', b) => { const r = await W.fetch(new Request('https://x.dev' + p, { method, headers: { 'Content-Type': 'application/json', 'CF-Connecting-IP': '1.1.1.' + (ip++ % 250), ...(t ? { Authorization: 'Bearer ' + t } : {}) }, body: b ? JSON.stringify(b) : undefined }), env, { waitUntil() { } }); return { s: r.status, j: await r.json().catch(() => null) }; };
await call('/auth/claim', null, 'POST', { u: 'nathan', name: 'Nathan', pass: 'secret12' });
const T = {}; for (const u of ['lea', 'tom', 'max', 'ana', 'zoe']) T[u] = (await call('/auth/register', null, 'POST', { u, name: u, pass: 'secret12', email: u + '@ex.com' })).j.token;
const pals = async (a, b) => { await call('/social/request', T[a], 'POST', { u: b }); await call('/social/accept', T[b], 'POST', { u: a }); }; for (const u of ['tom', 'max', 'zoe']) await pals('lea', u); await pals('tom', 'max');
const D = 864e5, now = Date.now(), set = (kg, r, t) => ({ kg, r, ...(t ? { t } : {}) }), ex = (id, ...sets) => ({ id, n: id === 'bench' ? 'Développé couché barre' : id, sets }), g = (id, d, ...e) => ({ id, start: now - d * D, end: now - d * D + 36e5, name: 'Haut', ex: e });
const log = (u, L) => m.set('st:' + u, JSON.stringify({ rev: 1, data: { log: L } }));
log('lea', [g('l1', 0.01, ex('bench', set(60, 5, 'e'), set(45, 8)), ex('gainage', set(0, 40))), g('l2', 70, ex('bench', set(37.5, 8)))]);
log('tom', [g('t1', 1, ex('bench', set('82,5', 5), set(80, 8)), ex('squat', set(100, 5))), { ...g('t2', 2, ex('bench', set(200, 1))), hide: true }, g('t3', 120, ex('bench', set(150, 1)))]);
log('max', [g('m1', 1, ex('bench', set(95, 5)))]); log('zoe', [g('z1', 1, ex('bench', set(99, 5)))]); log('ana', [g('a1', 1, ex('bench', set(140, 5)))]);
await call('/social/privacy', T.max, 'POST', { share: { loads: false } }); await call('/social/privacy', T.zoe, 'POST', { share: { rank: false } });

let r = await call('/social/versus', T.lea), b = r.j.exs[0], tom = b.rows.find(x => x.u === 'tom'), me = b.rows.find(x => x.me);
ok('l\'exercice que nous faisons tous les deux', r.s === 200 && r.j.exs.length === 1 && b.i === 'bench' && b.n === 'Développé couché barre', r.j);
ok('seulement les amis qui montrent leurs charges et acceptent les classements', b.rows.map(x => x.u).join() === 'tom,lea', b.rows); ok('échauffement ignoré, meilleure charge et répétitions', me.kg === 45 && me.r === 8, me);
ok('séance cachée ou trop ancienne ignorée', tom.kg === 82.5 && tom.r === 5, tom); ok('12 semaines, la plus récente à la fin', me.w.length === 12 && me.w[11] === 45 && me.w.filter(Boolean).length === 2, me.w);
r = await call('/social/versus?ex=squat', T.lea); ok('un exercice que je n\'ai jamais fait peut être ouvert', r.j.exs[0].i === 'squat' && r.j.exs[0].rows.length === 1, r.j); ok('sans compte : refusé', (await call('/social/versus')).s === 401);
await call('/social/block', T.tom, 'POST', { u: 'lea' }); ok('bloquée : plus visible', !JSON.stringify((await call('/social/versus', T.lea)).j).includes('"tom"')); await call('/social/unblock', T.tom, 'POST', { u: 'lea' }); await pals('lea', 'tom');

r = await call('/social/act/tom/t1', T.lea); ok('la séance donne l\'identifiant de chaque exercice', r.j.act.exos[0].i === 'bench', r.j.act.exos); r = await call('/social/act/max/m1', T.lea); ok('charges masquées : l\'exercice sans les charges', r.j.act.exos[0].i === 'bench' && !r.j.act.exos[0].s && !r.j.act.exos[0].best, r.j.act.exos);

const say = (t, txt, re, owner = 'tom', id = 't1') => call('/social/comment', T[t], 'POST', { owner, id, txt, re });
r = await say('max', 'Propre'); const c1 = r.j.comments[0].id; r = await say('tom', 'Merci', c1); const c2 = r.j.comments[1]; ok('une réponse se range sous son commentaire', c2.re === c1, c2);
r = await say('lea', 'Pareil', c2.id); ok('répondre à une réponse reste dans le même échange', r.j.comments[2].re === c1, r.j.comments); r = await say('lea', 'Seul', 'rien'); ok('réponse à un commentaire disparu : simple commentaire', !r.j.comments[3].re);
const nm = (await call('/notifs', T.max)).j, nt = (await call('/notifs', T.tom)).j; ok('l\'auteur du commentaire est prévenu, avec la bonne séance', nm.some(n => n.type === 'reply' && n.from === 'tom' && n.own === 'tom' && n.act === 't1'), nm); ok('le propriétaire n\'est prévenu qu\'une fois par message', nt.filter(n => n.type === 'comment' && n.from === 'lea').length === 2 && !nt.some(n => n.type === 'reply' && n.from === 'lea'), nt);
r = await call('/social/uncomment', T.max, 'POST', { owner: 'tom', id: 't1', cid: c1 }); ok('effacer un commentaire garde les réponses des autres', r.j.comments.length === 3, r.j);

/* ---------- mon téléphone ---------- */
const S = { lib: [{ id: 'c_moi', n: 'Tirage Maison', sets: 3, reps: '10', rest: 90 }], program: [], log: [], set: {} }, lib = new Map([['bench', { id: 'bench', n: 'Développé couché barre', sets: 4, reps: '6-8', rest: 150 }], ['squat', { id: 'squat', n: 'Squat barre', sets: 4, reps: '6-8', rest: 150 }]]);
const w = { CARNET: { S: () => S, save() { }, allEx: () => new Map([...lib, ...S.lib.map(e => [e.id, e])]), streak: () => ({ n: 6 }), lastSets: id => { for (const l of [...S.log].reverse()) { const e = l.ex.find(x => x.id === id && x.sets.length); if (e) return e.sets; } return null; } } }, ctx = vm.createContext({ window: w });
vm.runInContext(fs.readFileSync(new URL('../ami.js', import.meta.url), 'utf8'), ctx); const A = w.AMI;
const t0 = now - 3 * D; S.log.push({ id: 'n0', start: t0 - 7 * D, end: t0 - 7 * D + 1, ex: [ex('bench', set(80, 8))] }, { id: 'n1', name: 'Push', start: t0, end: t0 + 54 * 6e4, vol: 1980, prs: ['Développé couché barre'], ex: [ex('bench', set(90, 5, 'e'), set(82.5, 8), set(80, 8))] });
const his = [{ i: 'bench', n: 'Développé couché barre', s: [set(40, 8), set(40, 10)] }, { i: 'squat', n: 'Squat barre', s: [set(60, 5)] }, { i: 'c_lea', n: 'tirage maison', s: [set(20, 12)] }, { i: 'c_x', n: 'Mouvement de Léa', sets: 4 }];
let q = A.call('amiprep', { exos: his }).rows; ok('mes charges, pas les siennes, sans l\'échauffement', q[0].his === 40 && q[0].mine === 82.5 && q[0].reps === '8-10' && q[0].sets === 2, q[0]); ok('jamais fait : à choisir', !q[1].done && q[1].mine === 0);
ok('même exercice inventé : retrouvé par son nom', q[2].id === 'c_moi', q[2]); ok('exercice inconnu : gardé, sans rien créer avant l\'accord', q[3].id === '' && S.lib.length === 1);
q = A.call('amiadd', { exos: his, name: 'Haut du corps', who: 'Léa' }); const p = S.program[0]; ok('la séance est dans les miennes', p.id === q.id && p.name === 'Haut du corps' && p.sub.includes('Léa') && p.ex.length === 4 && q.sets === 8, q); ok('l\'exercice inconnu est créé une seule fois', S.lib.length === 2 && p.ex[3].id === S.lib[1].id && A.call('amiprep', { exos: his }).rows[3].id === S.lib[1].id);
ok('aucune charge de l\'ami dans ma séance', !JSON.stringify(p).includes('kg'));
q = A.call('amicard', { id: 'n1' }); ok('carte : record avec l\'ancien', q.rec.kg === 82.5 && q.rec.old === 80 && q.rec.r === 8, q); ok('carte : durée, séries, semaines', q.min === 54 && q.sets === 2 && q.streak === 6 && q.weeks.length === 8 && q.weeks.reduce((a, x) => a + x, 0) === 2, q);
let no = ''; try { A.call('amiadd', { exos: [] }); } catch (e) { no = e.message; } ok('séance vide refusée', !!no);
console.log(bad ? bad + ' échec(s)' : 'tout passe'); process.exit(bad ? 1 : 0);
