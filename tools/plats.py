#!/usr/bin/env python3
"""Dessine les plats de l'app à partir de leurs ingrédients (illustrations originales).
Usage : python3 tools/plats.py  →  ios/CarnetSport/Assets.xcassets/Plats/plat-<n>.imageset"""
import json, math, os, random, subprocess, shutil, sys
from playwright.sync_api import sync_playwright
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
rec = json.loads(subprocess.check_output(['node', '-e', r'''
const fs=require('fs'),vm=require('vm'),w={VIEWS:{plannedToday:()=>[],plansAll:()=>[]}};w.window=w;Object.assign(w,{document:{addEventListener(){}},console,CARNET:{S:()=>({log:[],program:[],body:{weights:[]},tools:{}}),body:()=>({w:75,h:175,age:30}),save(){}}});vm.createContext(w);
const t=fs.readFileSync('tools.js','utf8');for(const f of ['nutri.js','ciqual.js','nutri2.js']){if(f==='nutri2.js')vm.runInContext(t.match(/const NEAT = [\s\S]*?const GOAL = .*\n/)[0]+t.match(/function calCalc[\s\S]*?\n}\n/)[0]+'window.CAL_CALC=calCalc;',w);vm.runInContext(fs.readFileSync(f,'utf8'),w)}
const m={};for(const when of ['matin','midi','collation','soir'])for(const r of w.NUTRI.call('recipes',{when}).list)m[r.i]={i:r.i,n:r.n,it:r.items.map(x=>[x.n,x.g])};console.log(JSON.stringify(Object.values(m)))'''], cwd=ROOT))
rec.sort(key=lambda r: r['i'])
W, H = 720, 460
class D:
    def __init__(s, seed): s.r = random.Random(seed); s.o = []
    def u(s, a, b): return s.r.uniform(a, b)
    def add(s, x): s.o.append(x)
    def el(s, x, y, rx, ry, c, a=0, st='', sw=0): s.add(f'<ellipse cx="{x:.1f}" cy="{y:.1f}" rx="{rx:.1f}" ry="{ry:.1f}" fill="{c}" transform="rotate({a:.0f} {x:.1f} {y:.1f})"' + (f' stroke="{st}" stroke-width="{sw}"' if st else '') + '/>')
    def rc(s, x, y, w, h, c, a=0, r=4, st='', sw=0): s.add(f'<rect x="{x-w/2:.1f}" y="{y-h/2:.1f}" width="{w:.1f}" height="{h:.1f}" rx="{r}" fill="{c}" transform="rotate({a:.0f} {x:.1f} {y:.1f})"' + (f' stroke="{st}" stroke-width="{sw}"' if st else '') + '/>')
    def pa(s, d, c='none', st='', sw=0, x=0, y=0, a=0, k=1): s.add(f'<path d="{d}" fill="{c}" transform="translate({x:.1f} {y:.1f}) rotate({a:.0f}) scale({k:.2f})"' + (f' stroke="{st}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"' if st else '') + '/>')
    def sh(s, x, y, rx, ry): s.el(x + 3, y + 5, rx, ry, 'rgba(40,20,5,.2)')
    def v(s, *c): return s.r.choice(c)
# --- un morceau de chaque ingrédient : f(d, x, y, angle)
def grain(cs, w=8, h=3.4): return lambda d, x, y, a: d.el(x, y, w / 2 * d.u(.85, 1.15), h / 2 * 1.2, d.v(*cs), d.u(0, 180))
def ball(cs, r, hl=.35): 
    def f(d, x, y, a): d.sh(x, y, r, r); d.el(x, y, r, r, d.v(*cs)); d.el(x - r * .3, y - r * .35, r * .32, r * .24, f'rgba(255,255,255,{hl})')
    return f
def bean(cs, k=1):
    def f(d, x, y, a): d.sh(x, y, 10 * k, 6 * k); d.pa('M-11 0C-11-8-3-9 0-6 4-9 11-7 11 0 11 7 5 8 0 7-6 8-11 6-11 0Z', d.v(*cs), x=x, y=y, a=d.u(0, 360), k=k); d.el(x - 3 * k, y - 3 * k, 3 * k, 1.5 * k, 'rgba(255,255,255,.35)')
    return f
def disc(fill, edge, r, dots='', sw=4):
    def f(d, x, y, a):
        d.sh(x, y, r, r * .94); d.el(x, y, r, r * .94, fill, d.u(0, 90), edge, sw)
        if dots:
            for i in range(6): t = i * math.pi / 3 + a; d.el(x + math.cos(t) * r * .45, y + math.sin(t) * r * .43, r * .09, r * .16, dots, math.degrees(t) + 90)
    return f
def cube(cs, side, s, line=''):
    def f(d, x, y, a):
        q = s * d.u(.88, 1.12); b = d.u(-25, 25); d.sh(x, y + s * .15, q * .6, q * .55); d.rc(x, y + q * .16, q, q * .95, side, b, 5); d.rc(x, y, q, q * .86, d.v(*cs), b, 5)
        if line:
            for i in (-.25, .05, .33): d.pa(f'M{-q*.42:.1f} {q*i-3:.1f}Q0 {q*i+5:.1f} {q*.42:.1f} {q*i-3:.1f}', 'none', line, 2.4, x, y, b)
    return f
def strip(c, edge, L=52, w=20):
    def f(d, x, y, a): d.sh(x, y, L * .5, w * .6); d.rc(x, y, L, w, edge, a, w * .45); d.rc(x, y - 1.5, L - 7, w - 8, c, a, w * .35)
    return f
def stick(c, hi, L=58, w=8, tip=''):
    def f(d, x, y, a):
        b = a + d.u(-14, 14); d.sh(x, y, L * .45, w * .6); d.rc(x, y, L, w, c, b, w / 2); d.rc(x, y - 1.5, L * .8, w * .25, hi, b, 2)
        if tip: t = math.radians(b); d.el(x + math.cos(t) * L * .46, y + math.sin(t) * L * .46, 11, 6.5, tip, b)
    return f
