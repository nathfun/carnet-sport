/* Corriger et supprimer une séance enregistrée, puis la synchro entre deux appareils. node tests/seance.mjs */
import vm from 'node:vm'; import fs from 'node:fs';
let bad = 0; const ok = (n, c, x) => { if (!c) bad++; console.log((c ? '  ok  ' : '  NON ') + n + (c ? '' : ' → ' + JSON.stringify(x))); };
const read = f => fs.readFileSync(new URL('../' + f, import.meta.url), 'utf8'), copy = o => JSON.parse(JSON.stringify(o)), D = 864e5, now = Date.now(), wait = ms => new Promise(r => setTimeout(r, ms));
const { default: W } = await import('../worker/index.js'), kv = new Map();
const env = { DEV: '1', SYNC_KEY: 'k'.repeat(20), KV: { async get(k, t) { const v = kv.get(k); return v == null ? null : t === 'json' ? JSON.parse(v) : v; }, async getWithMetadata(k) { return { value: kv.get(k) ?? null }; }, async put(k, v) { kv.set(k, v); }, async delete(k) { kv.delete(k); }, async list({ prefix = '' } = {}) { return { keys: [...kv.keys()].filter(k => k.startsWith(prefix)).map(name => ({ name })), list_complete: true }; } } };
let ip = 0; const call = async (p, t, m = 'GET', b) => { const r = await W.fetch(new Request('https://x.dev' + p, { method: m, headers: { 'Content-Type': 'application/json', 'CF-Connecting-IP': '1.1.1.' + (ip++ % 250), ...(t ? { Authorization: 'Bearer ' + t } : {}) }, body: b ? JSON.stringify(b) : undefined }), env, { waitUntil() { } }); return { s: r.status, j: await r.json().catch(() => null) }; };
await call('/auth/claim', null, 'POST', { u: 'nathan', name: 'Nathan', pass: 'secret12' });
const reg = async u => (await call('/auth/register', null, 'POST', { u, name: u, pass: 'secret12', email: u + '@ex.com' })).j.token, T = await reg('lea'), F = await reg('tom');
await call('/social/request', T, 'POST', { u: 'tom' }); await call('/social/accept', F, 'POST', { u: 'lea' });

/* Un appareil : seance.js et sync.js, reliés au vrai code du serveur. */
function app(S) {
  const store = new Map([['carnet-sync', JSON.stringify({ token: T, user: { u: 'lea' } })]]), media = [{ k: 7, ex: 'act:r1' }]; let full = false;
  const w = { CARNET_APP: { platform: 'ios' } }, week = t => { const d = new Date(t); d.setHours(0, 0, 0, 0); d.setDate(d.getDate() - (d.getDay() + 6) % 7); return +d; };
  const best = () => { const k = [...new Set(S.log.map(l => week(l.start)))].sort((a, b) => a - b); let n = 0, c = 0, p = 0; for (const x of k) { c = p && Math.round((x - p) / (7 * D)) === 1 ? c + 1 : 1; p = x; n = Math.max(n, c); } return { n: Math.max(n, S.best || 0) }; };
  w.CARNET = { S: () => S, save: () => { if (full) return false; w.SYNC?.track(S); return true; }, render() { }, refreshRec() { }, toast() { }, sheet() { }, bestStreak: best, allEx: () => new Map([['bench', { id: 'bench', n: 'Développé couché' }], ['squat', { id: 'squat', n: 'Squat' }]]),
    media: { ready: async () => { }, list: async ex => media.filter(m => m.ex === ex), tx: async f => { const q = {}; f({ getAll: () => { setTimeout(() => q.onsuccess?.()); q.result = []; return q; }, delete: k => media.splice(media.findIndex(m => m.k === k), 1) }); return true; } } };
  const document = { addEventListener() { }, getElementById: () => null, body: { dataset: {} }, visibilityState: 'visible' };
  const ctx = vm.createContext({ window: w, document, localStorage: { getItem: k => store.get(k) ?? null, setItem: (k, v) => store.set(k, v), removeItem: k => store.delete(k) }, navigator: { onLine: true }, location: { protocol: 'https:', search: '' }, addEventListener() { }, MutationObserver: class { observe() { } }, setTimeout: (f, n) => { const t = setTimeout(f, n); t.unref?.(); return t; }, clearTimeout, setInterval() { }, fetch: (u, o = {}) => W.fetch(new Request(u, { method: o.method || 'GET', headers: { ...o.headers, 'CF-Connecting-IP': '2.2.2.' + (ip++ % 250) }, body: o.body }), env, { waitUntil() { } }), Response, Blob, URL, crypto, console });
  for (const f of ['seance.js', 'sync.js']) vm.runInContext(read(f), ctx);
  return { S, w, media, sync: async choice => { await wait(20); await w.SYNC.run({ choice }); await wait(20); }, fill: v => { full = v; }, go: (f, a) => w.SEANCE.call(f, a) };
}
const set = (kg, r, t) => ({ kg, r, ...(t ? { t } : {}) }), ex = (id, ...sets) => ({ id, n: id === 'bench' ? 'Développé couché' : 'Squat', sets });
const gym = (id, ago, kg, o = {}) => ({ id, sid: 'p1', name: 'Pecs', start: now - ago * D, end: now - ago * D + 3600500, note: '', ex: [ex('bench', set(20, 10, 'e'), { ...set(kg, 8), at: now - ago * D + 60000, watchRow: 1 })], prs: [], vol: kg * 8, ...o });
const base = () => ({ lib: [], program: [], set: { goal: 1 }, badges: {}, best: 3, plans: [], coach: { tone: 'doux', next: { bench: { kg: 90, t: now } } }, coachIA: { day: { g3: { t: 'x' } }, week: {}, chat: [] },
  log: [gym('g1', 15, 60), gym('g2', 8, 100, { prs: ['Développé couché'] }), gym('g3', 1, 80, { watchLayout: [1], pulse: [[now - D, 120, 0]] }), { id: 'r1', kind: 'run', src: 'health', health: true, name: 'Course', start: now - 3 * D, end: now - 3 * D + 18e5, km: 5, sec: 1800, ex: [], vol: 0 }] });
