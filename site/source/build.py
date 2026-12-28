# Assemble le site : python3 site/source/build.py
# Résultat dans site/public (en ligne, vrais comptes). Avec un dossier en plus : la maquette, compte d'exemple seulement.
import json,re,os,sys,shutil
D=os.path.dirname(os.path.abspath(__file__))+'/';T=D+'../../';O=D+'../public/'
CONTACT='contact@braize.fr' # boîte essayée par Nathan le 28/12/2026 : page Contact et textes légaux
lire=lambda f:open(f,encoding='utf8').read()
def ecrit(f,s): open(f,'w',encoding='utf8').write(s)
mas=lire(D+'mascotte.js')
src=lire(T+'worker/legal.js');L=json.loads(src[src.index('{'):src.rindex('}')+1])
def leg(k):
    h=L[k];h=h[h.index('</small>')+8:h.index('</body>')]
    h=re.sub(r'éditée par [^,<]+, à titre personnel','éditée par <span data-editeur>(nom de l&#x27;éditeur)</span>',h).replace('__CONTACT__',CONTACT or 'voir la page Contact').replace('__APP__','Braize')
    assert '__' not in h and 'à titre personnel' not in h
    return h
h=lire(D+'site.html').replace('/*CSS*/',lire(D+'site.css')+lire(D+'pages.css')+lire(D+'premium.css')).replace('<!--CONF-->',leg('confidentialite')).replace('<!--COND-->',leg('conditions'))
for f in('commun','compte','exercices','nutrition','espace','braizy','progres','detail','premium','accueil'):
    s=lire(D+f'js/{f}.js').replace('/*MASCOTTE*/',mas)
    if f=='accueil': s=s.replace('/*RESTE*/',lire(D+'js/_reste.js'))
    ecrit(O+f'js/{f}.js',s)
shutil.copy(T+'forme.js',O+'js/forme.js')
# Le coach de l'app, tel quel : la salle, la progression et la semaine légère (extras.js, sans ses notifications), les analyses, la discussion.
x=lire(T+'extras.js');ecrit(O+'js/moteur.js','\n'.join([lire(T+'salle.js'),'{\n'+x[x.index('const C = '):x.index('/* ---------- notifications')]+'}',lire(T+'coach.js'),lire(T+'coachia.js')]))
def une(a,b): assert h.count(a)==1,(h.count(a),a);return h.replace(a,b)
if CONTACT: h=une('<span class="vide">Adresse de contact à ajouter ici</span>',f'<a href="mailto:{CONTACT}">{CONTACT}</a>')
# data-google et data-apple : passés à 1 par site.yml quand le serveur des comptes est prêt.
os.makedirs(O+'img',exist_ok=True)
for n in(180,512): shutil.copy(T+f'icons/icon-{n}.png',O+f'img/icone-{n}.png')
TETE='''<title>Braize : musculation, course et vélo</title><meta name="description" content="Braize suit ta musculation, ta course et ton vélo sur iPhone et Apple Watch : 491 exercices animés, séances, progrès, récupération et repas."><link rel="canonical" href="https://braize.fr/"><link rel="icon" type="image/png" href="/img/icone-512.png"><link rel="apple-touch-icon" href="/img/icone-180.png"><meta name="theme-color" content="#3a0f06"><meta property="og:type" content="website"><meta property="og:site_name" content="Braize"><meta property="og:locale" content="fr_FR"><meta property="og:url" content="https://braize.fr/"><meta property="og:title" content="Braize : musculation, course et vélo"><meta property="og:description" content="Ta muscu, ta course et ton vélo au même endroit, sur iPhone et Apple Watch."><meta property="og:image" content="https://braize.fr/img/icone-512.png">'''
ecrit(O+'robots.txt','User-agent: *\nDisallow: /api/\n')
MAQ=h;h=re.sub(r'<meta name="claude:search"[^>]*>\n?','',h);assert MAQ!=h
ecrit(O+'index.html',une('<html ','<html data-site="1" data-google="0" data-apple="0" ').replace('<title>Site vitrine Braize</title>',TETE).replace("Maquette. Écrans redessinés d'après l'app, avec des données d'exemple.","Les écrans montrés sont redessinés d'après l'app."))
if len(sys.argv)>1: shutil.copytree(O,sys.argv[1],dirs_exist_ok=True,ignore=shutil.ignore_patterns('_headers','robots.txt','icone-*','moteur.js'));ecrit(sys.argv[1]+'/index.html',MAQ)