def floret(c1, c2, stem):
    def f(d, x, y, a):
        d.sh(x, y + 5, 20, 18); d.rc(x, y + 15, 10, 18, stem, d.u(-12, 12), 4)
        for dx, dy, r in ((-12, 3, 11), (12, 3, 11), (0, -9, 12), (-8, -6, 10), (9, -6, 10), (0, 3, 12)): d.el(x + dx, y + dy, r, r * .95, c1)
        for i in range(11): d.el(x + d.u(-15, 15), y + d.u(-14, 8), 3.4, 3, c2)
    return f
def leaf(c, vein, k=1):
    def f(d, x, y, a): b = d.u(0, 360); d.sh(x, y, 20 * k, 13 * k); d.pa('M-26 0C-18-19 10-20 27 0 10 19-18 18-26 0Z', d.v(*c), x=x, y=y, a=b, k=k); d.pa('M-24 0H22M-8 0L0-9M-8 0L0 9M6 0L13-7M6 0L13 7', 'none', vein, 1.6, x, y, b, k)
    return f
def noodles(c1, c2):
    def f(d, x, y, a): b = d.u(0, 360); L = d.u(28, 46); p = f'M{-L:.0f} 0C{-L/2:.0f} {-d.u(14,30):.0f} {L/2:.0f} {d.u(14,30):.0f} {L:.0f} 0'; d.pa(p, 'none', 'rgba(90,50,10,.25)', 9, x + 1, y + 2.5, b); d.pa(p, 'none', d.v(c1, c1, c2), 7, x, y, b); d.pa(p, 'none', 'rgba(255,255,255,.28)', 1.6, x - 1, y - 1.5, b)
    return f
def shred(cs, L=24, w=5): return lambda d, x, y, a: d.rc(x, y, L * d.u(.6, 1.1), w, d.v(*cs), d.u(0, 180), 2)
def egg(d, x, y, a): b = d.u(-30, 30); d.sh(x, y, 27, 22); d.el(x, y, 28, 22, '#fffdf6', b, '#efe6d2', 1.5); d.el(x + 2, y, 13.5, 12.5, '#f9b52a', b); d.el(x - 2, y - 4, 4.5, 3, 'rgba(255,255,255,.55)')
def avocado(d, x, y, a): d.sh(x, y, 26, 12); d.pa('M-28 5C-22-20 22-20 28 5 14-5-14-5-28 5Z', '#4f8a34', x=x, y=y, a=a); d.pa('M-25 3C-19-15 19-15 25 3 13-6-13-6-25 3Z', '#cfe08a', x=x, y=y, a=a); d.pa('M-18-3C-10-9 10-9 18-3', 'none', '#eff3bd', 3, x, y, a)
def tomato(d, x, y, a): r = 19; d.sh(x, y, r, r); d.el(x, y, r, r * .95, '#d9341f'); d.el(x, y, r * .8, r * .76, '#f2614a'); [d.el(x + math.cos(t + a) * 8, y + math.sin(t + a) * 7.6, 3.6, 5.6, '#fbc08a', math.degrees(t + a) + 90) for t in [i * math.pi * 2 / 5 for i in range(5)]]; d.el(x, y, 3, 3, '#f7a58c')
def shrimp(d, x, y, a): b = d.u(0, 360); d.sh(x, y, 20, 17); d.pa('M-17 8A19 19 0 1 1 14 13', 'none', '#e8714f', 15, x, y, b, .95); d.pa('M-17 8A19 19 0 1 1 14 13', 'none', '#ffb294', 9, x, y, b, .95); d.pa('M-15-3L-7 0M-6-13L-3-6M7-13L4-6M15-3L8 0', 'none', '#e8714f', 2.4, x, y, b); d.pa('M12 11L23 9 19 21Z', '#e8714f', x=x, y=y, a=b)
def fish(c, belly):
    def f(d, x, y, a): d.sh(x, y, 46, 15); d.pa('M-50 0C-32-20 22-20 40-2L56-15 54 15 40 3C22 20-32 18-50 0Z', c, x=x, y=y, a=a); d.pa('M-44 3C-28 16 20 16 38 3 14 9-22 9-44 3Z', belly, x=x, y=y, a=a); d.pa('M-22-10L-18-1M-8-12L-4-1M7-11L11-1M21-8L24-1', 'none', 'rgba(30,40,55,.4)', 2.6, x, y, a)
    return f
def mush(d, x, y, a): b = d.u(-60, 60); d.sh(x, y, 18, 15); d.pa('M-19 2C-19-18 19-18 19 2 14 7 7 5 6 5L7 18C3 22-3 22-7 18L-6 5C-9 6-15 6-19 2Z', '#e9d9c0', '#a98a66', 2, x, y, b); d.pa('M-13 0C-6 4 6 4 13 0', 'none', '#a98a66', 2.4, x, y, b)
def ring(c, r=13, w=3.5): return lambda d, x, y, a: (d.el(x, y, r, r * .8, 'none', d.u(0, 90), c, w), d.el(x, y, r * .55, r * .42, 'none', d.u(0, 90), c, w * .8))
def berry(d, x, y, a): d.sh(x, y, 12, 12); d.el(x, y, 12, 12.5, '#d42a55'); [d.el(x + math.cos(t) * q, y + math.sin(t) * q, 3.4, 3.4, '#f0567d') for q, n in ((8, 8), (3.4, 4)) for t in [i * 2 * math.pi / n for i in range(n)]]
def straw(d, x, y, a): b = d.u(0, 360); d.sh(x, y, 18, 18); d.pa('M0 23C-24 6-22-17 0-15 22-17 24 6 0 23Z', '#e02f3b', x=x, y=y, a=b); d.pa('M0 16C-15 4-13-9 0-8 13-9 15 4 0 16Z', '#f78d86', x=x, y=y, a=b); d.pa('M0 9C-5 3-4-3 0-3 4-3 5 3 0 9Z', '#fff0ec', x=x, y=y, a=b)
def half(c, edge, core):
    def f(d, x, y, a): d.sh(x, y, 24, 11); d.pa('M-28 10C-26-22 26-22 28 10 12 14-12 14-28 10Z', edge, x=x, y=y, a=a); d.pa('M-24 8C-21-16 21-16 24 8 10 11-10 11-24 8Z', c, x=x, y=y, a=a); d.el(x, y - 2, 2, 3, core, a)
    return f
