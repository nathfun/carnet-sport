#!/usr/bin/env python3
"""Cherche des photos de plats libres de droits (CC0, domaine public, CC BY) sur Wikimedia Commons et Openverse.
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
def commons(q):
    j = get('https://commons.wikimedia.org/w/api.php?' + urllib.parse.urlencode(dict(action='query', format='json', generator='search', gsrnamespace=6, gsrlimit=30, gsrsearch=q + ' filetype:bitmap', prop='imageinfo', iiprop='url|extmetadata|size', iiurlwidth=960)))
    for p in sorted((j or {}).get('query', {}).get('pages', {}).values(), key=lambda p: p.get('index', 99)):
        i = (p.get('imageinfo') or [{}])[0]; m = i.get('extmetadata', {}); lic = m.get('LicenseShortName', {}).get('value', '')
        if not re.match(r'^(CC0|Public domain|CC BY \d)', lic) or i.get('width', 0) < 900: continue
        yield dict(src='Wikimedia Commons', title=p['title'][5:], url=i.get('thumburl') or i['url'], page=i['descriptionurl'], by=txt(m.get('Artist', {}).get('value'))[:80], lic=lic)
def openverse(q):
    j = get('https://api.openverse.org/v1/images/?' + urllib.parse.urlencode(dict(q=q, license='cc0,pdm,by', page_size=20)))
    for r in (j or {}).get('results', []):
        if r.get('width') and r['width'] < 800: continue
        l = r['license']; yield dict(src='Openverse / ' + (r.get('source') or ''), title=r.get('title') or '', url=r['url'], thumb=r.get('thumbnail'), page=r['foreign_landing_url'], by=(r.get('creator') or '')[:80], lic={'cc0': 'CC0', 'pdm': 'Public domain'}.get(l, f"CC {l.upper()} {r.get('license_version') or ''}".strip()))
Q = json.load(open('tools/photos/requetes.json')); os.makedirs('out', exist_ok=True); allr, rows = {}, {}
for i, q in enumerate(Q):
    a, b, L, seen = list(commons(q)), list(openverse(q)), [], set(); time.sleep(3)
    for k in range(20):
        for S in (b, a):
            if k < len(S) and S[k]['page'] not in seen: seen.add(S[k]['page']); L.append(S[k])
    row = []
    for c in L:
        if len(row) == 8: break
        try: im = Image.open(io.BytesIO(get(c.get('thumb') or c['url'], False, 1))).convert('RGB')
        except Exception: continue
        s = max(240 / im.width, 160 / im.height); im = im.resize((max(240, round(im.width * s)), max(160, round(im.height * s)))); x, y = (im.width - 240) // 2, (im.height - 160) // 2; row.append((c, im.crop((x, y, x + 240, y + 160))))
    allr[i] = [c for c, _ in row]; sh = Image.new('RGB', (1920, 176)); dr = ImageDraw.Draw(sh); dr.text((4, 2), f'{i} {q}', fill='yellow')
    for k, (c, im) in enumerate(row): sh.paste(im, (k * 240, 16)); dr.text((k * 240 + 4, 18), str(k), fill='white', stroke_width=2, stroke_fill='black')
    rows[i] = sh; print(i, q, len(a), len(b), '→', len(row), flush=True)
for p in range(0, len(Q), 9):
    o = Image.new('RGB', (1920, 9 * 176))
    for k in range(9):
        if p + k in rows: o.paste(rows[p + k], (0, k * 176))
    o.save(f'out/planche-{p//9}.jpg', quality=82)
json.dump(allr, open('out/candidats.json', 'w'), ensure_ascii=False, indent=1)