const no = async f => { try { await f(); return ''; } catch (e) { return e.message; } };

/* ---------- supprimer ---------- */
let A = app(base()); await A.sync(); ok('le compte a les 4 activités', JSON.parse(kv.get('st:lea')).data.log.length === 4);
const B = app(copy(A.S)); await B.sync('theirs');
ok('un ami voit la séance dans son fil', JSON.stringify((await call('/social/feed', F)).j).includes('g2'));
await A.go('seancedel', { id: 'g2' }); await A.sync();
ok('séance retirée', !A.S.log.some(l => l.id === 'g2')); ok('le record revient à la séance suivante', A.S.log.find(l => l.id === 'g3').prs.join() === 'Développé couché', A.S.log);
ok('semaines de suite recalculées', A.S.best < 3, A.S.best); ok('la charge conseillée après une autre séance reste', A.S.coach.next.bench.kg === 90);
ok('le serveur ne l\'a plus', !JSON.parse(kv.get('st:lea')).data.log.some(l => l.id === 'g2')); ok('elle quitte le fil des amis', !JSON.stringify((await call('/social/feed', F)).j).includes('g2'));
B.S.log.push(gym('g4', 0.1, 82)); B.w.CARNET.save(); await B.sync(); await A.sync();
ok('un autre appareil ne la fait pas revenir', !B.S.log.some(l => l.id === 'g2') && !A.S.log.some(l => l.id === 'g2') && A.S.log.some(l => l.id === 'g4'), A.S.log.map(l => l.id));
ok('la supprimer deux fois ne gêne pas', (await B.go('seancedel', { id: 'g2' })).ok); { const Z = app({ ...base(), log: [gym('z', 1, 50, { pub: { txt: '', ph: ['a'] } })] }); Z.w.SYNC = null; ok('les photos publiées sont rendues, à effacer du serveur', (await Z.go('seancedel', { id: 'z' })).ph.join() === 'a'); }
await A.go('seancedel', { id: 'r1' }); ok('Apple Santé ne ramène pas la course supprimée', A.w.SEANCE.erased({ kind: 'run', start: now - 3 * D + 30000 }) && !A.w.SEANCE.erased({ kind: 'bike', start: now - 3 * D }) && !A.w.SEANCE.erased({ kind: 'run', start: now - 2 * D })); ok('son tracé part aussi', !A.media.length); await A.sync();
{ const s = JSON.parse(kv.get('st:lea')); s.rev++; s.data.log.push({ id: 'strava_1', src: 'strava', kind: 'run', name: 'x', start: now - 3 * D + 5000, end: now - 3 * D + 18e5, km: 5, ex: [] }); s.data._mt.log = Date.now(); kv.set('st:lea', JSON.stringify(s)); } await A.sync();
ok('Strava ne la ramène pas non plus', !A.S.log.some(l => l.id === 'strava_1') && !JSON.parse(kv.get('st:lea')).data.log.some(l => l.id === 'strava_1'), A.S.log.map(l => l.id));