def pine(d, x, y, a): d.sh(x, y, 18, 15); d.pa('M-20 10L0-18 20 10C8 17-8 17-20 10Z', '#f7c933', '#d99a1e', 2, x, y, d.u(0, 360)); d.el(x, y, 5, 5, '#fbe38c')
def almond(cs): return lambda d, x, y, a: (d.sh(x, y, 10, 6), d.pa('M-12 0C-6-9 5-8 13 0 5 8-6 9-12 0Z', d.v(*cs), x=x, y=y, a=d.u(0, 360)), d.el(x, y - 1.5, 5, 1.3, 'rgba(255,255,255,.3)', a))
def blob(c, sh='rgba(150,130,90,.35)', r=20): return lambda d, x, y, a: (d.sh(x, y, r, r * .8), d.el(x, y, r * d.u(.85, 1.1), r * .8, c, d.u(0, 90)), d.pa(f'M{-r*.5:.0f} 0C{-r*.2:.0f} {-r*.5:.0f} {r*.4:.0f} {-r*.4:.0f} {r*.4:.0f} {r*.1:.0f}', 'none', sh, 2.4, x, y, d.u(0, 360)))
def ham(c, fat): return lambda d, x, y, a: (d.sh(x, y, 32, 16), d.pa('M-36 6C-30-18-14-4-6-14 4-22 16-4 34-10 40 4 24 18 8 12-6 20-26 20-36 6Z', c, fat, 3.5, x, y, a), d.pa('M-22 2C-12-6-4 6 6-4M8 4C16-2 22 4 28-2', 'none', fat, 2.2, x, y, a))
G = {  # nombre de morceaux, dessin, espacement
 'Riz blanc cuit': (0, grain(['#fffdf3', '#f7f1de', '#fbf6e6'], 13, 5)), 'Riz complet cuit': (0, grain(['#d8b382', '#c99c64', '#e6c89c'], 13, 5)), 'Quinoa cuit': (0, ball(['#efdcae', '#dfc48a', '#c98f5d'], 4.2, .5)), 'Semoule': (0, ball(['#f4d583', '#e9c263', '#fae3a2'], 3.6, .5)), 'Boulgour': (0, grain(['#cc9a53', '#b98341', '#deb273'], 9, 6)), 'Lentilles cuites': (0, ball(['#86703f', '#6f5c34', '#9c8450'], 6.2, .3)),
 'Pâtes cuites': (0, noodles('#f3d07a', '#eabf5c')), 'Pâtes complètes cuites': (0, noodles('#c8965a', '#b58148')), 'Gnocchi': (0, lambda d, x, y, a: (d.sh(x, y, 19, 13), d.el(x, y, 20, 13.5, d.v('#f6e0a6', '#efd38f'), a), [d.pa('M0-9V9', 'none', '#d4ab5e', 2, x + k, y, a) for k in (-8, 0, 8)])),
 'Pois chiches cuits': (13, ball(['#ebc577', '#deb25f'], 10.5)), 'Haricots rouges cuits': (15, bean(['#8f2c2a', '#7a2323', '#a53a35'])), 'Haricots blancs': (13, bean(['#f6eedb', '#ece0c4'])), 'Petits pois cuits': (22, ball(['#7dbb48', '#69a838'], 7.6)), 'Maïs doux': (24, ball(['#fbd54a', '#f4c02e'], 7)),
 'Blanc de poulet cuit': (7, strip('#f6dfb6', '#cf9450')), 'Escalope de dinde cuite': (7, strip('#f5e3c6', '#c99a62')), 'Steak haché 5 % cuit': (26, lambda d, x, y, a: (d.sh(x, y, 9, 7), d.el(x, y, 10 * d.u(.7, 1.2), 8, d.v('#7a4529', '#91573a', '#643620'), d.u(0, 90)), d.el(x - 2, y - 2, 3, 2, 'rgba(255,220,180,.25)'))), 'Rumsteck': (7, strip('#c4605a', '#633021')), 'Filet mignon de porc cuit': (5, disc('#f0cfb4', '#b87a4a', 25, '', 5)), 'Jambon blanc': (4, ham('#f6aeb0', '#fbd9d6')), 'Jambon sec': (4, ham('#b63f42', '#f1c9c0')), 'Lardons': (14, lambda d, x, y, a: (d.sh(x, y, 9, 5), d.rc(x, y, 20, 10, '#d9695c', a := d.u(0, 180), 3), d.rc(x, y, 20, 3, '#fbd7c4', a, 1))),
 'Saumon cuit': (6, cube(['#fb9870', '#f58a60'], '#cf5f3a', 34, '#ffd2ba')), 'Truite': (5, cube(['#f7b394', '#f0a584'], '#c97a55', 36, '#ffe1d0')), 'Cabillaud cuit': (5, cube(['#fffaf0', '#f5ecdc'], '#d8c6a8', 36, '#e2d3ba')), 'Thon au naturel': (8, cube(['#e3bda2', '#d6ab8d'], '#a9785a', 25, '#f1d8c6')), "Sardines à l'huile": (3, fish('#8ba0b0', '#dfe8ec')), 'Maquereau': (3, fish('#5f8390', '#e6ddc6')), 'Crevettes cuites': (7, shrimp),
 'Tofu nature': (8, cube(['#fbf3df', '#f3e6c8'], '#cfae73', 29)), 'Tempeh': (7, cube(['#e0bb84', '#d2a86c'], '#94693a', 31, '#f2dcb6')), 'Œuf entier cuit': (3, egg),
 'Brocoli cuit': (6, floret('#4d9a3f', '#79bd5b', '#a8cf7e')), 'Chou-fleur': (6, floret('#f5ecd2', '#fffaf0', '#d5dfa6')), 'Épinards cuits': (10, leaf(['#2f7a3a', '#3b8a44', '#276b31'], '#7fb86f', .9)), 'Salade verte': (9, leaf(['#8fcb52', '#a6da69', '#79b743'], '#d9f0b0', 1.05)), 'Haricots verts cuits': (11, stick('#4f9a3c', '#8fca6a')), 'Asperges': (7, stick('#7bb04a', '#b7d98a', 84, 11, '#4e7f35')), 'Tomate': (6, tomato), 'Carotte crue': (9, disc('#fb9a3c', '#e87a1c', 15, '', 3)), 'Concombre': (8, disc('#e3f3c1', '#4a9a40', 18, '#f8fdea', 4)), 'Courgette cuite': (8, disc('#eef2c4', '#5b9a3f', 19, '#d8dd9a', 4)), 'Champignons de Paris': (7, mush), 'Poivron rouge': (9, lambda d, x, y, a: (d.pa('M-26 4C-14-12 14-12 26 4', 'none', 'rgba(40,20,5,.2)', 12, x + 2, y + 4, b := a + d.u(-20, 20)), d.pa('M-26 4C-14-12 14-12 26 4', 'none', '#d92a22', 11, x, y, b), d.pa('M-22 1C-12-11 12-11 22 1', 'none', '#ff7a66', 2.4, x, y - 1, b))), 'Aubergine': (5, disc('#f0dfae', '#4b2a5c', 27, '#d7bb7a', 6)), 'Oignon': (7, ring('#e6c6df')), 'Poireau': (9, ring('#9fce74', 14, 4.5)), 'Betterave': (9, cube(['#b32562', '#9c1d54'], '#6d1139', 21)), 'Butternut': (8, cube(['#f9a83e', '#f39a2a'], '#c46f12', 27)), 'Chou rouge': (30, shred(['#8a3a8c', '#a553a5', '#6f2a73'], 34, 5)), 'Patate douce cuite': (8, cube(['#f58a3c', '#ec7a2a'], '#b9530f', 28)), 'Pomme de terre cuite': (8, cube(['#f9df8f', '#f3d272'], '#c99b3a', 29)),
 'Avocat': (5, avocado), 'Feta': (10, cube(['#fffefa', '#f7f3e8'], '#d6cfbd', 17)), 'Emmental': (20, shred(['#fbdc7c', '#f5cc55'], 24, 5)), 'Parmesan': (18, shred(['#fbeab4', '#f2d98c'], 20, 6)), 'Comté': (16, shred(['#f8d57a', '#eec25a'], 24, 6)), 'Mozzarella': (5, blob('#fffdf8')), 'Ricotta': (5, blob('#fffaf0', r=17)), 'Yaourt nature': (2, blob('#ffffff', r=24)), 'Fromage blanc 0 %': (2, blob('#ffffff', r=24)), 'Houmous': (1, blob('#e6c68c', 'rgba(140,90,30,.5)', 62)),
 'Banane': (8, disc('#fff0b8', '#f0d470', 18, '#c9a24a', 3)), 'Pomme': (6, half('#fff5d6', '#d5372d', '#7a4a22')), 'Poire': (6, half('#fbf6d9', '#b9c94a', '#7a4a22')), 'Orange': (5, disc('#fdb045', '#f0851b', 21, '#ffd489', 4)), 'Kiwi': (5, disc('#a9d155', '#7a5a34', 19, '#22301a', 3)), 'Fraises': (6, straw), 'Myrtilles': (16, ball(['#3f4f9a', '#33417f', '#5262b0'], 9.5)), 'Framboises': (10, berry), 'Mangue': (9, cube(['#fdbb35', '#f9a91d'], '#d37d09', 23)), 'Ananas': (7, pine),
 'Amandes': (9, almond(['#b9743c', '#a5622d'])), 'Noix': (7, lambda d, x, y, a: (d.sh(x, y, 13, 11), d.pa('M-14 0C-14-12-3-14 0-7 3-14 14-12 14 0 14 12 3 14 0 7-3 14-14 12-14 0Z', '#b98550', '#8a5a2e', 2, x, y, b := d.u(0, 360)), d.pa('M-8-3C-4-6-4 5-8 4M8-3C4-6 4 5 8 4', 'none', '#8a5a2e', 2, x, y, b))), 'Muesli': (30, lambda d, x, y, a: d.v(grain(['#e2bd7d', '#cfa15c'], 15, 11), almond(['#a8662f']), ball(['#6b3a2a'], 5))(d, x, y, a)), 'Graines de chia': (70, ball(['#3b3a3a', '#6a6460'], 2.2, .2)), 'Cacao': (40, ball(['#5a3220'], 1.8, 0)), 'Chocolat noir 70 %': (6, cube(['#4a281a'], '#2c150c', 18)),
 'Miel': (1, lambda d, x, y, a: d.pa('M-60-10C-30-40-20 30 0 0S40-30 60 12', 'none', 'rgba(236,160,30,.85)', 6, x, y, a)), 'Beurre de cacahuète': (1, lambda d, x, y, a: d.pa('M-50-14C-20-44-24 34 2 2S34-34 54 10', 'none', '#b9783a', 13, x, y, a)), 'Galette de riz': (3, lambda d, x, y, a: (d.sh(x, y, 50, 48), d.el(x, y, 50, 48, '#f6efdc', 0, '#e0d2b0', 3), [d.el(x + d.u(-32, 32), y + d.u(-31, 31), 5, 3.6, d.v('#fffaf0', '#e6d9ba'), d.u(0, 180)) for _ in range(46)])),
}
GRAINS = [k for k in G if G[k][0] == 0]
def put(d, g, x, y, a, k):  # un morceau agrandi autour de son centre
    i = len(d.o); g(d, x, y, a); d.o[i:] = [f'<g transform="translate({x:.1f} {y:.1f}) scale({k}) translate({-x:.1f} {-y:.1f})">' + ''.join(d.o[i:]) + '</g>']
