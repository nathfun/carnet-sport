#!/usr/bin/env python3
"""Prépare les démonstrations dessinées pour l'iPhone et l'Apple Watch : ios/Shared/Demos/demos.bin

    python3 tools/demos/demos.py

Les dessins sont dans dessin.js, corps.js, outils.js et exos*.js (galerie.html pour les voir bouger).
Chaque coordonnée est une fonction lisse de l'avancée du mouvement (0 à 1), gardée sous forme de
quelques coefficients de Tchebychev : pas d'images, un mouvement continu et un fichier minuscule.
Le lecteur est ios/Shared/ExoDemo.swift (même format, à changer ensemble)."""
import json, lzma, math, os, re, struct, subprocess, sys, tempfile
from concurrent.futures import ProcessPoolExecutor, ThreadPoolExecutor
ICI = os.path.dirname(os.path.abspath(__file__)); SORTIE = os.path.join(ICI, '../../ios/Shared/Demos/demos.bin')
N = 24; FIN = (48, 72, 120)  # FIN : essais plus précis pour les mouvements qui ont un à-coup
PAS = 0.1; MAX_ERR = 0.75
def source():
    s = '\n'.join(open(os.path.join(ICI, f + '.js'), encoding='utf8').read() for f in ('dessin', 'corps', 'outils', *(f'exos{n}' for n in range(1, 8))))
    def r(a, b):
        nonlocal s
        assert s.count(a) == 1, a; s = s.replace(a, b)
    r('f=n=>n.toFixed(1)', 'f=n=>(+n).toFixed(5)')                       # pas d'arrondi avant la compression
    i = s.index('const eye='); j = s.index('\n', i)                       # les deux états des yeux dans le même dessin
    s = s[:i] + ("const eye=(x,r)=>`<g data-v=\"2\">${L(`M${x-r} 2C${x-1} 5 ${x+1} 5 ${x+r} 2`,INK,2.6)}</g><g data-v=\"1\">"
                 "<ellipse cx=\"${x}\" cy=\"1\" rx=\"${r}\" ry=\"${f(5.6-1.2*(H.ef||0))}\" fill=\"${INK}\"/><circle cx=\"${x+1.5}\" cy=\"-1\" r=\"1.4\" fill=\"#fff\"/></g>`;") + s[j:]
    return s
def run(src, ids, n=N):
    with tempfile.NamedTemporaryFile('w', suffix='.js', delete=False, encoding='utf8') as t:
        t.write(src + f'\nconst IDS={json.dumps(ids)},NODES={n};\n' + open(os.path.join(ICI, 'export.js'), encoding='utf8').read())
    try: p = subprocess.run(['osascript', '-l', 'JavaScript', t.name], capture_output=True, text=True)
    finally: os.unlink(t.name)
    if p.returncode: sys.exit(p.stderr)
    return json.loads(p.stdout)
COS = {n: [[math.cos(math.pi * m * (j + .5) / n) for j in range(n)] for m in range(n)] for n in (N, *FIN)}
def cheb(ys):
    """coefficients entiers (pas de 0,1) ; les nœuds sont rangés de k=0 à k=1, donc le signe alterne"""
    n = len(ys)
    if max(ys) - min(ys) < PAS / 2: return [round(sum(ys) / n / PAS)] + [0] * (n - 1)
    return [round((1 if m == 0 else 2) / n * sum(y * k for y, k in zip(ys, COS[n][m])) * (-1) ** m / PAS) for m in range(n)]
def ev(c, k):
    x = 2 * k - 1; b1 = b2 = 0.0
    for a in reversed(c[1:]): b1, b2 = 2 * x * b1 - b2 + a * PAS, b1
    return x * b1 - b2 + c[0] * PAS
def zz(o, n):
    n = n * 2 if n >= 0 else -n * 2 - 1
    while n > 127: o.append(n & 127 | 128); n >>= 7
    o.append(n)
COULEURS = []
def couleur(c):
    if c.startswith('#') and len(c) == 4: c = '#' + ''.join(x * 2 for x in c[1:])
    if c not in COULEURS: COULEURS.append(c)
    return COULEURS.index(c)
FORMES = []
def forme(s):
    if s not in FORMES: FORMES.append(s)
    return FORMES.index(s)
