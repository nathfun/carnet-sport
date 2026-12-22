#!/usr/bin/env python3
"""Cherche des photos de plats libres de droits (CC0, domaine public, CC BY) sur Wikimedia Commons.
Tourne dans GitHub Actions. Résultat : des planches de vignettes à relire à l'œil, avec auteur, licence et lien de chaque photo."""
import io, json, os, re, time, urllib.parse, urllib.request
from PIL import Image, ImageDraw
UA = {'User-Agent': 'AntaresApp/1.0 (https://github.com/nathfun/carnet-sport) recipe photo picker'}
def get(u, js=True, n=3):
    for k in range(n):
        try:
            d = urllib.request.urlopen(urllib.request.Request(u, headers=UA), timeout=30).read(); return json.loads(d) if js else d
        except Exception as e: err = e; time.sleep(3 * (k + 1))
    print('  échec', u[:110], err, flush=True); return None
txt = lambda s: re.sub(r'\s+', ' ', re.sub(r'<[^>]+>', '', s or '')).strip()
def pages(q):
    base = dict(action='query', format='json', generator='search', gsrnamespace=6, gsrlimit=40, gsrsearch=q + ' filetype:bitmap', prop='imageinfo', iiprop='url|extmetadata|size', iiextmetadatafilter='LicenseShortName|Artist', iiurlwidth=960)
    out, cont = {}, {}
    for turn in range(6):
        for k in range(4):
            j = get('https://commons.wikimedia.org/w/api.php?' + urllib.parse.urlencode({**base, **cont})) or {}
            if 'query' in j or 'error' not in j: break
            print('  erreur API', str(j['error'])[:160], flush=True); time.sleep(8 * (k + 1))
        for i, p in j.get('query', {}).get('pages', {}).items():
            o = out.setdefault(i, p)
            if p.get('imageinfo'): o['imageinfo'] = p['imageinfo']
        cont = j.get('continue') or {}
        if not cont or 'gsroffset' in cont and 'iistart' not in cont: break
    return sorted(out.values(), key=lambda p: p.get('index', 99))
def commons(q):
    P = pages(q); n = 0
    for p in P:
        i = (p.get('imageinfo') or [{}])[0]; m = i.get('extmetadata') or {}; lic = m.get('LicenseShortName', {}).get('value', '')
        if not re.match(r'^(CC0|Public domain|CC BY \d)', lic) or i.get('width', 0) < 900: continue
        n += 1; u = i.get('thumburl') or i['url']
        yield dict(src='Wikimedia Commons', title=p['title'][5:], url=u, small=u.replace('/960px-', '/330px-'), page=i['descriptionurl'], by=txt(m.get('Artist', {}).get('value'))[:80], lic=lic)
    if n < 3: print('  peu :', q, len(P), 'pages,', sum(1 for p in P if p.get('imageinfo')), 'avec infos,', n, 'libres', flush=True)
Q = json.load(open('tools/photos/requetes.json')); os.makedirs('out', exist_ok=True); allr, rows = {}, {}; N = 10
def load(c):
    d = get(c['small'], False, 2)
    try: im = Image.open(io.BytesIO(d)).convert('RGB')
    except Exception: return None
    s = max(240 / im.width, 160 / im.height); im = im.resize((max(240, round(im.width * s)), max(160, round(im.height * s)))); x, y = (im.width - 240) // 2, (im.height - 160) // 2; return im.crop((x, y, x + 240, y + 160))
for i, q in enumerate(Q):
    seen, L = set(), []
    for r in q.split('|'):
        k = 0
        for c in commons(r):
            if c['page'] in seen: continue
            seen.add(c['page']); L.append(c); k += 1
            if k == 6: break
        time.sleep(.5)
    L = L[:N]; ims = [load(c) for c in L]; row = [(c, m) for c, m in zip(L, ims) if m]
    allr[i] = [c for c, _ in row]; sh = Image.new('RGB', (2400, 176)); dr = ImageDraw.Draw(sh); dr.text((4, 2), f'{i} {q}', fill='yellow')
    for k, (c, im) in enumerate(row): sh.paste(im, (k * 240, 16)); dr.text((k * 240 + 4, 18), str(k), fill='white', stroke_width=2, stroke_fill='black')
    rows[i] = sh; print(i, q, len(L), '→', len(row), flush=True)
for p in range(0, len(Q), 9):
    o = Image.new('RGB', (2400, 9 * 176))
    for k in range(9):
        if p + k in rows: o.paste(rows[p + k], (0, k * 176))
    o.save(f'out/planche-{p//9}.jpg', quality=82)
json.dump(allr, open('out/candidats.json', 'w'), ensure_ascii=False, indent=1)