BASEC = {'Riz blanc cuit': '#f3ecd8', 'Riz complet cuit': '#c79c66', 'Quinoa cuit': '#d9bd85', 'Semoule': '#e6bf60', 'Boulgour': '#b07c3c', 'Lentilles cuites': '#5f4f2c', 'Pâtes cuites': '#dba94c', 'Pâtes complètes cuites': '#9a6a38', 'Gnocchi': '#dfb869'}
def poisson(d, inside, n, gap, tries=60):
    P = []
    for _ in range(n):
        best = None
        for _ in range(tries):
            p = inside(); q = min((math.hypot(p[0] - a[0], p[1] - a[1]) for a in P), default=999)
            if best is None or q > best[0]: best = (q, p)
            if q > gap: break
        P.append(best[1])
    return sorted(P, key=lambda p: p[1])
def fill(d, name, cx, cy, R):  # une base qui couvre tout
    g = G[name][1]; n = 170 if 'Pâtes' in name else 105 if name == 'Gnocchi' else 1500 if name in ('Semoule', 'Quinoa cuit') else 900 if name == 'Lentilles cuites' else 1100; d.el(cx, cy, R * .985, R * .985, BASEC[name])
    for _ in range(n): t = d.u(0, 6.283); r = R * math.sqrt(d.u(0, 1)) * (.86 if 'Pâtes' in name else .97); put(d, g, cx + math.cos(t) * r, cy + math.sin(t) * r, d.u(0, 180), 1.2)
