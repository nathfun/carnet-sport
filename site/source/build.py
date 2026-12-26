# Assemble le site : python3 site/source/build.py
# Résultat dans site/public (en ligne, vrais comptes). Avec un dossier en plus : la maquette, compte d'exemple seulement.
import json,re,os,sys,shutil
D=os.path.dirname(os.path.abspath(__file__))+'/';T=D+'../../';O=D+'../public/'
lire=lambda f:open(f,encoding='utf8').read()
def ecrit(f,s): open(f,'w',encoding='utf8').write(s)
mas=lire(D+'mascotte.js')
src=lire(T+'worker/legal.js');L=json.loads(src[src.index('{'):src.rindex('}')+1])
def leg(k):
    h=L[k];h=h[h.index('</small>')+8:h.index('</body>')]
    h=re.sub(r'éditée par [^,<]+, à titre personnel','éditée par <span data-editeur>(nom de l&#x27;éditeur)</span>',h).replace('__CONTACT__','voir la page Contact').replace('__APP__','Braize')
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
DATA_GOOGLE='' # 'data-google="1" ' pour montrer le bouton Google
def une(a,b): assert h.count(a)==1,(h.count(a),a);return h.replace(a,b)
ecrit(O+'index.html',une('<html ','<html data-site="1" '+DATA_GOOGLE).replace('<title>Site vitrine Braize</title>','<title>Braize : musculation, course et vélo</title><meta name="robots" content="noindex">').replace("Maquette. Écrans redessinés d'après l'app, avec des données d'exemple.","Version d'essai du site, reliée à ton compte Braize. Les écrans montrés sont redessinés d'après l'app."))
if len(sys.argv)>1: shutil.copytree(O,sys.argv[1],dirs_exist_ok=True,ignore=shutil.ignore_patterns('_headers','moteur.js'));ecrit(sys.argv[1]+'/index.html',h)
