#!/usr/bin/env python3
"""Télécharge les photos choisies (choix.json : {numéro du plat: {url, by, lic, page, title, src, y}}), recadrées pour l'app."""
import io, json, os
from chercher_outils import get
from PIL import Image, ImageOps
W, H = 900, 575
C = json.load(open('tools/photos/choix.json')); os.makedirs('out', exist_ok=True); ok = {}
for i, c in C.items():
    d = get(c['url'], False, 4)
    try: im = ImageOps.exif_transpose(Image.open(io.BytesIO(d))).convert('RGB')
    except Exception as e: print(i, 'échec', e); continue
    s = max(W / im.width, H / im.height); im = im.resize((max(W, round(im.width * s)), max(H, round(im.height * s))), Image.LANCZOS)
    x, y = (im.width - W) // 2, round((im.height - H) * c.get('y', .5)); im.crop((x, y, x + W, y + H)).save(f'out/plat-{i}.jpg', quality=80, optimize=True); ok[i] = {k: c[k] for k in ('title', 'by', 'lic', 'page', 'src')}
json.dump(ok, open('out/credits.json', 'w'), ensure_ascii=False, indent=1); print(len(ok), 'photos sur', len(C))