def wedge(d, name, cx, cy, R, a0, a1, k=1.0, inner=.1):
    if name in GRAINS:
        g = G[name][1]; n = int((a1 - a0) / 6.283 * (170 if 'Pâtes' in name else 1300))
        for _ in range(n): t = d.u(a0, a1); r = R * math.sqrt(d.u(.02, .92)); g(d, cx + math.cos(t) * r, cy + math.sin(t) * r, 0)
        return
    n, g = G[name][:2]; n = max(1, round(n * k * 1.12)); mid = (a0 + a1) / 2; pad = min(.16, (a1 - a0) * .16)
    def ins(): t = d.u(a0 + pad, a1 - pad); r = R * math.sqrt(d.u(inner, .74)); return cx + math.cos(t) * r, cy + math.sin(t) * r
    if n == 1: g(d, cx + math.cos(mid) * R * .5, cy + math.sin(mid) * R * .5, d.u(-20, 20)); return
    for x, y in poisson(d, ins, n, 40): put(d, g, x, y, math.degrees(mid) + 90 + d.u(-18, 18), 1.6 if (a1 - a0) > 1 else 1.42)
SKIP = {"Huile d'olive", 'Huile de colza', 'Beurre', 'Lait demi-écrémé', 'Boisson soja', 'Whey protéine', 'Lait de coco'}
BG = [('#3b2a22', '#1c1310'), ('#24343a', '#10191d'), ('#33402f', '#161d14'), ('#4a2f2a', '#211412'), ('#2d2f45', '#141523'), ('#46392a', '#1f1911')]
BOWL = [('#e9e2d6', '#cfc5b4', '#f7f3ea'), ('#4e6a73', '#35494f', '#6d8a93'), ('#d9805a', '#a9573a', '#eba183'), ('#2f2f35', '#1b1b1f', '#4a4a52'), ('#8fa48a', '#63785f', '#aebfa9')]
def bowl(d, i, base='#efe4cf', R=196):
    c = BOWL[i % 5]; cx, cy = W / 2, H / 2 + 6; d.add(f'<ellipse cx="{cx+10}" cy="{cy+24}" rx="{R+10}" ry="{R+4}" fill="rgba(0,0,0,.45)" filter="url(#b)"/>'); d.el(cx, cy, R + 12, R + 12, c[1]); d.el(cx, cy - 3, R + 9, R + 9, c[0]); d.el(cx, cy - 3, R + 1, R + 1, c[2]); d.el(cx, cy, R - 6, R - 6, base); return cx, cy, R - 14
def plate(d, R=206):
    cx, cy = W / 2, H / 2 + 6; d.add(f'<ellipse cx="{cx+10}" cy="{cy+20}" rx="{R+4}" ry="{R}" fill="rgba(0,0,0,.45)" filter="url(#b)"/>'); d.el(cx, cy, R + 4, R + 4, '#d9d3c8'); d.el(cx, cy - 2, R + 2, R + 2, '#fbf8f2'); d.el(cx, cy, R - 34, R - 34, '#eee8dc'); d.el(cx, cy + 1, R - 38, R - 38, '#f8f4ec'); return cx, cy, R - 40
def bread(d, x, y, w=210, h=190, a=0, dark=True):
    c = ('#8a5a30', '#d9a868', '#c18e4f') if dark else ('#c48a45', '#f3d9a6', '#e3c184'); d.add(f'<rect x="{x-w/2+8}" y="{y-h/2+14}" width="{w}" height="{h}" rx="52" fill="rgba(0,0,0,.4)" filter="url(#b)" transform="rotate({a} {x} {y})"/>'); d.rc(x, y, w, h, c[0], a, 52); d.rc(x, y - 3, w - 16, h - 16, c[1], a, 44)
    for _ in range(80): t = d.u(0, 6.28); r = math.sqrt(d.u(0, 1)); d.el(x + math.cos(t) * r * w * .4, y + math.sin(t) * r * h * .38, d.u(1.5, 4), d.u(1, 2.6), c[2], d.u(0, 180))
