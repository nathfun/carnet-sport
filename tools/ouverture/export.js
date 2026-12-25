/* Transforme la maquette animée (maquette.html) en images et en mouvements pour l'app iPhone :
     node tools/ouverture/export.js [chemin de gsap.min.js]
   Chaque dessin qui bouge devient un PNG transparent (Assets.xcassets/Ouverture), et la ligne de temps
   devient ouverture.json : pour chaque dessin, sa position 60 fois par seconde, réduite aux images utiles.
   V3Opening.swift ne fait que rejouer ce fichier : pour changer une animation, on change la maquette puis on relance. */
const { chromium } = require('playwright'), fs = require('fs'), path = require('path');
const root = path.resolve(__dirname, '../../ios/CarnetSport'), out = path.join(root, 'Assets.xcassets/Ouverture'), gsap = process.argv[2];
(async () => {
  const b = await chromium.launch(), ctx = await b.newContext({ viewport: { width: 900, height: 900 } }), p = await ctx.newPage();
  await p.route('**/*', r => { const u = r.request().url(); return u.includes('gsap') && gsap ? r.fulfill({ path: gsap, contentType: 'text/javascript' }) : u.startsWith('file') || u.includes('gsap') ? r.continue() : r.abort(); });
  await p.goto('file://' + path.join(__dirname, 'maquette.html')); await p.waitForFunction(() => window.__m);
  const data = await p.evaluate(() => {
    const { tl, stops, idle } = __m, svg = document.querySelector('#art'), T = tl.duration(), N = Math.round(T * 60) + 1;
    idle.pause(0); tl.pause(0);
    document.querySelector('#ph').style.transform = 'none';
    const moving = new Set([...tl.getChildren(), ...idle.getChildren()].flatMap(t => t.targets ? t.targets() : []).filter(e => e instanceof SVGElement));
    const has = e => [...moving].some(m => m !== e && e.contains(m)), list = [];
    const special = { hb: 'hero', panel: 'panel', brand: 'brand', pulse: 'pulse' };
    const clean = e => { const c = e.cloneNode(true); c.removeAttribute('transform'); c.removeAttribute('style'); c.removeAttribute('data-svg-origin'); if (/#cl[13]\)/.test(c.getAttribute('clip-path') || '')) c.removeAttribute('clip-path'); if (moving.has(e)) c.removeAttribute('opacity'); c.removeAttribute('id'); c.removeAttribute('class'); for (const n of c.querySelectorAll('*')) for (const a of ['style', 'data-svg-origin', 'class']) n.removeAttribute(a); return c.outerHTML; };
    // getBBox ignore l'épaisseur des traits : sans cette marge, les traits épais sont coupés net au bord de l'image.
    const half = (e, own = true, z = 1) => { const m = own && e.transform?.baseVal.consolidate()?.matrix, k = z * (m ? Math.max(Math.hypot(m.a, m.b), Math.hypot(m.c, m.d)) : 1), c = getComputedStyle(e); return Math.max(c.stroke !== 'none' ? parseFloat(c.strokeWidth) / 2 * k : 0, ...[...e.children].map(x => half(x, true, k))); };
    const grow = (r, g) => ({ x: r.x - g, y: r.y - g, width: r.width + g * 2, height: r.height + g * 2 });
    const walk = e => {
      if (e.tagName === 'defs') return;
      if (special[e.id]) return list.push({ el: e, kind: special[e.id] });
      if (!has(e)) return list.push({ el: e, html: clean(e), box: grow(e.getBBox(), half(e, false)) });
      let run = [];
      const flush = () => { if (!run.length) return; const bb = run.map(x => { const r = x.getBBox(), m = x.transform.baseVal.consolidate()?.matrix; const pts = [[r.x, r.y], [r.x + r.width, r.y], [r.x, r.y + r.height], [r.x + r.width, r.y + r.height]].map(([X, Y]) => m ? [m.a * X + m.c * Y + m.e, m.b * X + m.d * Y + m.f] : [X, Y]); return pts; }).flat(); const xs = bb.map(q => q[0]), ys = bb.map(q => q[1]); const x = Math.min(...xs), y = Math.min(...ys); list.push({ el: e, html: run.map(n => n.outerHTML).join(''), box: grow({ x, y, width: Math.max(...xs) - x, height: Math.max(...ys) - y }, Math.max(...run.map(n => half(n)))) }); run = []; };
      for (const c of e.children) { if (c.tagName === 'defs') continue; if (moving.has(c) || has(c) || special[c.id]) { flush(); walk(c); } else run.push(c); }
      flush();
    };
    [...svg.children].forEach(c => walk(c));
    const idleOf = e => { const q = s => e.closest(s); return q('.eye') ? (q('#fi') ? 'blinkfi' : q('#man4') || q('#man5') ? 'blinkman' : 'blink') : q('#pup') ? 'pup' : q('#fi') ? 'fi' : q('#z1,#z2,#z3,#z4,#z5') ? 'z' : q('#bob4,#bob5') ? 'man' : ''; };
    const clips = { cl1: '#s1', cl3: '#s3' }, frames = Object.fromEntries(Object.entries(clips).map(([k, s]) => [k, document.querySelector(s)]));
    const items = [...list, ...Object.entries(frames).map(([k, el]) => ({ el, kind: 'clip', name: k })), { el: document.querySelector('#fi'), kind: 'flamme' }];
    for (const s of items) { s.idle = idleOf(s.el); s.clip = (s.el.closest('[clip-path]')?.getAttribute('clip-path') || '').replace(/url\(#(.*)\)/, '$1'); if (!clips[s.clip]) s.clip = ''; s.raw = []; }
    for (let i = 0; i < N; i++) {
      tl.time(Math.min(i / 60, T), true); const memo = new Map([[svg, 1]]);
      const op = e => { if (memo.has(e)) return memo.get(e); const c = getComputedStyle(e), v = (c.visibility === 'hidden' ? 0 : +c.opacity) * op(e.parentNode); memo.set(e, v); return v; };
      for (const s of items) { const m = s.el.getCTM(), v = [m.a, m.b, m.c, m.d, m.e, m.f, op(s.el)]; if (s.kind === 'pulse') v.push(1 - parseFloat(getComputedStyle(s.el).strokeDashoffset)); s.raw.push(v); }
    }
    const defs = svg.querySelector('defs').innerHTML, css = d => { document.querySelector('#s').classList.toggle('dark', d); const c = getComputedStyle(document.querySelector('#s')); return Object.fromEntries(['bg', 'ink', 'line', 'k', 'kw', 'star', 'h1', 'h2', 'l1', 'l2', 'l3'].map(k => ['--' + k, c.getPropertyValue('--' + k).trim()])); };
    return { defs, light: css(false), dark: css(true), N, stops, labels: tl.labels, items: items.map(({ el, box, ...s }) => ({ ...s, box: box && [box.x, box.y, box.width, box.height] })) };
  });
  // ---- mouvements : on garde une image clé seulement quand la ligne droite ne suffit plus ----
  const round = (v, n) => +v.toFixed(n), images = new Map();
  for (const s of data.items) {
    const B = s.box || [-150, -150, 300, 300], cor = [[B[0], B[1]], [B[0] + B[2], B[1]], [B[0], B[1] + B[3]], [B[0] + B[2], B[1] + B[3]]], R = s.raw, seen = R.map(v => s.kind === 'clip' || (v[6] > .004 && Math.abs(v[0] * v[3] - v[1] * v[2]) > 1e-6));
    s.max = Math.max(0, ...R.map((v, i) => seen[i] ? Math.max(Math.hypot(v[0], v[1]), Math.hypot(v[2], v[3])) : 0));
    let last = null; for (let i = 0; i < R.length; i++) { if (seen[i]) last = R[i]; else if (last) R[i] = [...last.slice(0, 6), 0, ...last.slice(7)]; }
    last = null; for (let i = R.length - 1; i >= 0; i--) { if (seen[i]) last = R[i]; else if (last && R[i][6] !== 0 || last && !seen.slice(0, i).some(Boolean)) R[i] = [...last.slice(0, 6), 0, ...last.slice(7)]; }
    const keys = [0], fits = (a, z) => { for (let i = a + 1; i < z; i++) { const t = (i - a) / (z - a), v = R[a].map((x, k) => x + (R[z][k] - x) * t), w = R[i]; if (Math.abs(v[6] - w[6]) > .02 || (v.length > 7 && Math.abs(v[7] - w[7]) > .01)) return false; for (const [x, y] of cor) if (Math.abs((v[0] - w[0]) * x + (v[2] - w[2]) * y + v[4] - w[4]) > .3 || Math.abs((v[1] - w[1]) * x + (v[3] - w[3]) * y + v[5] - w[5]) > .3) return false; } return true; };
    let a = 0; while (a < R.length - 1) { let lo = a + 1, step = 2; while (a + step < R.length && fits(a, a + step)) { lo = a + step; step *= 2; } let hi = Math.min(a + step, R.length); while (hi - lo > 1) { const m = (lo + hi) >> 1; fits(a, m) ? lo = m : hi = m; } keys.push(lo); a = lo; }
    s.f = keys; s.v = keys.flatMap(k => R[k].map((x, i) => round(x, i < 4 ? 4 : i < 6 ? 2 : 3)));
    if (s.html && s.max > 0) { const im = images.get(s.html) || { html: s.html, box: B, max: 0 }; im.max = Math.max(im.max, s.max); images.set(s.html, im); }
  }
  // ---- images ----
  fs.rmSync(out, { recursive: true, force: true }); fs.mkdirSync(out, { recursive: true }); fs.writeFileSync(path.join(out, 'Contents.json'), '{"info":{"author":"xcode","version":1}}\n');
  const q = await ctx.newPage(); await q.setViewportSize({ width: 1600, height: 1600 }); let n = 0, bytes = 0;
  const shot = async (im, vars) => { const pad = 8, [x, y, w, h] = im.box, X = x - pad, Y = y - pad, W = w + pad * 2, H = h + pad * 2, k = Math.min(3.3 * im.max, 1500 / Math.max(W, H)), pw = Math.ceil(W * k), ph = Math.ceil(H * k), sub = t => t.replace(/var\((--[a-z0-9]+)\)/g, (_, v) => vars[v]);
    im.r = [X, Y, pw / k, ph / k]; await q.setContent(`<body style="margin:0"><svg xmlns="http://www.w3.org/2000/svg" width="${pw}" height="${ph}" viewBox="${X} ${Y} ${pw / k} ${ph / k}" style="display:block"><defs>${sub(data.defs)}</defs>${sub(im.html)}</svg>`); return q.screenshot({ clip: { x: 0, y: 0, width: pw, height: ph }, omitBackground: true }); };
  const save = (name, png) => { const d = path.join(out, name + '.imageset'); fs.mkdirSync(d); fs.writeFileSync(path.join(d, name + '.png'), png); fs.writeFileSync(path.join(d, 'Contents.json'), JSON.stringify({ images: [{ filename: name + '.png', idiom: 'universal' }], info: { author: 'xcode', version: 1 } }) + '\n'); bytes += png.length; };
  for (const im of images.values()) { im.name = 'ouv' + n++; const l = await shot(im, data.light); save(im.name, l); const d = await shot(im, data.dark); if (Buffer.compare(l, d)) { save(im.name + 'n', d); im.night = true; } }
  const sprites = data.items.filter(s => s.kind || s.max > 0).map(s => { const im = s.html && images.get(s.html); return { ...(im ? { i: im.name, ...(im.night ? { n: true } : {}), r: im.r.map(x => round(x, 2)) } : { k: s.kind }), ...(s.name ? { id: s.name } : {}), ...(s.idle ? { m: s.idle } : {}), ...(s.clip ? { c: s.clip } : {}), f: s.f, v: s.v }; });
  fs.mkdirSync(path.join(root, 'Ouverture'), { recursive: true });
  const j = JSON.stringify({ stops: data.stops, starts: data.labels, sprites }); fs.writeFileSync(path.join(root, 'Ouverture/ouverture.json'), j);
  console.log(`${sprites.length} éléments, ${images.size} dessins, ${Math.round(bytes / 1024)} Ko d'images, ${Math.round(j.length / 1024)} Ko de mouvements`); await b.close();
})();
