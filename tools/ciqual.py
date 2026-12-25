#!/usr/bin/env python3
"""Convertit la table Ciqual 2025 (Anses, Licence Ouverte / Etalab) en ciqual.js.
Usage : python3 tools/ciqual.py CIQUAL2025_FR_2025_11_03.csv
Source : https://ciqual.anses.fr/"""
import csv, re, sys, json
rows = list(csv.reader(open(sys.argv[1], encoding='utf-8-sig'), delimiter='\t'))[1:]
SKIP = {'eaux', 'algues', 'huiles de poissons', 'sels', 'laits et boissons infantiles', 'petits pots salés et plats infantiles', 'desserts infantiles', 'céréales et biscuits infantiles', 'denrées destinées à une alimentation particulière'}
# sous-groupe -> (emoji, portion g, libellé)
P = {
 'salades composées et crudités': ('🥗', 200, '1 assiette'), 'soupes': ('🍲', 250, '1 bol'), 'plats composés': ('🍽️', 300, '1 assiette'), 'pizzas, tartes et crêpes salées': ('🍕', 180, '1 part'), 'sandwichs': ('🥪', 200, '1 sandwich'), 'feuilletées et autres entrées': ('🥟', 100, '1 portion'),
 'légumes': ('🥦', 150, '1 portion'), 'pommes de terre et autres tubercules': ('🥔', 200, '1 portion'), 'légumineuses': ('🫘', 150, '1 portion'), 'fruits': ('🍎', 130, '1 portion'), 'fruits à coque et graines oléagineuses': ('🥜', 30, '1 poignée'),
 'pâtes, riz et céréales': ('🍚', 200, '1 assiette'), 'pains et assimilés': ('🍞', 50, '1 portion'), 'biscuits apéritifs': ('🥨', 30, '1 poignée'), 'farines': ('🌾', 30, '1 portion'), 'pâtes à tarte': ('🥧', 50, '1 portion'),
 'viandes cuites': ('🥩', 120, '1 portion'), 'viandes crues': ('🥩', 130, '1 portion'), 'charcuteries et alternatives végétales': ('🥓', 45, '1 portion'), 'autres produits à base de viande': ('🍖', 100, '1 portion'),
 'poissons cuits': ('🐟', 120, '1 portion'), 'poissons crus': ('🐟', 130, '1 portion'), 'mollusques et crustacés cuits': ('🦐', 100, '1 portion'), 'mollusques et crustacés crus': ('🦪', 100, '1 portion'), 'produits à base de poissons et produits de la mer': ('🐟', 100, '1 portion'), 'oeufs': ('🥚', 50, '1 œuf'),
 'laits': ('🥛', 250, '1 verre'), 'produits laitiers frais et alternatives végétales': ('🥛', 125, '1 pot'), 'fromages et alternatives végétales': ('🧀', 30, '1 portion'), 'crèmes et spécialités à base de crème': ('🥛', 20, '1 c. à soupe'),
 'boissons sans alcool': ('🥤', 250, '1 verre'), 'boisson alcoolisées': ('🍷', 125, '1 verre'),
 'sucres, miels et assimilés': ('🍯', 10, '1 c. à café'), 'chocolats et produits à base de chocolat': ('🍫', 20, '2 carrés'), 'confiseries non chocolatées': ('🍬', 20, '1 portion'), 'confitures et assimilés': ('🍓', 20, '1 c. à soupe'), 'viennoiseries': ('🥐', 60, '1 pièce'), 'biscuits sucrés': ('🍪', 30, '1 portion'), 'céréales de petit-déjeuner': ('🥣', 40, '1 bol'), 'barres céréalières': ('🍫', 25, '1 barre'), 'gâteaux et pâtisseries': ('🍰', 90, '1 part'),
 '-': ('🍨', 60, '1 boule'), 'glaces': ('🍨', 60, '1 boule'), 'sorbets': ('🍧', 60, '1 boule'), 'desserts glacés': ('🍨', 80, '1 portion'),
 'beurres': ('🧈', 10, '1 noisette'), 'huiles et graisses végétales': ('🫒', 10, '1 c. à soupe'), 'margarines': ('🧈', 10, '1 noisette'), 'autres matières grasses': ('🧈', 10, '1 portion'),
 'sauces': ('🥫', 20, '1 c. à soupe'), 'condiments': ('🥫', 10, '1 c. à café'), 'aides culinaires': ('🧂', 5, '1 portion'), 'épices': ('🌶️', 2, '1 pincée'), 'herbes': ('🌿', 5, '1 pincée'), 'ingrédients pour végétariens': ('🌱', 100, '1 portion'), 'tartinables végétariens': ('🌱', 30, '1 portion'),
}
SPE = [(r'^poulet|^dinde|^volaille', '🍗'), (r'^banane', '🍌'), (r'^fraise', '🍓'), (r'^raisin', '🍇'), (r'^avocat', '🥑'), (r'^tomate', '🍅'), (r'^carotte', '🥕'), (r'^pâtes|^nouilles', '🍝'), (r'^orange|^clémentine|^mandarine', '🍊'), (r'^salade|^laitue', '🥬')]
def num(s):
    s = s.strip().replace(',', '.')
    if s in ('', '-'): return None
    if s.startswith('<') or s == 'traces': return 0.0
    try: return float(s)
    except ValueError: return None
def f(v): return '' if v is None else ('%g' % round(v, 1 if v >= 1 else 2))
out, emo = [], []
for r in rows:
    g, sg, code, n = r[3], r[4], r[6], r[7].strip()
    if not g or sg in SKIP or g == 'aliments infantiles' or 'prélevé' in n: continue
    kcal, p, c, l = num(r[10]), num(r[14]), num(r[16]), num(r[17])
    if c is None and g.startswith('viandes'): c = 0.0
    if None in (p, c, l): continue
    if kcal is None: kcal = p * 4 + c * 4 + l * 9 + (num(r[26]) or 0) * 2
    e, pg, pl = P[sg]
    for rx, em in SPE:
        if re.search(rx, n.lower()) and sg not in ('plats composés',): e = em
    n = re.sub(r', (sans sel ajouté|préemballée?s?|rayon (frais|ambiant))', '', n).replace('oeuf', 'œuf').replace('Oeuf', 'Œuf').replace('boeuf', 'bœuf').replace('Boeuf', 'Bœuf')
    n = n.replace(' (aliment moyen)', '')
    if e not in emo: emo.append(e)
    out.append('|'.join([code, n.replace('|', ' '), str(emo.index(e)), str(pg), pl, f(kcal), f(p), f(c), f(num(r[18])), f(l), f(num(r[31])), f(num(r[26])), f(num(r[49]))]))
js = "'use strict';\n/* Table Ciqual 2025, Anses (https://ciqual.anses.fr/), Licence Ouverte. Fichier créé par tools/ciqual.py : ne pas modifier à la main.\n   code|nom|emoji|portion g|portion|kcal|prot|gluc|sucres|lip|AGS|fibres|sel (pour 100 g) */\nwindow.CIQUAL = { emo: " + json.dumps(emo, ensure_ascii=False) + ", raw: " + json.dumps('\n'.join(out), ensure_ascii=False) + " };\n"
open('ciqual.js', 'w', encoding='utf-8').write(js); print(len(out), 'aliments', len(js.encode()), 'octets')