def scatter(d, names, cx, cy, rx, ry, k=1):
    for n in names:
        if n not in G: continue
        c, g = G[n][:2]; c = max(1, round((c or 60) * k)); ins = lambda: (lambda t, r: (cx + math.cos(t) * r * rx, cy + math.sin(t) * r * ry))(d.u(0, 6.283), math.sqrt(d.u(0, 1)))
        for x, y in poisson(d, ins, c, 42): put(d, g, x, y, d.u(-50, 50), 1.45)
def flat(d, c=('#d9a25c', '#f4dcab', '#c98a45')):
    cx, cy = W / 2, H / 2 + 6; R = 196; d.add(f'<ellipse cx="{cx+10}" cy="{cy+20}" rx="{R}" ry="{R}" fill="rgba(0,0,0,.45)" filter="url(#b)"/>'); d.el(cx, cy, R, R - 3, c[0]); d.el(cx, cy - 2, R - 7, R - 10, c[1])
    for _ in range(26): t = d.u(0, 6.28); r = d.u(.2, .95) * (R - 14); d.el(cx + math.cos(t) * r, cy + math.sin(t) * r, d.u(5, 15), d.u(4, 10), c[2] + '88', d.u(0, 180))
    return cx, cy, R - 40
def glass(d, liq, foam, tops):
    x, y = W / 2, H / 2; d.add(f'<ellipse cx="{x+16}" cy="{y+190}" rx="120" ry="20" fill="rgba(0,0,0,.5)" filter="url(#b)"/>'); d.pa('M-92-168L-70 178C-68 196 68 196 70 178L92-168Z', 'rgba(255,255,255,.18)', 'rgba(255,255,255,.4)', 4, x, y); d.pa('M-82-118L-63 170C-60 184 60 184 63 170L82-118Z', liq, x=x, y=y); d.el(x, y - 118, 82, 20, foam); d.pa('M-66-96L-52 150', 'none', 'rgba(255,255,255,.4)', 9, x, y); d.rc(x + 48, y - 150, 14, 170, '#e8563c', 14, 7); d.rc(x + 46, y - 150, 4, 170, 'rgba(255,255,255,.4)', 14, 2)
    for i, n in enumerate(tops[:3]):
        if n in G:
            for j in range(3): G[n][1](d, x + (-210 if i % 2 == 0 else 190) + j * 34 - 10, y + 130 + (j % 2) * 26 - i * 14, 20)
    if tops and tops[0] in G: [G[tops[0]][1](d, x - 38 + j * 30, y - 122 + (j % 2) * 5, 10) for j in range(2)]
def burger(d, names):
    x, y = W / 2, H / 2; d.add(f'<ellipse cx="{x}" cy="{y+158}" rx="220" ry="24" fill="rgba(0,0,0,.5)" filter="url(#b)"/>'); d.pa('M-176 92H176C178 146 150 150 130 150H-130C-150 150-178 146-176 92Z', '#d9923f', x=x, y=y); d.pa('M-188 88C-160 64-140 96-110 76S-50 96-20 76 40 96 70 76 130 96 160 74 190 84 186 96H-186Z', '#7cc048', x=x, y=y); d.rc(x, y + 48, 356, 54, '#5e3320', 0, 26); [d.el(x + d.u(-160, 160), y + 48 + d.u(-18, 18), 7, 4, '#7c4a30', d.u(0, 90)) for _ in range(40)]; d.pa('M-178 14H178L150 44 120 18 60 56 20 18-60 40-110 18-150 40Z', '#fbc63d', x=x, y=y); d.rc(x - 80, y + 4, 150, 20, '#dd3b2a', 0, 9); d.rc(x + 84, y + 4, 150, 20, '#dd3b2a', 0, 9); d.pa('M-180-4C-184-150 184-150 180-4 150 6-150 6-180-4Z', '#e2a04c', x=x, y=y); d.pa('M-160-30C-150-120 60-128 120-92 20-104-110-90-140-30Z', 'rgba(255,240,200,.4)', x=x, y=y); [d.el(x + a, y + b, 7, 4, '#fff3d2', c) for a, b, c in ((-90, -70, 20), (-40, -96, -10), (10, -76, 30), (60, -94, 0), (100, -62, -25), (-10, -46, 10), (-120, -40, -20), (130, -34, 15))]
