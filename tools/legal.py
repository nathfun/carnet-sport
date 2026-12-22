"""Génère worker/legal.js et privacy.html à partir des textes de ios/CarnetSport/V3Legal.swift (une seule source)."""
import re, html, json, pathlib
R = pathlib.Path(__file__).resolve().parent.parent
src = (R/'ios/CarnetSport/V3Legal.swift').read_text()
contact = '__CONTACT__'; upd = re.search(r'static let updated = "([^"]*)"', src)[1]
def build(name, title):
    blk = src[src.index(f'static let {name}: '):]; blk = blk[:blk.index('\n    ]\n')]
    out = ''
    for t, b in re.findall(r'\("((?:[^"\\]|\\.)*)", "((?:[^"\\]|\\.)*)"\)', blk):
        ps = b.replace('\\(contact)', contact).replace('\\(app)', '__APP__').replace('\\n', '\n').split('\n')
        out += f'<h2>{html.escape(t)}</h2>' + ('<ul>' + ''.join(f'<li>{html.escape(p[2:])}</li>' for p in ps) + '</ul>' if all(p.startswith('• ') for p in ps) else ''.join(f'<p>{html.escape(p)}</p>' for p in ps))
    return f'''<!doctype html><html lang="fr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>__APP__ - {title}</title><style>body{{font:17px/1.55 -apple-system,system-ui,sans-serif;max-width:720px;margin:0 auto;padding:32px 20px 60px;background:#0e0c12;color:#f2f0f5}}h1{{font-size:30px;margin:0 0 4px}}h2{{font-size:19px;margin:28px 0 6px;color:#ff8a5c}}p,li{{color:#d8d4de}}small{{color:#9a94a3}}</style></head><body><h1>Antares</h1><small>{title} · mise à jour le {upd}</small>{out}</body></html>'''
P = build('sections', 'Politique de confidentialité et mentions légales'); T = build('terms', "Conditions d'utilisation")
(R/'privacy.html').write_text(P.replace('__APP__', 'Antares').replace('__CONTACT__', '[ton e-mail de contact]'))
(R/'worker/legal.js').write_text('// Généré par tools/legal.py : ne pas modifier à la main.\nexport const LEGAL = ' + json.dumps({'confidentialite': P, 'conditions': T}, ensure_ascii=False) + ';\n')
print(P.count('<h2>'), T.count('<h2>'))