def init(c, f): COULEURS[:] = c; FORMES[:] = f
def coder(e):
    """une démo : en-tête, géométries uniques, puis tracés"""
    geo, idx, ops, pos, pire = [], {}, [], 0, 0
    cols = lambda key, a, b: list(zip(*[f[a:b] for f in e[key]]))
    def geom(s):
        nonlocal pos, pire
        n = 2 * sum({'M': 1, 'L': 1, 'C': 3, 'Z': 0}[x] for x in s); a, b = pos, pos + n; pos = b
        base = [cheb(y) for y in cols('base', a, b)]
        dl = lambda key, d: [cheb([(p - q) * d for p, q in zip(y, z)]) for y, z in zip(cols(key, a, b), cols('base', a, b))]
        ef, v = dl('ef', 1), dl('v', 5)
        for i, c in enumerate(base):
            for j, f in enumerate(e['test']): pire = max(pire, abs(ev(c, j / 32) - f[a + i]))
        deg = lambda l: max([max([m + 1 for m, x in enumerate(c) if x] or [0]) for c in l] or [0])
        cle = (s, tuple(map(tuple, base)), tuple(map(tuple, ef)), tuple(map(tuple, v)))
        if cle not in idx: idx[cle] = len(geo); geo.append((s, base, max(1, deg(base)), ef, deg(ef), v, deg(v)))
        return idx[cle]
    for i, x in enumerate(e['el']):
        g = geom(x['s']); cl = [geom(s) for s in x['c']]
        ops.append((x, g, cl, e['op'][i], e['op1'][i]))
    o = bytearray()
    zz(o, len(geo))
    for s, _, d0, _, d1, _, d2 in geo: zz(o, forme(s)); o += bytes([d0, d1, d2])
    for sel, deg in ((1, 2), (3, 4), (5, 6)):                             # par degré, chaque point par rapport au précédent
        for m in range(len(e['base'])):
            for g in geo:
                if m < g[deg]:
                    px = py = 0
                    for i in range(0, len(g[sel]), 2):
                        x, y = g[sel][i][m], g[sel][i + 1][m]; zz(o, x - px); zz(o, y - py); px, py = x, y
    zz(o, len(ops))
    for x, g, cl, o0, o1 in ops:
        zz(o, g); o += bytes([x['t'] | x['v'] << 1 | x['d'] << 3 | len(cl) << 4, couleur(x['col']), round(x['w'] * 10), round(o0 * 100), round(o1 * 100)])
        for k in cl: zz(o, k)
    return bytes(o), pire
def main():
    noms = {l.split('|')[0]: l.split('|')[1] for l in open(os.path.join(ICI, '..', '..', 'library.js'), encoding='utf-8') if l.count('|') >= 5}
    noms['tirvert'] = noms.get('tirvert') or noms.get('tirage')
    src = source(); ids = re.findall(r"^(\w+):\{(?:qui|ecc|nom|vb|cy|d|a):", src, re.M); ids = ['tirvert' if i == 'tirage' else i for i in ids]
    lots = [ids[i::20] for i in range(20)]  # osascript ne rend pas les très longs textes : petits lots
    with ThreadPoolExecutor(6) as p: r = {e['id']: e for l in p.map(lambda x: run(src, x), lots) for e in l}
    for i in ids:
        for x in r[i]['el']: couleur(x['col']); [forme(s) for s in (x['s'], *x['c'])]
    with ProcessPoolExecutor(5, initializer=init, initargs=(COULEURS, FORMES)) as p:
        c = dict(zip(ids, p.map(coder, [r[i] for i in ids])))
        for n in FIN:
            durs = [i for i in ids if c[i][1] > MAX_ERR]
            if not durs: break
            fins = [e for l in ThreadPoolExecutor(6).map(lambda x: run(src, x, n), [durs[i::16] for i in range(16) if durs[i::16]]) for e in l]
            c.update((e['id'], x) for e, x in zip(fins, p.map(coder, fins)))
    blocs = [c[i][0] for i in ids]; pires = [(c[i][1], i) for i in ids]
    tete = {'couleurs': COULEURS, 'formes': FORMES, 'demos': [{'id': i, 'nom': noms.get(i) or r[i]['nom'], 'ecc': r[i]['ecc'], 'a': r[i]['a'], 'b': r[i]['b'], 'vb': r[i]['vb'], 'n': len(b)} for i, b in zip(ids, blocs)]}
    j = json.dumps(tete, ensure_ascii=False, separators=(',', ':')).encode()
    brut = struct.pack('<I', len(j)) + j + b''.join(blocs)
    z = lzma.compress(brut, format=lzma.FORMAT_XZ, check=lzma.CHECK_CRC32, preset=9 | lzma.PRESET_EXTREME)
    os.makedirs(os.path.dirname(SORTIE), exist_ok=True); open(SORTIE, 'wb').write(z)
    pires.sort(reverse=True)
    print(f'{len(ids)} démos, {len(brut) / 1024:.0f} Ko bruts, {len(z) / 1024:.0f} Ko dans l\'app ; écart le plus grand : ' + ', '.join(f'{i} {w:.2f}' for w, i in pires[:6]))
    if len(sys.argv) > 1: json.dump({i: [r[i]['test'][x] for x in (0, 11, 21, 32)] for i in ids}, open(sys.argv[1], 'w'))
    if pires[0][0] > 2: print('ATTENTION : écart trop grand')  # 2 sur 400 de large : invisible
if __name__ == '__main__': main()