def draw(r):
    d = D(r['i'] * 7 + 3); n = r['n']; low = n.lower(); I = [x[0] for x in sorted(r['it'], key=lambda x: -x[1])]; V = [x for x in I if x not in SKIP]; b = BG[r['i'] % 6]
    d.add(f'<rect width="{W}" height="{H}" fill="url(#t)"/>'); [d.pa(f'M0 {y}C{W/3} {y+d.u(-9,9):.0f} {W*2/3} {y+d.u(-9,9):.0f} {W} {y}', 'none', 'rgba(255,255,255,.035)', 3) for y in range(30, H, 46)]
    sweet = any(x in I for x in ("Flocons d'avoine", 'Skyr nature', 'Fromage blanc 0 %', 'Petits suisses 0 %', 'Graines de chia', 'Muesli'))
    if low.startswith(('shake', 'smoothie')) and 'bowl' not in low:
        c = ('#7b4a30', '#a87352') if 'Cacao' in I else ('#f6b23c', '#ffd685') if 'Mangue' in I else ('#f0808a', '#ffc2c6') if 'Fraises' in I else ('#f1dcae', '#fff3d4'); glass(d, *c, [x for x in V if x not in ('Skyr nature', "Flocons d'avoine")])
    elif 'burger' in low and 'maison' in low:
        k0 = len(d.o); burger(d, V)
        if r['i'] >= 90: c = ('#d79a4e', '#f0bd72') if 'Blanc de poulet cuit' in V else ('#6d6234', '#94864a'); d.o[k0:] = [o.replace('#5e3320', c[0]).replace('#7c4a30', c[1]) for o in d.o[k0:]]
    elif 'pancakes' in low:
        cx, cy, R = plate(d)
        for k in range(4): d.el(cx + 4 * (k % 2), cy + 34 - k * 17, 118, 104, '#a96a2c'); d.el(cx + 4 * (k % 2), cy + 30 - k * 17, 116, 101, '#e6b063')
        d.el(cx, cy - 24, 96, 82, '#d69a4a'); d.pa('M-70-10C-30-54 40-50 62-6 70 40 44 30 40 66 34 80 24 78 22 60 10 24-20 34-30 60-40 74-52 66-50 44-54 20-76 20-70-10Z', 'rgba(214,130,24,.75)', x=cx, y=cy - 20); scatter(d, ['Banane'], cx, cy - 30, 60, 44, .8)
    elif low.startswith(('tartines', 'croque', 'pain,')) or 'jambon, œuf' in low or low.startswith('omelette et pain') or low.startswith('sardines'):
        T = [x for x in V if x not in ('Pain complet', 'Salade verte')]
        for s, a in ((-1, -7), (1, 6)):
            x, y = W / 2 + s * 128, H / 2 + 4; bread(d, x, y, 226, 250, a); sp = {'Houmous': '#dcb877', 'Beurre de cacahuète': '#c08444', 'Ricotta': '#fffaf0', 'Avocat': '#bcd677'}.get(next((q for q in T if q in ('Beurre de cacahuète', 'Ricotta', 'Avocat', 'Houmous')), ''), None)
            if sp: d.rc(x, y - 3, 182, 200, sp, a, 60); [d.pa('M-30 0C-10-14 10 14 30 0', 'none', 'rgba(255,255,255,.3)', 4, x + d.u(-50, 50), y + d.u(-70, 70), d.u(0, 180)) for _ in range(6)]
            scatter(d, [q for q in T if q not in ('Beurre de cacahuète', 'Ricotta', 'Avocat', 'Houmous')], x, y, 74, 86, .66)
    elif 'pizza' in low: cx, cy, R = flat(d); d.el(cx, cy, R + 16, R + 13, '#d5452c'); d.el(cx, cy, R + 8, R + 5, '#e35a3a'); scatter(d, [x for x in V if x != 'Pain pita'] if r['i'] >= 90 else ['Mozzarella', 'Jambon blanc', 'Champignons de Paris', 'Tomate'], cx, cy, R - 12, R - 14, .9)
    elif any(x in low for x in ('wrap', 'fajitas', 'quesadilla', 'pita')): cx, cy, R = flat(d); scatter(d, [x for x in V if x in ('Salade verte', 'Chou rouge')], cx, cy, R * .95, R * .82, 1.3); scatter(d, [x for x in V if x not in ('Tortilla', 'Pain pita', 'Pain complet', 'Salade verte', 'Chou rouge')], cx, cy, R * .95, R * .82, 1.15)
    elif 'houmous' in low: cx, cy, R = plate(d); d.el(cx - 10, cy - 10, 92, 84, '#dcb877'); d.pa('M-60 6C-40-50 50-50 54 4 40 50-30 44-26 8-16-14 20-10 16 8', 'none', '#f0d7a4', 13, cx - 10, cy - 10); [G['Pois chiches cuits'][1](d, cx - 20 + k * 16, cy - 12 + (k % 2) * 12, 0) for k in range(3)]; [stick('#f58a2a', '#ffb871', 88, 15)(d, cx + 96 + (k % 3) * 20 - 20, cy - 84 + k * 27, 62) for k in range(7)]
    elif low.startswith(('omelette', 'shakshuka')):
        cx, cy = W / 2 - 40, H / 2 + 4; R = 190; d.add(f'<ellipse cx="{cx+10}" cy="{cy+20}" rx="{R+8}" ry="{R+4}" fill="rgba(0,0,0,.45)" filter="url(#b)"/>'); d.rc(cx + 300, cy, 260, 40, '#26262b', 0, 18); d.el(cx, cy, R + 8, R + 8, '#1f1f24'); d.el(cx, cy - 2, R, R, '#34343b'); sh = 'shak' in low; d.el(cx, cy, R - 14, R - 16, '#c93f22' if sh else '#f7c945'); d.el(cx - 8, cy - 8, R - 36, R - 40, '#dc5532' if sh else '#fbd866')
        scatter(d, [x for x in V if x not in ('Œuf entier cuit', 'Pain complet')] + (['Œuf entier cuit'] if sh else []), cx, cy, R * .66, R * .64, .75 if not sh else 1)
    elif low.startswith(('pomme et', 'œufs durs', 'galettes', 'pois chiches g')): cx, cy, R = plate(d); [wedge(d, x, cx, cy, R, -1.9 + k * 6.283 / len(V[:3]), -1.9 + (k + 1) * 6.283 / len(V[:3]), 1.7 if len(V) < 3 else 1) for k, x in enumerate(V[:3])]
    elif sweet and 'velouté' not in low and not any(x in I for x in GRAINS):
        cr = '#c9a07a' if 'Cacao' in I and "Flocons d'avoine" in I else '#ecd8b2' if low.startswith(('porridge', 'petit-déj', 'overnight')) else '#f7b7c4' if 'smoothie' in low else '#fdfaf3'
        cx, cy, R = bowl(d, r['i'], cr); [d.pa(f'M{-R*.6:.0f} 0C{-R*.2:.0f} {-d.u(18,40):.0f} {R*.2:.0f} {d.u(18,40):.0f} {R*.6:.0f} 0', 'none', 'rgba(255,255,255,.45)', 8, cx + d.u(-20, 20), cy + d.u(-R*.6, R*.6), d.u(-20, 20)) for _ in range(7)]
        if cr in ('#ecd8b2', '#c9a07a'): [grain(['#f7e8c8', '#dcbf8c'] if cr == '#ecd8b2' else ['#dcb893', '#b38660'], 17, 12)(d, cx + math.cos(t := d.u(0, 6.28)) * (q := R * .95 * math.sqrt(d.u(0, 1))), cy + math.sin(t) * q, 0) for _ in range(190)]
        T = [x for x in V if x not in ("Flocons d'avoine", 'Skyr nature', 'Fromage blanc 0 %', 'Petits suisses 0 %')]; T += ["Flocons d'avoine"] if "Flocons d'avoine" in V and cr == '#fdfaf3' else []
        G["Flocons d'avoine"] = (34, grain(['#e9cf9c', '#d9b678'], 17, 12)); m = len(T) or 1
        for k, x in enumerate(T):
            if x in ('Miel', 'Beurre de cacahuète'): put(d, G[x][1], cx, cy + 20, -12, 1.7)
            elif x in ('Graines de chia', 'Cacao'): scatter(d, [x], cx, cy, R * .85, R * .85)
            else: wedge(d, x, cx, cy, R, -2.6 + k * 6.283 / m, -2.6 + (k + .92) * 6.283 / m, 1 if m > 1 else 1.7)
    else:
        soup = '#e98a2c' if 'butternut' in low else '#c98a3c' if 'dahl' in low else '#a8843e' if 'soupe de lent' in low else '#8fae4c' if 'brocoli' in low and 'velouté' in low else '#d9512f' if 'velouté de tomate' in low else '#ea8f36' if 'velouté de car' in low else '#d3dba0' if 'velouté' in low else '#b5432f' if 'soupe de haricots' in low else '#c8a05a' if 'miso' in low else '#e2b45c' if 'soupe' in low or 'curry' in low else ''
        pl = any(x in low for x in ('gratin', 'parmentier', 'farcie', 'purée', 'rumsteck', 'truite', 'filet', 'cabillaud', 'saumon, p', 'steak haché', 'poulet rôti', 'dinde, purée', 'farcis')); cx, cy, R = plate(d) if pl else bowl(d, r['i'], soup or '#efe4cf'); R = R + 14 if pl else R
        base = next((x for x in I if x in GRAINS), None) if not soup else None; rest = [x for x in V if x != base]
        if 'gratin' in low or 'parmentier' in low:
            d.rc(cx, cy, 430, 300, '#b5532f', 0, 40); d.rc(cx, cy, 400, 270, '#f7d98d', 0, 30); [d.el(cx + d.u(-180, 180), cy + d.u(-115, 115), d.u(12, 30), d.u(8, 18), d.v('#e9b04a', '#fbe6a8', '#d18f35', '#f3c765'), d.u(0, 180)) for _ in range(95)]; scatter(d, [x for x in V if (x not in ('Emmental', 'Mozzarella') and x not in GRAINS if r['i'] >= 90 else x in ('Chou-fleur', 'Jambon blanc', 'Carotte crue'))][:3], cx, cy, 150, 95, .8); [shred(['#fbdc7c', '#f2c24c'], 26, 5)(d, cx + d.u(-170, 170), cy + d.u(-110, 110), 0) for _ in range(60)]; return d.o, b
        if soup: [d.pa(f'M{-R*.5:.0f} 0C{-R*.2:.0f}-26 {R*.2:.0f} 26 {R*.5:.0f} 0', 'none', 'rgba(255,255,255,.22)', 7, cx + d.u(-30, 30), cy + d.u(-R*.6, R*.6), d.u(-25, 25)) for _ in range(7)]
        if base: fill(d, base, cx, cy, R)
        if 'Pain complet' in rest: rest.remove('Pain complet'); crou = True
        else: crou = False
        rest = rest[:6]; m = len(rest) or 1; w8 = [1.35 if k == 0 else 1 for k in range(m)]; s = sum(w8); a = -2.35; span = 6.283
        for k, x in enumerate(rest): da = span * w8[k] / s; wedge(d, x, cx, cy, R, a, a + da, 1 if m > 2 else 1.45); a += da
        if crou: [cube(['#d9a868', '#c18e4f'], '#8a5a30', 24)(d, cx + d.u(-70, 70), cy + d.u(-60, 60), 0) for _ in range(7)]
        if any(x in low for x in ('sauté', 'curry', 'dahl', 'chili', 'poke', 'bowl', 'soupe')): [d.pa('M-7 0C-3-8 4-7 8 0 4 6-3 7-7 0Z', d.v('#4fa33f', '#6cbc55'), x=cx + d.u(-120, 120), y=cy + d.u(-110, 110), a=d.u(0, 360)) for _ in range(14)]
    return d.o, b