/* ---------- modifier ---------- */
await B.sync(); let g = A.go('seanceget', { id: 'g3' }); ok('la fiche à corriger', g.minutes === 60 && g.ex[0].sets.length === 2 && g.ex[0].sets[0].t === 'e' && !g.locked, g);
ok('enregistrer sans rien changer ne touche à rien', A.go('seancesave', g).ok && !A.S.log.find(l => l.id === 'g3').editedAt);
const old = copy(A.S.log.find(l => l.id === 'g3')), e = copy(g); e.name = 'Pecs lourd'; e.ex[0].sets[1].kg = '85,5'; e.ex[0].sets.push({ t: 'd', kg: 60, r: 10, d: [{ kg: 40, r: 8 }, { kg: 0, r: 0 }] }); e.ex.push({ id: 'squat', n: '?', sets: [{ t: '', kg: 100, r: 5 }] });
A.go('seancesave', e); let l = A.S.log.find(x => x.id === 'g3');
ok('séries, exercice ajouté, volume', l.name === 'Pecs lourd' && l.ex[1].n === 'Squat' && l.vol === 85.5 * 8 + 600 + 320 + 500 && l.ex[0].sets[2].d.length === 1, l); ok('les horaires exacts et les mesures de la montre restent', l.start === old.start && l.end === old.end && l.ex[0].sets[1].at === old.ex[0].sets[1].at && l.pulse.length === 1 && !l.watchLayout && l.sid === 'p1', l);
ok('l\'ancienne analyse du coach est oubliée', !A.S.coachIA.day.g3);
B.S.log.push(gym('g5', 0.05, 70)); await wait(5); B.w.CARNET.save(); await A.sync(); await B.sync(); await A.sync();
ok('la correction gagne partout, même si l\'autre appareil a enregistré après', [A, B].every(x => x.S.log.find(y => y.id === 'g3').name === 'Pecs lourd' && x.S.log.some(y => y.id === 'g5')), B.S.log.map(x => x.name));
ok('fiche ouverte trop longtemps : refusée', (await no(() => A.go('seancesave', e))).includes('changé'));
g = A.go('seanceget', { id: 'g3' }); A.go('seancesave', { ...g, start: g.start - 2 * D, minutes: 45 }); l = A.S.log.find(x => x.id === 'g3'); ok('date et durée : tout se décale', l.start === old.start - 2 * D && l.end - l.start === 45 * 6e4 && l.pulse[0][0] === old.pulse[0][0] - 2 * D && l.ex[0].sets[1].at === old.ex[0].sets[1].at - 2 * D, l); ok('le journal reste dans l\'ordre', A.S.log.every((x, i, L) => !i || L[i - 1].start <= x.start));
g = A.go('seanceget', { id: 'g3' }); ok('valeurs refusées', (await no(() => A.go('seancesave', { ...g, ex: [] }))).includes('Garde') && (await no(() => A.go('seancesave', { ...g, name: ' ' }))) && (await no(() => A.go('seancesave', { ...g, minutes: 0 }))) && (await no(() => A.go('seancesave', { ...g, start: now + D }))) && (await no(() => A.go('seancesave', { ...g, ex: [{ id: 'zzz', sets: [{ kg: 1, r: 1 }] }] }))));
A.fill(true); const was = JSON.stringify(A.S); ok('appareil plein : rien ne change', (await no(() => A.go('seancedel', { id: 'g3' }))).includes('place') && JSON.stringify(A.S) === was); A.fill(false);
A.S.log.push({ id: 'r2', kind: 'run', src: 'health', health: true, name: 'Course', start: now - 5 * D, end: now - 5 * D + 18e5, km: 5, sec: 1800, ex: [], vol: 0 }, { id: 'c1', kind: 'bike', name: 'Vélo', start: now - 6 * D, end: now - 6 * D + 36e5, km: 20, sec: 3600, kmh: 20, ex: [], vol: 0 });
g = A.go('seanceget', { id: 'r2' }); A.go('seancesave', { ...g, name: 'Footing', minutes: 5, km: 50 }); l = A.S.log.find(x => x.id === 'r2'); ok('sortie importée : le nom change, pas les mesures', l.name === 'Footing' && l.km === 5 && l.sec === 1800 && !l.pace, l);
g = A.go('seanceget', { id: 'c1' }); A.go('seancesave', { ...g, km: '30,5' }); l = A.S.log.find(x => x.id === 'c1'); ok('sortie notée à la main : vitesse recalculée', l.km === 30.5 && l.kmh === 30.5, l);
{ const s = base(); s.log = [s.log[2]]; s.coach.next.bench.t = now; const Z = app(s); Z.w.SYNC = null; await Z.go('seancedel', { id: 'g3' }); ok('la charge conseillée par la séance supprimée disparaît, le reste du coach reste', !Z.S.coach.next.bench && Z.S.coach.tone === 'doux', Z.S.coach); }
console.log(bad ? bad + ' échec(s)' : 'tout passe'); process.exit(bad ? 1 : 0);
