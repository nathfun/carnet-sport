// Bibliothèque d'exercices : id | nom | muscle | matériel | type | conseil | besoin (clés de salle.js, facultatif) | zone surlignée (facultatif)
// Matériel : M machine, S Smith, P poulie, H haltères, B barre, K kettlebell, E élastique, C poids du corps
// Type : s force (4×6-8), c polyarticulaire (3×8-10), i isolation (3×12-15), a abdos (3×15), d cardio (1 × 10-20 min), e étirement (2 × 30 s)
window.LIBRARY = `
mchest|Chest press assis (machine)|Pecs|M|s|Poignées à hauteur du milieu des pecs, omoplates serrées, pousse sans verrouiller les coudes.
minclp|Chest press inclinée (machine)|Pecs|M|c|Règle le siège pour que les poignées partent du haut des pecs ; garde le dos collé.
chestp|Chest press convergente Hammer Strength|Pecs|M|c|Laisse les bras se rejoindre en fin de poussée et serre les pecs une seconde.
chesti|Chest press inclinée Hammer Strength|Pecs|M|c|Épaules basses et en arrière ; descends lentement jusqu'à l'étirement des pecs.
mdecl|Chest press déclinée (machine)|Pecs|M|c|Cible le bas des pecs ; contrôle la descente sur 2 secondes.
mhsdecl|Chest press déclinée Hammer Strength|Pecs|M|c|Bras unilatéraux : travaille un côté à la fois si tu as un déséquilibre.
chestpl|Chest press prise large (machine)|Pecs|M|c|Prise large = plus de pecs, moins de triceps ; coudes à 45° du corps.
pecdeck|Pec deck (pec fly)|Pecs|M|i|Coudes légèrement fléchis et fixes ; pense à rapprocher les coudes, pas les mains.
smithflat|Développé couché Smith|Pecs|S|s|Barre au-dessus du bas des pecs ; règle les sécurités juste sous la poitrine.
inclb|Développé incliné barre ou Smith|Pecs|S|c|Banc à 30° maxi ; barre qui descend vers le haut des pecs.
smithdecl|Développé décliné Smith|Pecs|S|c|Barre vers le bas des pecs ; garde les pieds bien calés.
ecpou|Écarté poulie vis-à-vis|Pecs|P|i|Un pas en avant, buste légèrement penché ; les mains se croisent devant toi.
ecbh|Écarté poulie bas vers haut|Pecs|P|i|Poulies en bas, monte les mains vers le menton : cible le haut des pecs.
echb|Écarté poulie haut vers bas|Pecs|P|i|Poulies en haut, descends les mains vers le nombril : cible le bas des pecs.
ecpoumid|Écarté poulie unilatéral|Pecs|P|i|Un bras à la fois pour bien sentir la contraction ; buste immobile.
cablepress|Développé poulie debout|Pecs|P|c|Un pied devant, gainage serré ; pousse droit devant toi.
bench|Développé couché barre|Pecs|B|s|Toujours avec pareur ou sécurités : seul, préfère le Smith ou la machine.
couchh|Développé couché haltères|Pecs|H|c|Descends jusqu'à l'étirement, coudes à 45° ; remonte en rapprochant les haltères.
inclh|Développé incliné haltères 30°|Pecs|H|c|Banc à 30°, haltères qui descendent sur les côtés du haut des pecs.
declh|Développé décliné haltères|Pecs|H|c|Calé sur le banc décliné ; amplitude contrôlée.
ecarth|Écarté haltères|Pecs|H|i|Bras presque tendus, descends en arc jusqu'à sentir l'étirement, sans forcer l'épaule.
inclfly|Écarté incliné haltères|Pecs|H|i|Même geste que l'écarté, sur banc à 30° pour le haut des pecs.
squeezep|Squeeze press haltères|Pecs|H|i|Presse les haltères l'un contre l'autre pendant tout le mouvement.
floorpress|Floor press haltères|Pecs|H|c|Allongé au sol : les coudes touchent le sol, l'épaule est protégée.
pullh|Pull-over haltère|Pecs|H|i|Bras légèrement fléchis, descends derrière la tête sans cambrer.
landmine|Développé landmine|Pecs|B|c|Barre calée dans un coin, pousse en diagonale vers le haut.
mdips|Dips assistés (machine)|Pecs|M|c|Plus le contrepoids est lourd, plus c'est facile ; buste penché pour les pecs.
dips|Dips|Pecs|C|c|Buste penché en avant, descends jusqu'à 90° aux coudes.
pompes|Pompes lestées|Pecs|C|c|Disque sur le dos ; corps gainé en planche du début à la fin.
pompeslarg|Pompes classiques|Pecs|C|c|Mains un peu plus larges que les épaules ; poitrine jusqu'au sol.
pompesd|Pompes pieds surélevés|Pecs|C|c|Pieds sur un banc : plus dur, cible le haut des pecs.
pompesinc|Pompes inclinées (mains sur banc)|Pecs|C|c|Version plus facile, parfaite en finisher.
elasticfly|Écarté élastique|Pecs|E|i|Élastique accroché derrière toi ; contrôle le retour.
kbfloor|Floor press kettlebell|Pecs|K|c|Une kettlebell par main, coudes qui touchent le sol.
mtract|Tractions assistées (machine)|Dos|M|c|Baisse le contrepoids au fil des semaines pour aller vers les vraies tractions.
tract|Tractions|Dos|C|s|Pars bras tendus, tire les coudes vers les hanches, menton au-dessus de la barre.
tractsup|Tractions supination (chin-up)|Dos|C|s|Paumes vers toi : plus de biceps, souvent plus facile.
tractneutre|Tractions prise neutre|Dos|C|s|Paumes face à face : la prise la plus douce pour les épaules.
tirhs|Tirage vertical Hammer Strength|Dos|M|c|Tire les coudes vers le bas et l'arrière, poitrine sortie.
tirhsunil|Tirage vertical unilatéral (machine)|Dos|M|c|Un bras à la fois, légère rotation du buste vers le bras qui tire.
tirvert|Tirage vertical poulie prise large|Dos|P|c|Barre vers le haut de la poitrine, pas derrière la nuque.
tirneu|Tirage vertical prise neutre serrée|Dos|P|c|Tire vers le sternum en gardant les épaules basses.
tirsupi|Tirage vertical prise supination|Dos|P|c|Paumes vers toi, coudes le long du corps.
pullpoulie1|Tirage vertical unilatéral poulie|Dos|P|c|Poignée simple, tire le coude vers la hanche.
mrow|Rowing machine poitrine appuyée|Dos|M|c|Poitrine collée au support : pas de triche avec le bas du dos.
rowiso|Rowing Iso-Lateral Hammer Strength|Dos|M|c|Tire les coudes loin derrière toi et serre les omoplates.
rowhsbas|Rowing bas Hammer Strength|Dos|M|c|Tire vers le nombril pour cibler les grands dorsaux.
rowhshaut|Rowing haut Hammer Strength|Dos|M|c|Tire vers le haut de la poitrine, coudes ouverts : haut du dos.
rowt|T-bar row (machine)|Dos|M|c|Dos plat, poitrine sur le support si la machine en a un.
mpullo|Pull-over (machine)|Dos|M|i|Bras qui descendent en arc, sens l'étirement sous les aisselles.
mlomb|Extension lombaire (machine)|Dos|M|i|Mouvement lent, charge légère : renforce sans abîmer le dos.
mshrug|Shrugs Smith|Dos|S|i|Monte les épaules vers les oreilles, tiens 1 seconde en haut.
mshrugm|Shrugs machine|Dos|M|i|Pas de rotation des épaules, juste monter et descendre.
invrow|Rowing inversé (barre Smith)|Dos|S|c|Sous la barre, corps gainé, tire la poitrine vers la barre.
rowp|Rowing assis poulie prise serrée|Dos|P|c|Dos droit, tire vers le nombril, ne te balance pas.
rowlarge|Rowing assis poulie prise large|Dos|P|c|Coudes ouverts, tire vers le bas de la poitrine.
rowunip|Rowing unilatéral poulie|Dos|P|c|Un bras, coude qui glisse le long du corps.
rowcorde|Rowing corde vers le visage (poulie basse)|Dos|P|i|Tire la corde vers les yeux en écartant les mains.
pullo|Pull-over poulie haute|Dos|P|i|Bras presque tendus, ramène la barre vers les cuisses.
bratend|Tirage bras tendus poulie|Dos|P|i|Buste penché, bras tendus, pousse la barre vers les cuisses.
facep|Face pull corde|Dos|P|i|Corde vers le front, coudes hauts : top pour la posture.
rowb|Rowing barre buste penché|Dos|B|s|Dos plat obligatoire ; si tu fatigues du bas du dos, passe à la machine.
pendlay|Rowing Pendlay|Dos|B|s|Barre qui repart du sol à chaque rep, dos parallèle au sol.
rackpull|Rack pull|Dos|B|s|Soulevé de terre partiel depuis les genoux, dos verrouillé.
souleve|Soulevé de terre|Dos|B|s|Technique d'abord, charge ensuite ; à éviter seul si tu débutes.
shrugbar|Shrugs barre|Dos|B|i|Barre devant les cuisses, monte les épaules droit vers le haut.
rowuni|Rowing unilatéral haltère (/ bras)|Dos|H|c|Main et genou sur le banc, tire l'haltère vers la hanche.
rowinc|Rowing haltères sur banc incliné|Dos|H|c|Poitrine sur le banc à 30°, aucune triche possible.
rowseal|Rowing allongé sur banc (seal row)|Dos|H|c|À plat ventre sur un banc haut, tire les haltères vers les côtes.
shrug|Shrugs haltères|Dos|H|i|Haltères le long du corps, épaules vers les oreilles.
kbrow|Rowing kettlebell|Dos|K|c|Comme le rowing haltère, poignée plus épaisse pour la prise.
elasticrow|Tirage élastique|Dos|E|c|Élastique accroché devant toi, serre les omoplates en fin de geste.
lomb|Extensions lombaires banc 45°|Dos|C|i|Descends dos droit, remonte jusqu'à l'alignement, pas plus.
superman|Superman au sol|Dos|C|i|À plat ventre, décolle bras et jambes, tiens 2 secondes.
mshoul|Développé épaules (machine)|Épaules|M|c|Poignées à hauteur des oreilles au départ, pousse sans cambrer.
shoulhs|Développé épaules Hammer Strength|Épaules|M|c|Dos collé au dossier, trajectoire légèrement vers l'avant.
mlat|Élévations latérales (machine)|Épaules|M|i|Coudes qui montent jusqu'à hauteur d'épaule, pas plus haut.
oiseau|Oiseau machine (arrière d'épaules)|Épaules|M|i|Face au pec deck, poignées à hauteur d'épaules, ouvre les bras.
smithmil|Développé militaire Smith|Épaules|S|c|Assis sur un banc, barre qui descend devant le menton.
latpou|Élévations latérales poulie|Épaules|P|i|Poulie basse, câble devant ou derrière toi : tension tout du long.
latpouderr|Élévation latérale poulie derrière le dos|Épaules|P|i|Câble qui passe derrière toi pour plus d'étirement en bas.
frontpou|Élévations frontales poulie|Épaules|P|i|Monte jusqu'aux yeux, redescends lentement.
oiseaupou|Oiseau poulie croisée|Épaules|P|i|Câbles croisés devant toi, ouvre les bras vers l'arrière.
upright|Tirage menton poulie|Épaules|P|i|Prise large et arrêt à hauteur de poitrine pour protéger l'épaule.
extrot|Rotation externe poulie|Épaules|P|i|Coude collé au corps, tourne l'avant-bras vers l'extérieur : santé de l'épaule.
milit|Développé militaire haltères assis|Épaules|H|c|Haltères à hauteur des oreilles, pousse au-dessus de la tête.
arnold|Développé Arnold|Épaules|H|c|Paumes vers toi en bas, tourne-les vers l'avant en poussant.
lath|Élévations latérales haltères|Épaules|H|i|Légèrement penché en avant, monte les coudes, pas les mains.
seatedlat|Élévations latérales assis haltères|Épaules|H|i|Assis = impossible de tricher avec l'élan.
frontal|Élévations frontales haltères|Épaules|H|i|Alterné ou ensemble, jusqu'à hauteur des yeux.
oiseauh|Oiseau haltères buste penché|Épaules|H|i|Buste presque parallèle au sol, bras légèrement fléchis.
ytraise|Élévations en Y sur banc incliné|Épaules|H|i|À plat ventre sur banc à 30°, monte les bras en Y avec des petits poids.
militb|Développé militaire barre debout|Épaules|B|s|Fessiers et abdos serrés ; la tête passe sous la barre.
pushpress|Push press|Épaules|B|s|Petite flexion des jambes pour lancer la barre, puis bras tendus.
landpress|Développé landmine à un bras|Épaules|B|c|Pousse la barre en diagonale, très doux pour les épaules.
pikepush|Pompes piquées (pike push-up)|Épaules|C|c|Fesses en l'air, tête qui descend entre les mains.
kbpress|Développé kettlebell à un bras|Épaules|K|c|Kettlebell posée sur l'avant-bras, pousse au-dessus de la tête.
elasticlat|Élévations latérales élastique|Épaules|E|i|Pieds sur l'élastique, monte les bras sur les côtés.
pullapart|Pull-apart élastique|Épaules|E|i|Bras tendus devant toi, écarte l'élastique jusqu'à la poitrine.
mcurl|Curl machine (pupitre)|Biceps|M|i|Coudes bien calés sur le pupitre, ne décolle pas les épaules.
curlpb|Curl poulie basse|Biceps|P|i|Coudes fixes le long du corps, tension constante.
curlpouliebarre|Curl barre à la poulie basse|Biceps|P|i|Barre droite ou EZ, contrôle la descente.
curlph|Curl poulie haute (biceps en croix)|Biceps|P|i|Bras à l'horizontale, ramène les poings vers les oreilles.
curlbayes|Curl Bayesian (poulie derrière le corps)|Biceps|P|i|Dos à la poulie, bras qui part derrière toi : grand étirement.
marteaucorde|Curl marteau à la corde|Biceps|P|i|Paumes face à face, coudes collés.
curlez|Curl barre EZ|Biceps|B|c|Coudes fixes, pas d'élan avec le dos.
curlb|Curl barre droite|Biceps|B|c|Prise largeur d'épaules, monte jusqu'à la poitrine.
pupitre|Curl pupitre barre EZ|Biceps|B|i|Descends presque bras tendus, sans claquer les coudes.
curl21|Curl 21 barre EZ|Biceps|B|i|7 reps en bas, 7 en haut, 7 complètes : finisher qui brûle.
dragcurl|Drag curl barre|Biceps|B|i|La barre glisse le long du corps, coudes qui partent en arrière.
marteau|Curl marteau|Biceps|H|i|Paumes face à face, travaille aussi l'avant-bras.
curlmarteaucroise|Curl marteau croisé|Biceps|H|i|L'haltère monte vers l'épaule opposée.
curlh|Curl haltères alterné|Biceps|H|i|Tourne la paume vers le haut en montant.
curlinc|Curl incliné haltères|Biceps|H|i|Banc à 45°, bras qui pendent derrière : énorme étirement.
curlconc|Curl concentré|Biceps|H|i|Coude contre l'intérieur de la cuisse, monte lentement.
curlpupitreh|Curl pupitre haltère|Biceps|H|i|Un bras à la fois sur le pupitre.
curlzottman|Curl Zottman|Biceps|H|i|Monte paume vers le haut, redescends paume vers le bas.
spider|Spider curl|Biceps|H|i|Poitrine sur banc incliné, bras qui pendent droit vers le sol.
curlkb|Curl kettlebell|Biceps|K|i|Kettlebell tenue par la poignée, coudes fixes.
curlelastic|Curl élastique|Biceps|E|i|Pieds sur l'élastique, plus dur en haut du mouvement.
mtri|Extension triceps (machine)|Triceps|M|i|Coudes calés, tends complètement les bras.
mtrioverhead|Extension triceps au-dessus de la tête (machine)|Triceps|M|i|Long chef du triceps : descends bien derrière la tête.
mdipstri|Dips assis (machine triceps)|Triceps|M|c|Pousse vers le bas en gardant le buste droit.
couchserre|Développé couché prise serrée Smith|Triceps|S|c|Mains largeur d'épaules, coudes le long du corps.
jmpress|JM press Smith|Triceps|S|c|Hybride entre développé serré et barre au front ; charge modérée.
tricorde|Extension triceps corde|Triceps|P|i|Écarte la corde en bas, coudes immobiles.
tribarre|Extension triceps barre à la poulie|Triceps|P|i|Barre droite ou en V, poignets droits.
tripouli1|Extension triceps unilatérale poulie|Triceps|P|i|Poignée simple, un bras à la fois.
trioverhead|Extension triceps au-dessus de la tête (poulie)|Triceps|P|i|Dos à la poulie, corde derrière la tête, tends vers l'avant.
kickpou|Kickback poulie|Triceps|P|i|Buste penché, bras tendu vers l'arrière, coude fixe.
front|Barre au front EZ|Triceps|B|c|Barre vers le front ou derrière la tête, coudes fixes.
frontH|Barre au front haltères|Triceps|H|i|Paumes face à face, plus doux pour les coudes.
trih|Extension triceps haltère derrière la tête|Triceps|H|i|Un haltère à deux mains, coudes vers le plafond.
tatepress|Tate press haltères|Triceps|H|i|Coudes ouverts, haltères qui descendent vers la poitrine.
kickback|Kickback haltère|Triceps|H|i|Bras collé au corps, tends l'avant-bras vers l'arrière.
trielastic|Extension triceps élastique|Triceps|E|i|Élastique accroché en haut, comme à la poulie.
pompesdia|Pompes diamant|Triceps|C|c|Mains rapprochées sous la poitrine, coudes le long du corps.
dipsbanc|Dips entre deux bancs|Triceps|C|c|Mains sur un banc derrière toi, descends à 90°.
presse|Presse à cuisses|Quadriceps|M|s|Pieds largeur de hanches, ne décolle jamais le bas du dos du dossier.
presseunil|Presse à cuisses unilatérale|Quadriceps|M|c|Une jambe à la fois pour corriger les déséquilibres.
pressehoriz|Presse horizontale|Quadriceps|M|c|Pousse avec les talons, genoux dans l'axe des pieds.
hack|Hack squat (machine)|Quadriceps|M|s|Dos collé, descends le plus bas possible en contrôle.
pendsq|Pendulum squat|Quadriceps|M|c|Très bonne amplitude pour les quadriceps, sans charger le dos.
vsq|V-squat (machine)|Quadriceps|M|c|Épaules sous les coussins, descends sous la parallèle.
beltsq|Belt squat (machine)|Quadriceps|M|c|La charge est à la ceinture : zéro pression sur le dos.
legext|Leg extension|Quadriceps|M|i|Tiens 1 seconde jambes tendues, redescends lentement.
legextunil|Leg extension unilatéral|Quadriceps|M|i|Une jambe à la fois, même tempo.
smithsq|Squat Smith|Quadriceps|S|s|Pieds un peu en avant de la barre, sécurités réglées.
smithfentes|Fentes avant Smith|Quadriceps|S|c|Grand pas, genou arrière qui frôle le sol.
smithbulg|Fentes bulgares Smith|Quadriceps|S|c|Pied arrière sur le banc, le Smith t'aide à l'équilibre.
squat|Squat barre|Quadriceps|B|s|Seul, uniquement dans un rack avec barres de sécurité.
frontsq|Squat avant barre|Quadriceps|B|s|Barre sur l'avant des épaules, buste très droit.
goblet|Goblet squat|Quadriceps|H|c|Haltère contre la poitrine, coudes entre les genoux en bas.
bulg|Fentes bulgares haltères (/ jambe)|Quadriceps|H|c|Pied arrière sur le banc, descends droit vers le bas.
fentes|Fentes marchées haltères|Quadriceps|H|c|Grands pas, buste droit, genou avant au-dessus du pied.
fentesarr|Fentes arrière haltères|Quadriceps|H|c|Pas en arrière : plus doux pour les genoux.
stepup|Step-up haltères|Quadriceps|H|c|Monte sur le banc en poussant avec la jambe du haut.
kbgoblet|Goblet squat kettlebell|Quadriceps|K|c|Kettlebell tenue par les cornes contre la poitrine.
squatpdc|Squat au poids du corps|Quadriceps|C|c|Échauffement idéal ; fesses en arrière, talons au sol.
jumpsq|Squat sauté|Quadriceps|C|c|Explosif vers le haut, réception souple.
sissy|Sissy squat|Quadriceps|C|i|Genoux vers l'avant, buste incliné en arrière ; tiens-toi à un support.
wallsit|Chaise contre le mur (secondes)|Quadriceps|C|i|Cuisses parallèles au sol, dos collé au mur.
legcurl|Leg curl allongé|Ischios|M|i|Hanches collées au banc, ramène les talons aux fessiers.
legcurlass|Leg curl assis|Ischios|M|i|Cuisses bien bloquées, descends lentement.
legcurldebout|Leg curl debout unilatéral|Ischios|M|i|Une jambe, bassin immobile.
sdtroum|Soulevé de terre roumain haltères|Ischios|H|c|Fesses en arrière, haltères qui glissent le long des cuisses, dos plat.
sdtunil|Soulevé de terre roumain unilatéral haltère|Ischios|H|c|Sur une jambe, l'autre part en arrière ; équilibre et ischios.
sdtsmith|Soulevé de terre roumain Smith|Ischios|S|c|La barre guidée aide à garder le dos plat.
sdtroumB|Soulevé de terre roumain barre|Ischios|B|s|Descends jusqu'au milieu des tibias en gardant le dos plat.
sdtjambestend|Soulevé de terre jambes tendues|Ischios|B|c|Genoux légèrement fléchis, charge légère, gros étirement.
goodmorning|Good morning barre|Ischios|B|c|Barre sur le dos, penche le buste en poussant les fesses en arrière.
nordic|Nordic curl|Ischios|C|c|Pieds bloqués, descends le buste le plus lentement possible.
legcurlballon|Leg curl sur ballon|Ischios|C|i|Sur le dos, talons sur le ballon, ramène-le vers toi.
ghr|Glute-ham raise|Ischios|C|c|Sur le banc GHR, remonte avec les ischios.
mhip|Hip thrust (machine)|Fessiers|M|c|Monte les hanches jusqu'à l'alignement, serre fort les fessiers.
mglute|Extension de hanche (glute machine)|Fessiers|M|i|Pousse la jambe vers l'arrière sans cambrer.
abduct|Abducteurs (machine)|Fessiers|M|i|Buste un peu penché en avant pour mieux cibler les fessiers.
adduct|Adducteurs (machine)|Fessiers|M|i|Ferme les jambes lentement, contrôle le retour.
mkickfess|Kickback fessier (machine)|Fessiers|M|i|Pousse avec le talon, bassin immobile.
kickfess|Kickback fessier poulie|Fessiers|P|i|Chevillère sur la poulie basse, jambe vers l'arrière.
abductpoulie|Abduction hanche poulie|Fessiers|P|i|Debout de profil, jambe qui part sur le côté.
pullthrough|Pull-through poulie|Fessiers|P|c|Dos à la poulie, corde entre les jambes, pousse les hanches vers l'avant.
smithhip|Hip thrust Smith|Fessiers|S|c|Haut du dos sur le banc, barre sur les hanches avec une mousse.
hipthrust|Hip thrust barre|Fessiers|B|s|Menton rentré, tiens 1 seconde en haut.
glutebridgeH|Pont fessier haltère|Fessiers|H|i|Au sol, haltère sur les hanches.
fentescroise|Fentes croisées (curtsy) haltères|Fessiers|H|c|La jambe arrière se croise derrière : cible le côté des fessiers.
kbsumo|Squat sumo kettlebell|Fessiers|K|c|Pieds très écartés, pointes vers l'extérieur.
kbswing|Kettlebell swing|Ischios|K|c|Le mouvement vient des hanches, pas des bras.
glutebridge|Pont fessier au sol|Fessiers|C|i|Talons proches des fesses, monte le bassin.
elasticwalk|Marche latérale élastique|Fessiers|E|i|Élastique au-dessus des genoux, petits pas sur le côté.
mollet|Mollets debout machine|Mollets|M|i|Descends talons bas, tiens 1 seconde en haut sur la pointe.
molletass|Mollets assis (machine)|Mollets|M|i|Cible le soléaire, utile pour la course à pied.
molletpresse|Mollets à la presse|Mollets|M|i|Pointes de pieds en bas du plateau, jambes presque tendues.
donkey|Mollets donkey (machine)|Mollets|M|i|Buste penché, grande amplitude.
molletsmith|Mollets debout Smith|Mollets|S|i|Pointes de pieds sur un disque pour plus d'amplitude.
molletunil|Mollets unilatéral haltère sur marche|Mollets|H|i|Une jambe sur une marche, haltère dans la main du même côté.
molletpdc|Mollets debout au poids du corps|Mollets|C|i|Sur une marche, beaucoup de reps.
tibial|Relevés de pointes (tibias)|Mollets|C|i|Dos au mur, relève les pointes de pieds : prévient la périostite.
crmach|Crunch machine|Abdos|M|a|Enroule le buste, ne tire pas avec les bras.
mrot|Rotation du buste (machine)|Abdos|M|a|Rotation lente, bassin bloqué.
crpou|Crunch poulie haute à genoux|Abdos|P|a|Corde derrière la tête, enroule le buste vers les genoux.
pallof|Pallof press poulie|Abdos|P|a|Résiste à la rotation : bras tendus devant toi, tiens 2 secondes.
bucheron|Bûcheron poulie (haut vers bas)|Abdos|P|a|Rotation du buste en diagonale, bras presque tendus.
bucheronbh|Bûcheron poulie (bas vers haut)|Abdos|P|a|Même geste, de la hanche vers l'épaule opposée.
landminerot|Rotation landmine|Abdos|B|a|Barre tenue bras tendus, fais-la passer d'une hanche à l'autre.
twist|Russian twist avec disque|Abdos|H|a|Pieds décollés pour plus de difficulté.
suitcase|Marche valise (un haltère)|Abdos|H|a|Un haltère lourd d'un côté, marche sans te pencher.
leg|Relevés de jambes suspendu|Abdos|C|a|Enroule le bassin vers le haut, ne te balance pas.
toes|Pieds à la barre (toes to bar)|Abdos|C|a|Version avancée des relevés de jambes.
windshield|Essuie-glaces suspendu|Abdos|C|a|Jambes en l'air, bascule-les d'un côté à l'autre.
genoux|Relevés de genoux chaise romaine|Abdos|C|a|Avant-bras sur les appuis, genoux vers la poitrine.
relevesbanc|Relevés de jambes sur banc|Abdos|C|a|Allongé, jambes tendues qui montent à la verticale.
crunchdecl|Crunch banc décliné|Abdos|C|a|Pieds bloqués, enroule le buste.
crunch|Crunch au sol|Abdos|C|a|Décolle juste les omoplates, regard vers le plafond.
bicycle|Crunch vélo|Abdos|C|a|Coude vers le genou opposé, lentement.
vups|V-ups|Abdos|C|a|Mains et pieds qui se rejoignent au-dessus du ventre.
obliquesbanc|Flexions latérales banc 45°|Abdos|C|a|De profil sur le banc, remonte avec les obliques.
planche|Planche (secondes)|Abdos|C|a|Corps droit de la tête aux talons, fessiers serrés.
plancheext|Planche bras tendus avec touches d'épaules|Abdos|C|a|Touche l'épaule opposée sans bouger les hanches.
gainlat|Gainage latéral (s / côté)|Abdos|C|a|Hanches hautes, corps aligné.
hollow|Hollow body (secondes)|Abdos|C|a|Bas du dos plaqué au sol, bras et jambes décollés.
deadbug|Dead bug|Abdos|C|a|Bas du dos collé au sol, bras et jambe opposés qui s'allongent.
birddog|Bird dog|Abdos|C|a|À quatre pattes, bras et jambe opposés tendus, dos immobile.
mountain|Mountain climbers (secondes)|Abdos|C|a|Genoux vers la poitrine en rythme, hanches basses.
roue|Roulette abdos|Abdos|C|a|Commence à genoux, va aussi loin que tu peux sans creuser le dos.
wristcurl|Curl poignets barre|Avant-bras|B|i|Avant-bras sur le banc, seuls les poignets bougent.
curlinvez|Curl inversé barre EZ|Avant-bras|B|i|Paumes vers le bas : avant-bras et brachial.
reversewrist|Curl poignets inversé haltère|Avant-bras|H|i|Paume vers le bas, relève le dos de la main.
farmer|Marche du fermier (secondes)|Avant-bras|H|c|Haltères lourds, marche droit, épaules basses.
hang|Suspension à la barre (secondes)|Avant-bras|C|i|Tiens le plus longtemps possible : grip et épaules.
platepinch|Pince disques (secondes)|Avant-bras|C|i|Deux disques face lisse dehors, tenus du bout des doigts.
wristroller|Rouleau de poignet|Avant-bras|C|i|Enroule la corde jusqu'en haut puis déroule lentement.
rameur|Rameur|Cardio|M|d|Jambes, puis buste, puis bras ; retour dans l'ordre inverse.
skierg|SkiErg|Cardio|M|d|Tire avec tout le corps en fléchissant les hanches.
velosalle|Vélo d'appartement|Cardio|M|d|Bon pour l'échauffement ou une récup active.
airbike|Assault bike|Cardio|M|d|Bras et jambes ensemble ; parfait pour du fractionné court.
tapisinc|Marche rapide sur tapis incliné|Cardio|M|d|Pente 10 à 12 %, 5-6 km/h, sans te tenir aux barres.
stepper|Stepper / escalier|Cardio|M|d|Buste droit, ne t'appuie pas sur les poignées.
elliptique|Vélo elliptique|Cardio|M|d|Doux pour les articulations, bon jour de récup.
sledpush|Poussée de traîneau|Cardio|M|d|Bras tendus, petits pas rapides, corps penché.
corde|Corde à sauter|Cardio|C|d|Petits sauts sur l'avant des pieds, poignets qui tournent.
burpees|Burpees|Cardio|C|d|Squat, planche, pompe, saut : à ton rythme.
wallball|Wall balls|Cardio|C|d|Squat puis lance le médecine-ball sur la cible au mur.
mcheststd|Chest press debout (machine à disques)|Pecs|M|c|Un pied devant, gainage serré ; pousse sans arrondir les épaules.|plaques
minclfly|Pec deck unilatéral|Pecs|M|i|Un bras à la fois ; garde le buste face à toi, sans rotation.
inclsmith45|Développé incliné Smith prise serrée|Pecs|S|c|Mains largeur d'épaules : haut des pecs et triceps.
inclpoulie|Développé incliné à la poulie|Pecs|P|c|Banc à 30° entre deux poulies basses ; les mains se rejoignent en haut.
ecpoubanc|Écarté poulie allongé sur banc|Pecs|P|i|Tension constante, même en haut du mouvement ; coudes légèrement fléchis.
benchpause|Développé couché avec pause|Pecs|B|s|Barre arrêtée une seconde sur la poitrine, sans rebond ; avec pareur.
decline|Développé décliné barre|Pecs|B|c|Pieds bien calés, barre vers le bas des pecs ; avec pareur.
benchlarge|Développé couché prise large|Pecs|B|c|Un peu plus large que d'habitude, coudes à 60° ; charge plus légère.
inclhunil|Développé couché haltère à un bras|Pecs|H|c|Serre les abdos pour ne pas tourner ; l'autre main sur le ventre.
couchneutre|Développé couché haltères prise neutre|Pecs|H|c|Paumes face à face : plus doux pour les épaules.
svend|Svend press (disque)|Pecs|H|i|Serre le disque entre les paumes et tends les bras devant toi.
pompesanneaux|Pompes aux sangles|Pecs|C|c|Plus tu es à l'horizontale, plus c'est dur ; garde le corps gainé.|sangles
pompesgenoux|Pompes sur les genoux|Pecs|C|c|Corps droit des genoux aux épaules : la bonne étape avant les pompes classiques.
pompesarcher|Pompes archer|Pecs|C|c|Un bras pousse, l'autre reste presque tendu sur le côté.
pompesclap|Pompes claquées|Pecs|C|c|Pousse fort pour décoller les mains, réception souple.
pompeselast|Pompes avec élastique|Pecs|E|c|Élastique dans le dos, tenu sous les mains : plus dur en haut.
presselast|Développé élastique debout|Pecs|E|c|Élastique accroché derrière toi, pousse droit devant.
mrowbas|Rowing assis (machine)|Dos|M|c|Poitrine sortie, tire les coudes vers l'arrière sans te balancer.
mtractneutre|Tirage vertical (machine guidée)|Dos|M|c|Règle le boudin sur les cuisses ; tire les coudes vers les poches.
trowlibre|Rowing T-bar libre|Dos|B|c|Barre calée dans un coin ou une base landmine, dos plat, tire vers le ventre.|landmine
tirarriere|Tirage vertical prise en V|Dos|P|c|Poignée en V, amène-la vers le haut de la poitrine.
rowpronp|Rowing poulie basse debout|Dos|P|c|Buste penché, genoux fléchis, tire la barre vers le nombril.
rowcroise|Tirage poulies croisées à genoux|Dos|P|i|Une poignée par main, tire les coudes vers les côtes.
facepgenoux|Face pull à genoux|Dos|P|i|À genoux tu ne peux pas tricher ; tire vers le front.
rowbsupi|Rowing barre supination (Yates)|Dos|B|s|Paumes vers l'avant, buste à 45°, tire vers le nombril.
rowmeadows|Rowing Meadows|Dos|B|c|Barre dans un coin, un bras, coude qui s'écarte légèrement.|landmine
soulevesumo|Soulevé de terre sumo|Dos|B|s|Pieds larges, mains entre les jambes, buste plus droit.
soulevetrap|Soulevé de terre trap bar|Dos|B|s|Au centre de la barre hexagonale : plus facile pour garder le dos plat.|trap
souledeficit|Soulevé de terre sur marche (déficit)|Dos|B|s|Debout sur un disque : plus d'amplitude, donc moins lourd.
rowkroc|Rowing Kroc (haltère lourd)|Dos|H|c|Séries longues et lourdes ; un peu d'élan accepté en fin de série.
pullhbanc|Pull-over haltère en travers du banc|Dos|H|i|Seules les épaules reposent sur le banc, hanches basses.
rowrenegade|Renegade row|Dos|H|c|En planche sur deux haltères, tire l'un puis l'autre sans tourner le bassin.
tractlest|Tractions lestées|Dos|C|s|Ceinture ou haltère entre les pieds ; seulement si tu fais déjà 8 tractions propres.|tractions
tractlarge|Tractions prise large|Dos|C|s|Mains plus larges que les épaules, amplitude complète.|tractions
tractneg|Tractions négatives|Dos|C|c|Monte en sautant, redescends en 5 secondes : idéal pour réussir ta première.|tractions
tractelast|Tractions assistées à l'élastique|Dos|E|c|Élastique autour de la barre, un genou ou un pied dedans.|tractions,elastique
tractscap|Tractions scapulaires|Dos|C|i|Bras tendus, descends juste les épaules : réveille le dos avant de tirer.|tractions
muscleup|Muscle-up|Dos|C|s|Traction explosive puis passage au-dessus de la barre ; mouvement avancé.|tractions
rowsangles|Rowing aux sangles|Dos|C|c|Corps droit, tire la poitrine vers les mains ; avance les pieds pour durcir.|sangles
elastpulldown|Tirage vertical élastique|Dos|E|c|Élastique accroché en haut, tire les coudes vers les côtes.
kbgorilla|Rowing gorille kettlebells|Dos|K|c|Deux kettlebells au sol, tire l'une en appuyant sur l'autre.
mlatass|Élévations latérales assis (machine)|Épaules|M|i|Coudes contre les coussins ; monte sans hausser les épaules.
mshoulneutre|Développé épaules prise neutre (machine)|Épaules|M|c|Paumes face à face : plus confortable si l'épaule est sensible.
vikingpress|Viking press|Épaules|M|c|Debout, genoux souples, pousse les deux poignées au-dessus de toi.|plaques
milbarreass|Développé militaire barre assis|Épaules|B|s|Dos calé, barre devant le visage ; sécurités réglées.
bradford|Bradford press|Épaules|B|c|Passe la barre juste au-dessus de la tête, d'avant en arrière ; très léger.
uprightb|Tirage menton barre|Épaules|B|i|Prise large, arrêt à hauteur de poitrine pour protéger l'épaule.
latinc|Élévation latérale penchée à un bras|Épaules|H|i|Accroche-toi à un montant et penche-toi : plus de travail en haut.
latallonge|Élévation latérale allongé sur le côté|Épaules|H|i|Sur un banc incliné, un haltère léger, montée lente.
shoulneutre|Développé haltères prise neutre|Épaules|H|c|Paumes face à face, coudes légèrement devant toi.
shoulun|Développé haltère à un bras debout|Épaules|H|c|Serre les abdos et les fessiers pour ne pas pencher.
cubanpress|Cuban press|Épaules|H|i|Tirage, rotation, puis poussée ; très léger, pour la santé des épaules.
frontdisque|Élévation frontale au disque|Épaules|H|i|Disque tenu à deux mains, monte jusqu'aux yeux.
rothalt|Rotation externe haltère allongé|Épaules|H|i|Sur le côté, coude collé aux côtes, haltère très léger.
oiseauassis|Oiseau assis haltères|Épaules|H|i|Assis au bout du banc, poitrine sur les cuisses, ouvre les bras.
rotint|Rotation interne poulie|Épaules|P|i|Coude collé au corps, ramène la main vers le ventre.
shoulpou|Développé épaules à la poulie|Épaules|P|c|Assis entre deux poulies basses, pousse au-dessus de la tête.
yrpoulie|Élévation en Y à la poulie|Épaules|P|i|Câbles croisés en bas, monte les bras en Y.
handstand|Pompes en équilibre contre un mur|Épaules|C|s|Tête vers le sol en contrôle ; mouvement avancé.
wallwalk|Wall walk|Épaules|C|c|Pars en planche, monte les pieds au mur en reculant les mains.
elastpress|Développé épaules élastique|Épaules|E|c|Debout sur l'élastique, pousse au-dessus de la tête.
elastrot|Rotation externe élastique|Épaules|E|i|Coudes au corps, écarte les mains : parfait à l'échauffement.
kbpushpress|Push press kettlebell|Épaules|K|c|Petite flexion des jambes, puis pousse la kettlebell.
kbhalo|Halo kettlebell|Épaules|K|i|Fais tourner la kettlebell autour de la tête, coudes serrés.
turkish|Relevé turc (Turkish get-up)|Épaules|K|c|Du sol à debout, bras tendu au-dessus de toi ; apprends-le sans poids.
mcurlass|Curl biceps assis (machine)|Biceps|M|i|Coudes alignés avec l'axe de la machine, descente lente.
curlpupp|Curl pupitre à la poulie|Biceps|P|i|Tension constante, sans relâcher en haut.
curlallonge|Curl allongé à la poulie|Biceps|P|i|Au sol, câble entre les pieds : impossible de tricher.
curlpronpou|Curl unilatéral poulie basse|Biceps|P|i|Un bras à la fois, coude immobile.
curlbarresp|Spider curl barre EZ|Biceps|B|i|Poitrine sur le banc incliné, coudes vers le sol.
curllargeb|Curl barre prise large|Biceps|B|i|Mains plus larges que les épaules : intérieur du biceps.
curlstrict|Curl strict dos au mur|Biceps|B|c|Dos et fesses contre le mur ; zéro élan.
curlinverseh|Curl inversé haltères|Biceps|H|i|Paumes vers le bas : biceps, brachial et avant-bras.
curlwaiter|Curl serveur (waiter curl)|Biceps|H|i|Haltère tenu à la verticale, paumes sous le disque du haut.
curlassis|Curl haltères assis|Biceps|H|i|Dos droit, les deux bras ensemble.
curlmartinc|Curl marteau incliné|Biceps|H|i|Banc à 45°, paumes face à face.
curlsangles|Curl aux sangles|Biceps|C|i|Penché en arrière, amène les mains vers le front.|sangles
mtridips|Triceps assis à disques|Triceps|M|c|Coudes près du corps, pousse jusqu'aux bras tendus.|plaques
trisupin|Extension triceps prise supination|Triceps|P|i|Paumes vers le haut, un seul bras, charge légère.
tricroise|Extension triceps poulies croisées|Triceps|P|i|Câbles croisés devant toi, tends les bras vers l'extérieur.
trifrontpou|Barre au front à la poulie|Triceps|P|i|Sur un banc, poulie basse derrière toi, coudes fixes.
trivbar|Extension triceps barre en V|Triceps|P|i|Coudes collés, presse vers le bas, une seconde en bas.
benchserre|Développé couché prise serrée barre|Triceps|B|s|Mains largeur d'épaules, coudes le long du corps ; avec pareur.
frontder|Barre derrière la tête EZ|Triceps|B|i|Assis, coudes vers le plafond, descends derrière la tête.
trihun|Extension triceps haltère à un bras|Triceps|H|i|Bras à la verticale, l'autre main soutient le coude.
trirolling|Rolling triceps haltères|Triceps|H|i|Descends vers les oreilles, laisse filer un peu en arrière, puis tends.
dipsbarre|Dips triceps (buste droit)|Triceps|C|s|Buste vertical, coudes serrés, descends jusqu'à 90°.|dips
trisangles|Extension triceps aux sangles|Triceps|C|i|Penché vers l'avant, plie les coudes puis repousse.|sangles
tripike|Extension triceps au poids du corps|Triceps|C|i|Mains sur une barre basse, plie les coudes, tête sous la barre.
kickelast|Kickback élastique|Triceps|E|i|Buste penché, tends l'avant-bras vers l'arrière.
pressev|Presse à cuisses 45° pieds bas|Quadriceps|M|c|Pieds bas sur le plateau : plus de quadriceps ; talons collés.
pressehaut|Presse à cuisses pieds hauts et larges|Fessiers|M|c|Pieds hauts : plus de fessiers et d'ischios.
hackinv|Hack squat inversé|Fessiers|M|c|Face à la machine, pousse les fesses en arrière.|hack
squatguide|Squat guidé (machine)|Quadriceps|M|c|Épaules sous les coussins ; bonne étape avant la barre libre.
smithfront|Squat avant Smith|Quadriceps|S|c|Bras croisés sur la barre, buste droit.
smithsplit|Split squat Smith|Quadriceps|S|c|Pieds fixes, un devant l'autre, descends à la verticale.
squatpoulie|Squat à la poulie basse|Quadriceps|P|c|Tiens la barre de la poulie devant toi, assieds-toi en arrière.
legextpou|Extension de jambe à la poulie|Quadriceps|P|i|Chevillère sur la poulie basse, tends le genou.
squatpause|Squat barre avec pause|Quadriceps|B|s|Deux secondes en bas ; sécurités réglées.
boxsquat|Box squat|Quadriceps|B|s|Assieds-toi en contrôle sur la box puis remonte.|box,barre
zercher|Squat Zercher|Quadriceps|B|c|Barre dans le creux des coudes, buste droit.
overheadsq|Squat bras tendus (overhead)|Quadriceps|B|c|Barre au-dessus de la tête ; demande beaucoup de mobilité.
fentesb|Fentes barre|Quadriceps|B|c|Barre sur le haut du dos, grand pas, buste droit.
splitb|Split squat barre|Quadriceps|B|c|Pieds fixes, descends droit ; stable et lourd.
landsquat|Squat landmine|Quadriceps|B|c|Bout de barre contre la poitrine : très naturel pour débuter.|landmine
thruster|Thruster barre|Quadriceps|B|c|Squat avant puis poussée d'un seul geste.
squath|Squat haltères|Quadriceps|H|c|Un haltère de chaque côté, talons au sol.
fentesav|Fentes avant haltères|Quadriceps|H|c|Pas en avant, repousse fort pour revenir.
fenteslat|Fentes latérales|Quadriceps|H|c|Un grand pas sur le côté, l'autre jambe tendue.
splith|Split squat haltères|Quadriceps|H|c|Pieds fixes ; plus facile que les bulgares.
thrusterh|Thruster haltères|Quadriceps|H|c|Squat puis poussée au-dessus de la tête.
cyclistsq|Cyclist squat (talons surélevés)|Quadriceps|H|c|Talons sur un disque, pieds serrés : cible les quadriceps.
boxjump|Box jump|Quadriceps|C|c|Saute, réception souple, redescends en marchant.|box
pistol|Pistol squat|Quadriceps|C|s|Une jambe tendue devant ; tiens-toi à un montant au début.
stepuppdc|Step-up au poids du corps|Quadriceps|C|c|Monte sur le banc sans t'aider de la jambe du bas.
fentespdc|Fentes au poids du corps|Quadriceps|C|c|Genou arrière proche du sol, buste droit.
fentessaut|Fentes sautées|Quadriceps|C|c|Change de jambe en l'air, réception souple.
squatsangles|Squat aux sangles|Quadriceps|C|c|Tiens les sangles pour t'équilibrer et descends plus bas.|sangles
squatelast|Squat élastique|Quadriceps|E|c|Debout sur l'élastique, tenu aux épaules.
kbfrontsq|Squat avant kettlebells|Quadriceps|K|c|Kettlebells sur les avant-bras, coudes près du corps.
kbfentes|Fentes kettlebell|Quadriceps|K|c|Kettlebell contre la poitrine ou une dans chaque main.
nordicass|Nordic curl assisté à l'élastique|Ischios|E|c|L'élastique retient ton buste : descends lentement.
legcurlpou|Leg curl à la poulie|Ischios|P|i|Chevillère, debout, ramène le talon vers la fesse.
sdtpoulie|Soulevé de terre roumain à la poulie|Ischios|P|c|Face à la poulie basse, fesses en arrière, dos plat.
sdtunilb|Soulevé de terre roumain unilatéral barre|Ischios|B|c|Hanches face au sol, dos plat ; charge légère.
sdtroumsnatch|Soulevé de terre roumain prise large|Ischios|B|c|Prise d'arraché : plus d'amplitude et de haut du dos.
seatedgm|Good morning assis|Ischios|B|c|Assis sur un banc, penche le buste dos plat ; léger.
legcurlh|Leg curl haltère entre les pieds|Ischios|H|i|À plat ventre sur un banc, haltère bien serré.
bstance|Soulevé de terre roumain B-stance|Ischios|H|c|Un pied légèrement en arrière, le poids sur la jambe avant.
legcurlsangles|Leg curl aux sangles|Ischios|C|i|Talons dans les sangles, hanches hautes.|sangles
legcurlslide|Leg curl glissé au sol|Ischios|C|i|Talons sur une serviette, glisse et ramène.
kbdeadlift|Soulevé de terre kettlebell|Ischios|K|c|Kettlebell entre les pieds : l'idéal pour apprendre le geste.
kbsingleleg|Soulevé de terre une jambe kettlebell|Ischios|K|c|L'autre jambe part en arrière, bassin à plat.
powerclean|Épaulé (power clean)|Ischios|B|s|Tire la barre explosive jusqu'aux épaules ; apprends-le avec un coach.
hangclean|Épaulé suspendu (hang clean)|Ischios|B|s|Départ au-dessus des genoux, extension rapide des hanches.
snatch|Arraché (power snatch)|Ischios|B|s|Du sol au-dessus de la tête d'un trait ; technique avant tout.
cleanjerk|Épaulé-jeté|Ischios|B|s|Barre aux épaules, puis au-dessus de la tête ; avec un coach au début.
kbclean|Épaulé kettlebell|Ischios|K|c|Kettlebell proche du corps, réception douce sur l'avant-bras.
kbsnatch|Arraché kettlebell|Ischios|K|c|Du swing au-dessus de la tête, sans cogner le poignet.
hipthunil|Hip thrust une jambe|Fessiers|C|c|Haut du dos sur le banc, une jambe en l'air.
hipthh|Hip thrust haltère|Fessiers|H|c|Haltère sur les hanches, une seconde en haut.
glutebridgeb|Pont fessier barre|Fessiers|B|c|Au sol, amplitude courte : charge plus lourde.
kbridgeunil|Pont fessier une jambe|Fessiers|C|i|Pousse dans le talon, bassin horizontal.
frogpump|Frog pumps|Fessiers|C|i|Plantes de pieds jointes, séries longues.
clam|Coquillage (clamshell)|Fessiers|E|i|Sur le côté, ouvre le genou sans rouler le bassin.
abductelast|Abduction assis élastique|Fessiers|E|i|Élastique aux genoux, écarte et retiens le retour.
hipthelast|Hip thrust élastique|Fessiers|E|c|Élastique sur les hanches, calé de chaque côté.
donkeykick|Donkey kicks|Fessiers|C|i|À quatre pattes, pousse le talon vers le plafond.
firehydrant|Fire hydrant|Fessiers|C|i|À quatre pattes, ouvre la hanche sur le côté.
stephaut|Step-up haut fessiers|Fessiers|H|c|Marche haute, buste un peu penché en avant.
squatsumoh|Squat sumo haltère|Fessiers|H|c|Pieds larges, pointes ouvertes, haltère entre les jambes.
sdtsumoh|Soulevé de terre sumo haltères|Fessiers|H|c|Pieds larges, buste droit, serre les fessiers en haut.
adductpou|Adduction à la poulie|Fessiers|P|i|Chevillère, ramène la jambe devant l'autre.|poulies|Quadriceps
copenhague|Planche copenhague|Fessiers|C|i|Jambe du haut sur un banc : adducteurs ; commence genou plié.||Quadriceps
hyperfess|Extension 45° axée fessiers|Fessiers|C|i|Haut du dos arrondi, serre les fessiers pour remonter.|banc45
reversehyper|Reverse hyper|Fessiers|M|i|Buste posé, monte les jambes avec les fessiers.
molletdebp|Mollets debout haltères|Mollets|H|i|Pointes sur un disque, monte haut, descends lentement.
molletassh|Mollets assis haltères|Mollets|H|i|Haltères sur les genoux, pointes surélevées.
molletbarre|Mollets debout barre|Mollets|B|i|Barre sur le dos, dans un rack ; amplitude complète.
mollethack|Mollets au hack squat|Mollets|M|i|Dos contre le dossier, pointes au bord du plateau.|hack
molletpreuni|Mollets à la presse, une jambe|Mollets|M|i|Un côté à la fois, charge légère.
molletexcent|Mollets excentriques sur marche|Mollets|C|i|Monte à deux pieds, redescends sur un seul en 4 secondes.
molletsaut|Pogos (petits sauts)|Mollets|C|i|Chevilles raides, contacts brefs : utile pour la course.
molletdonkeyp|Mollets buste penché|Mollets|C|i|Mains sur un banc, bassin en arrière, grande amplitude.
tibialelast|Tibial antérieur élastique|Mollets|E|i|Élastique sur le pied, ramène la pointe vers toi.
farmertoes|Marche sur la pointe des pieds|Mollets|H|i|Haltères en main, petits pas, talons hauts.
plancheupdown|Planche dynamique (coudes puis mains)|Abdos|C|a|Passe des avant-bras aux mains sans balancer les hanches.
gainpoulie|Pallof press à genoux|Abdos|P|a|À genoux, bras tendus devant toi, sans tourner.
crpoudeb|Crunch poulie debout|Abdos|P|a|Dos à la poulie, corde aux épaules, enroule le buste.
flexlatpou|Flexion latérale poulie|Abdos|P|a|Poulie basse, penche-toi puis redresse avec les obliques.
flexlath|Flexion latérale haltère|Abdos|H|a|Un seul haltère, sans rotation du buste.
situp|Relevé de buste (sit-up)|Abdos|C|a|Monte tout le buste ; pieds libres pour préserver les hanches.
situplest|Relevé de buste avec disque|Abdos|H|a|Disque contre la poitrine, montée contrôlée.
crunchinv|Crunch inversé|Abdos|C|a|Décolle le bassin, ramène les genoux vers la poitrine.
ciseaux|Ciseaux (flutter kicks)|Abdos|C|a|Bas du dos plaqué, petites amplitudes.
heeltouch|Touches de talons|Abdos|C|a|Épaules décollées, touche un talon puis l'autre.
toetouch|Crunch jambes à la verticale|Abdos|C|a|Jambes en l'air, touche tes pointes de pieds.
dragonflag|Dragon flag|Abdos|C|a|Corps droit comme une planche ; mouvement avancé.
lsit|L-sit (secondes)|Abdos|C|a|Sur des barres, jambes tendues devant ; genoux pliés pour débuter.|dips
plancherkc|Planche RKC (secondes)|Abdos|C|a|Serre tout au maximum ; 10 à 20 secondes suffisent.
planchelest|Planche lestée (secondes)|Abdos|H|a|Disque sur le bas du dos, posé par quelqu'un.
planchebal|Planche sur ballon (secondes)|Abdos|C|a|Avant-bras sur le ballon, reste stable.|ballon
stirpot|Stir the pot|Abdos|C|a|En planche sur le ballon, dessine de petits cercles.|ballon
crunchbal|Crunch sur ballon|Abdos|C|a|Bas du dos sur le ballon : plus d'amplitude.|ballon
pikesangles|Pike aux sangles|Abdos|C|a|Pieds dans les sangles, monte les fesses.|sangles
genouxsusp|Relevés de genoux suspendu|Abdos|C|a|Enroule le bassin ; plus facile que jambes tendues.|tractions
bearcrawl|Marche de l'ours|Abdos|C|a|Genoux à 5 cm du sol, main et pied opposés.
inchworm|Inchworm|Abdos|C|a|Marche avec les mains jusqu'en planche, puis reviens.
slam|Medball slam|Abdos|C|a|Lève le ballon haut et écrase-le au sol.|medball
rotmedball|Lancer rotatif medball|Abdos|C|a|De profil au mur, la puissance vient des hanches.|medball
vacuum|Stomach vacuum|Abdos|C|a|Expire à fond puis rentre le ventre 10 à 20 secondes.
wristder|Curl poignets derrière le dos|Avant-bras|B|i|Barre derrière les cuisses, enroule les doigts puis les poignets.
wristpou|Curl poignets à la poulie|Avant-bras|P|i|Avant-bras posé, tension continue.
wristh|Curl poignets haltères|Avant-bras|H|i|Avant-bras sur les cuisses, paumes vers le haut.
pronosup|Pronation et supination haltère|Avant-bras|H|i|Tiens l'haltère par un bout, tourne lentement.
farmerkb|Marche du fermier kettlebells (secondes)|Avant-bras|K|c|Épaules basses, petits pas rapides.
farmertrap|Marche du fermier trap bar (secondes)|Avant-bras|B|c|Très lourd possible, dos droit.|trap
rackcarry|Marche kettlebell en rack (secondes)|Avant-bras|K|c|Kettlebell à l'épaule, côtes rentrées.
hangserv|Suspension à la serviette (secondes)|Avant-bras|C|i|Serviette sur la barre : excellent pour la poigne.|tractions
gripper|Pince à main (gripper)|Avant-bras|C|i|Ferme complètement, ouvre lentement.
plategrip|Pince disque à une main (secondes)|Avant-bras|H|i|Un disque tenu du bout des doigts, bras le long du corps.
tapiscourse|Course sur tapis|Cardio|M|d|Pente à 1 % pour se rapprocher de la course dehors.
tapisfrac|Fractionné sur tapis|Cardio|M|d|Ex. 8 × 1 min vite, 1 min lente ; échauffe-toi 8 minutes.
velofrac|Fractionné sur vélo|Cardio|M|d|Ex. 10 × 30 s à fond, 30 s tranquille.
spinning|Vélo de biking (RPM)|Cardio|M|d|Règle la selle à hauteur de hanche.
bikeerg|BikeErg|Cardio|M|d|Garde une cadence de 80 à 100 tours par minute.|airbike
rameurfrac|Fractionné au rameur|Cardio|M|d|Ex. 6 × 250 m, récup 1 min.
stairmaster|Escalier sans fin (StairMaster)|Cardio|M|d|Pose le pied entier, sans te suspendre aux barres.
sledpull|Tirage de traîneau|Cardio|M|d|Marche arrière, bras tendus : très doux pour les genoux.
battle|Battle ropes|Cardio|C|d|Genoux fléchis, vagues rapides ; 30 s de travail, 30 s de repos.|battle
jumpingjack|Jumping jacks|Cardio|C|d|Bon échauffement partout, sans matériel.
highknees|Montées de genoux|Cardio|C|d|Buste droit, genoux à hauteur de hanches.
boxstep|Montées sur box|Cardio|C|d|Rythme régulier, alterne les jambes.|box
devilpress|Devil press|Cardio|H|d|Burpee sur haltères, puis au-dessus de la tête.
manmaker|Man maker|Cardio|H|d|Pompe, deux rowings, épaulé, thruster ; haltères légers.
kbcomplex|Complexe kettlebell|Cardio|K|d|Swing, épaulé, squat, poussée sans poser.
boxeombre|Shadow boxing|Cardio|C|d|Garde haute, déplacements, rounds de 3 minutes.
sac|Sac de frappe|Cardio|C|d|Bande tes mains ; poignets droits à l'impact.|sac
etpecs|Étirement des pecs au mur|Mobilité|C|e|Avant-bras au mur, tourne doucement le buste.||Pecs
etdos|Étirement du dos suspendu|Mobilité|C|e|Suspends-toi à la barre et relâche les épaules.|tractions|Dos
etenfant|Posture de l'enfant|Mobilité|C|e|Fesses sur les talons, bras loin devant.||Dos
etchat|Chat-vache|Mobilité|C|e|Arrondis puis creuse le dos lentement, avec la respiration.||Dos
etepaule|Étirement de l'épaule bras croisé|Mobilité|C|e|Bras tendu devant la poitrine, épaule basse.||Épaules
etdisloc|Passages d'épaules à l'élastique|Mobilité|E|e|Bras tendus, passe l'élastique devant puis derrière.||Épaules
etmur|Glissés au mur (wall slides)|Mobilité|C|e|Dos et avant-bras contre le mur, monte et descends.||Épaules
ettriceps|Étirement des triceps|Mobilité|C|e|Main dans le dos, pousse doucement le coude.||Triceps
etbiceps|Étirement des biceps au mur|Mobilité|C|e|Paume au mur derrière toi, tourne le buste.||Biceps
etavbras|Étirement des avant-bras|Mobilité|C|e|Bras tendu, tire doucement les doigts vers toi.||Avant-bras
etpsoas|Étirement du psoas en fente|Mobilité|C|e|Genou au sol, rentre le bassin, avance un peu.||Quadriceps
etcouch|Couch stretch|Mobilité|C|e|Tibia contre un mur ou un banc, buste droit.||Quadriceps
etquad|Étirement des quadriceps debout|Mobilité|C|e|Talon vers la fesse, genoux serrés.||Quadriceps
etischios|Étirement des ischios jambe tendue|Mobilité|C|e|Talon sur un banc, dos plat, penche-toi.||Ischios
etpince|Pince assise|Mobilité|C|e|Jambes tendues, dos long, sans forcer.||Ischios
etpigeon|Posture du pigeon|Mobilité|C|e|Tibia devant toi, bassin de face ; arrête si le genou tire.||Fessiers
etfess|Étirement du fessier allongé|Mobilité|C|e|Cheville sur le genou opposé, ramène la cuisse.||Fessiers
et9090|Hanches 90/90|Mobilité|C|e|Assis, passe les genoux d'un côté à l'autre.||Fessiers
etpapillon|Papillon|Mobilité|C|e|Plantes de pieds jointes, dos droit.||Quadriceps
etgrenouille|Grenouille|Mobilité|C|e|À quatre pattes, genoux larges, recule les hanches.||Quadriceps
etmollet|Étirement des mollets au mur|Mobilité|C|e|Jambe arrière tendue, talon au sol.||Mollets
etcheville|Mobilité de cheville genou au mur|Mobilité|C|e|Avance le genou vers le mur sans lever le talon.||Mollets
etworld|World's greatest stretch|Mobilité|C|e|Grande fente, coude vers le sol, puis ouvre le bras.||Fessiers
etthorax|Rotation thoracique au sol|Mobilité|C|e|Sur le côté, genoux pliés, ouvre le bras derrière.||Dos
etsquat|Squat profond tenu|Mobilité|C|e|Talons au sol, coudes contre les genoux.||Fessiers
etcobra|Cobra|Mobilité|C|e|Sur le ventre, monte le buste, épaules basses.||Abdos
rlquad|Rouleau quadriceps|Mobilité|C|e|Lentement ; arrête-toi sur les points sensibles.|rouleau|Quadriceps
rldos|Rouleau haut du dos|Mobilité|C|e|Mains derrière la tête, évite le bas du dos.|rouleau|Dos
rlfess|Rouleau fessiers|Mobilité|C|e|Assis sur le rouleau, cheville sur le genou.|rouleau|Fessiers
rlmollet|Rouleau mollets|Mobilité|C|e|Une jambe à la fois, tourne le pied.|rouleau|Mollets
`.trim().split('\n').map(l => { const [id, n, m, eq, k, tip, need, z] = l.split('|'); const d = { s: [4, '6-8', 150], c: [3, '8-10', 120], i: [3, '12-15', 60], a: [3, '15', 45], d: [1, '10-20 min', 60], e: [2, '30 s', 15] }[k]; return { id, n, m, eq, k, sets: d[0], reps: d[1], rest: d[2], tip: tip || '', need: need || '', z: z || '', q: n.replace(/\(.*?\)/g, '') + ' technique' }; });
window.EQUIP = { M: 'Machine', S: 'Smith', P: 'Poulie', H: 'Haltères', B: 'Barre', K: 'Kettlebell', E: 'Élastique', C: 'Poids du corps' };
window.MUSCLES = ['Pecs', 'Dos', 'Épaules', 'Biceps', 'Triceps', 'Quadriceps', 'Ischios', 'Fessiers', 'Mollets', 'Abdos', 'Avant-bras', 'Cardio', 'Mobilité'];