if __name__ == '__main__':
    out = os.path.join(ROOT, 'ios/CarnetSport/Assets.xcassets/Plats'); shutil.rmtree(out, ignore_errors=True); os.makedirs(out); json.dump({'info': {'author': 'xcode', 'version': 1}}, open(out + '/Contents.json', 'w'))
    with sync_playwright() as p:
        br = p.chromium.launch(); g = br.new_page(viewport={'width': W, 'height': H})
        for r in rec:
            o, b = draw(r); g.set_content(f'<style>body{{margin:0}}</style><svg width="{W}" height="{H}" viewBox="0 0 {W} {H}"><defs><radialGradient id="t" cx=".5" cy=".35" r=".9"><stop stop-color="{b[0]}"/><stop offset="1" stop-color="{b[1]}"/></radialGradient><filter id="b" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="14"/></filter></defs>{"".join(o)}</svg>')
            q = f"{out}/plat-{r['i']}.imageset"; os.makedirs(q); g.screenshot(path=q + '/plat.jpg', type='jpeg', quality=80); json.dump({'images': [{'idiom': 'universal', 'filename': 'plat.jpg'}], 'info': {'author': 'xcode', 'version': 1}}, open(q + '/Contents.json', 'w'))
        br.close()
    print(len(rec), 'plats')
