/* Envoi des séances de muscu vers Strava, séries comprises. Réservé à l'administrateur : personne d'autre n'en voit trace.
   Les jetons Strava restent sur le serveur de l'app solo ; ici, on prépare la séance et on suit son envoi. */
(() => {
const C = () => window.CARNET, S = () => C().S(), num = v => parseFloat(String(v ?? '').replace(',', '.')) || 0;

/* Nos exercices → le nom exact du catalogue Strava. Un exercice absent prend le nom général de son muscle. */
const MAP = `
CHEST_PRESS chestpl
MACHINE_CHEST_PRESS mchest mcheststd
MACHINE_INCLINE_CHEST_PRESS minclp chesti
MACHINE_ISOLATERAL_CHEST_PRESS chestp
MACHINE_DECLINE_BENCH_PRESS mdecl mhsdecl smithdecl
PEC_DECK_BUTTERFLY pecdeck
MACHINE_CHEST_FLY minclfly
BENCH_PRESS_GENERIC smithflat landmine presselast
SMITH_MACHINE_INCLINE_BENCH_PRESS inclb inclsmith45
CABLE_CROSSOVER ecpou echb ecpoubanc
LOW_CABLE_FLY_CROSSOVERS ecbh
CABLE_FLY_ONE ecpoumid
SINGLE_ARM_CABLE_CHEST_PRESS cablepress
INCLINE_CABLE_PRESS inclpoulie
BARBELL_BENCH_PRESS bench decline
PAUSED_BENCH_PRESS benchpause
WIDE_GRIP_BARBELL_BENCH_PRESS benchlarge
CLOSE_GRIP_BARBELL_BENCH_PRESS benchserre couchserre
DUMBBELL_BENCH_PRESS couchh
SINGLE_ARM_DUMBBELL_BENCH_PRESS inclhunil
NEUTRAL_GRIP_DUMBBELL_BENCH_PRESS couchneutre
INCLINE_DUMBBELL_BENCH_PRESS inclh
DECLINE_DUMBBELL_BENCH_PRESS declh
DUMBBELL_FLYE ecarth
INCLINE_DUMBBELL_FLYE inclfly
BAND_CHEST_FLY elasticfly
DUMBBELL_SQUEEZE_PRESS squeezep
DUMBBELL_FLOOR_PRESS floorpress
FLOOR_BENCH_PRESS kbfloor
DUMBBELL_PULLOVER pullh pullhbanc
SVEND_PRESS_PLATE_SQUEEZE svend
ASSISTED_CHEST_DIP mdips
CHEST_DIP dips
PUSH_UP_GENERIC pompes pompeslarg pompesanneaux pompeselast
DECLINE_PUSH_UP pompesd
INCLINE_PUSH_UP pompesinc
MODIFIED_PUSH_UP pompesgenoux
ARCHER_PUSH_UP pompesarcher
CLAP_PUSH_UPS pompesclap
DIAMOND_PUSH_UP pompesdia
PIKE_PUSH_UP pikepush
HANDSTAND_PUSH_UP handstand
PLANK_TO_PUSH_UP plancheupdown
MACHINE_ASSISTED_PULL_UP mtract
PULL_UP_GENERIC tract
CLOSE_GRIP_CHIN_UP tractsup
NEUTRAL_GRIP_PULL_UP tractneutre
WEIGHTED_CHIN_UP tractlest
WIDE_PULL_UP tractlarge
NEGATIVE_PULL_UP tractneg
ASSISTED_CHIN_UP tractelast
SCAPULAR_RETRACTION tractscap
BAR_MUSCLE_UP muscleup
LAT_PULLDOWN tirhs tirvert mtractneutre elastpulldown
SINGLE_ARM_LAT_PULLDOWN tirhsunil pullpoulie1 rowcroise
CABLE_LAT_PULLDOWN_CLOSE_GRIP tirneu tirarriere
UNDERHAND_LAT_PULLDOWN tirsupi
STRAIGHT_ARM_PULLDOWN pullo bratend
MACHINE_CHEST_SUPPORTED_ROW mrow
MACHINE_SEATED_ROW rowiso rowhsbas mrowbas
MACHINE_ISOLATERAL_HIGH_ROW rowhshaut
T_BAR_ROW rowt trowlibre
MACHINE_PULLOVER mpullo
MACHINE_BACK_EXTENSION mlomb
BACK_EXTENSION lomb hyperfess
REVERSE_HYPER reversehyper
SUPERMAN_FROM_FLOOR superman
SHRUG_GENERIC mshrug mshrugm
BARBELL_SHRUG shrugbar
DUMBBELL_SHRUG shrug
INVERTED_ROW invrow
SEATED_CABLE_ROW rowp rowlarge rowunip rowpronp
FACE_PULL rowcorde facep facepgenoux
BENT_OVER_BARBELL_ROW rowb pendlay
REVERSE_GRIP_BARBELL_ROW rowbsupi
MEADOWS_ROW rowmeadows
DUMBBELL_ROW rowuni rowkroc
CHEST_SUPPORTED_ROW rowinc
SEAL_ROW rowseal
KETTLEBELL_ROW kbrow
GORILLA_ROW kbgorilla
RENEGADE_ROW rowrenegade
SUSPENSION_LOW_ROW rowsangles
ROW_GENERIC elasticrow
RACK_PULL rackpull
BARBELL_DEADLIFT souleve souledeficit
SUMO_DEADLIFT soulevesumo sdtsumoh
TRAP_BAR_DEADLIFT soulevetrap
MACHINE_SEATED_SHOULDER_PRESS mshoul shoulhs mshoulneutre
SHOULDER_PRESS_GENERIC vikingpress landpress kbpress cubanpress shoulpou elastpress
SMITH_MACHINE_OVERHEAD_PRESS smithmil
SEATED_DUMBBELL_SHOULDER_PRESS milit
OVERHEAD_DUMBBELL_PRESS shoulneutre
STANDING_SINGLE_ARM_SHOULDER_PRESS shoulun
ARNOLD_PRESS arnold
STANDING_BARBELL_PRESS militb
SEATED_BARBELL_PRESS milbarreass
BARBELL_BEHIND_THE_HEAD_SHOULDER_PRESS bradford
BARBELL_PUSH_PRESS pushpress
PUSH_PRESS kbpushpress
LATERAL_RAISE_GENERIC mlat lath elasticlat mlatass latinc latallonge
SEATED_DUMBBELL_LATERAL_RAISE seatedlat
CABLE_LATERAL_RAISE latpou latpouderr
FRONT_RAISE frontpou frontal
PLATE_FRONT_RAISE frontdisque
MACHINE_REAR_DELT_REVERSE_FLY oiseau
CABLE_REAR_DELT_REVERSE_FLY oiseaupou
DUMBBELL_REAR_DELT_FLY oiseauh oiseauassis
FLOOR_Y_RAISE ytraise yrpoulie
CABLE_UPRIGHT_ROW upright
BARBELL_UPRIGHT_ROW uprightb
FORTY_FIVE_DEGREE_CABLE_EXTERNAL_ROTATION extrot
SHOULDER_STABILITY_GENERIC rothalt rotint elastrot
BAND_PULLAPARTS pullapart
WALL_WALK wallwalk
KETTLEBELL_HALO kbhalo
TURKISH_GET_UP turkish
MACHINE_BICEP_CURL mcurl mcurlass
CABLE_BICEPS_CURL curlpb curlpouliebarre curlpupp curlallonge curlpronpou
CABLE_OVERHEAD_CURL curlph
BAYESIAN_CURL curlbayes
CABLE_HAMMER_CURL marteaucorde
STANDING_EZ_BAR_BICEPS_CURL curlez
BARBELL_BICEPS_CURL curlb curllargeb curlstrict
EZ_BAR_PREACHER_CURL pupitre
TWENTY_ONES_BICEP_CURL curl21
DRAG_CURL dragcurl
DUMBBELL_HAMMER_CURL marteau curlmartinc
CROSS_BODY_HAMMER_CURL curlmarteaucroise
STANDING_DUMBBELL_BICEPS_CURL curlh curlwaiter
INCLINE_DUMBBELL_BICEPS_CURL curlinc
CONCENTRATION_CURL curlconc
CURL_GENERIC curlpupitreh curlelastic curlinverseh curlassis
DUMBBELL_ZOTTMAN_CURL curlzottman
SPIDER_CURL spider curlbarresp
KETTLEBELL_BICEPS_CURL curlkb
SUSPENSION_BICEP_CURL curlsangles
MACHINE_TRICEP_EXTENSION mtri mtrioverhead
SEATED_DIP_MACHINE mdipstri mtridips
JM_PRESS jmpress
CABLE_TRICEPS_PUSHDOWN tricorde tribarre trisupin trivbar
CABLE_SINGLE_ARM_TRICEPS_PUSHDOWN tripouli1
CABLE_OVERHEAD_TRICEPS_EXTENSION trioverhead
TRICEPS_EXTENSION_GENERIC kickpou tricroise trifrontpou trielastic trisangles tripike trirolling kickelast
SKULL_CRUSHER front
DUMBBELL_SKULLCRUSHER frontH
OVERHEAD_DUMBBELL_TRICEPS_EXTENSION trih
DUMBBELL_SINGLE_ARM_TRICEP_EXTENSION trihun
DUMBBELL_WIDEELBOW_TRICEPS_PRESS tatepress
SEATED_BARBELL_OVERHEAD_TRICEPS_EXTENSION frontder
DUMBBELL_KICKBACK kickback
BENCH_DIP dipsbanc
TRICEP_DIP dipsbarre
MACHINE_LEG_PRESS presse pressehoriz pressev pressehaut
MACHINE_SINGLE_LEG_PRESS presseunil
MACHINE_HACK_SQUAT hack hackinv
PENDULUM_SQUAT pendsq
BELT_SQUAT beltsq
SQUAT_GENERIC vsq squatguide squatpoulie landsquat squatsangles squatelast
SMITH_MACHINE_SQUAT smithsq smithfront
MACHINE_LEG_EXTENSION legext
MACHINE_SINGLE_LEG_QUAD_EXTENSION legextunil legextpou
SMITH_MACHINE_LUNGE smithfentes smithsplit
BARBELL_BULGARIAN_SPLIT_SQUAT smithbulg
BARBELL_BACK_SQUAT squat squatpause
BARBELL_FRONT_SQUAT frontsq
BARBELL_BOX_SQUAT boxsquat
ZERCHER_SQUAT zercher
OVERHEAD_SQUAT overheadsq
THRUSTERS thruster
DUMBBELL_THRUSTERS thrusterh
GOBLET_SQUAT goblet kbgoblet
DUMBBELL_SQUAT squath
HEEL_ELEVATED_SQUAT cyclistsq
DUMBBELL_BULGARIAN_SPLIT_SQUATS bulg
DUMBBELL_WALKING_LUNGES fentes
DUMBBELL_REVERSE_LUNGE fentesarr
LUNGE_GENERIC fentesav fentespdc
LATERAL_LUNGE fenteslat
DUMBBELL_SPLIT_SQUAT splith
BARBELL_LUNGE fentesb
BARBELL_SPLIT_SQUAT splitb
KETTLEBELL_LUNGE kbfentes
CURTSY_LUNGE fentescroise
ALTERNATING_JUMP_LUNGE fentessaut
STEP_UP stepup stepuppdc stephaut boxstep
AIR_SQUAT squatpdc
BODY_WEIGHT_JUMP_SQUAT jumpsq
SISSY_SQUAT sissy
WALL_SIT wallsit
PISTOL_SQUAT pistol
KB_FRONT_RACKED_SQUAT kbfrontsq
BOX_JUMP boxjump
LEG_CURL_GENERIC legcurl legcurlpou legcurlh
MACHINE_LEG_CURL_SEATED legcurlass
STANDING_LEG_CURL legcurldebout
SLIDING_LEG_CURL legcurlballon legcurlsangles legcurlslide
NORDIC_CURL nordic nordicass
GLUTE_HAM_RAISE ghr
DUMBBELL_ROMANIAN_DEADLIFTS sdtroum
SINGLE_LEG_DUMBBELL_ROMANIAN_DEADLIFTS sdtunil
ROMANIAN_DEADLIFTS sdtsmith
BARBELL_ROMANIAN_DEADLIFT sdtroumB
SNATCH_GRIP_DEADLIFT sdtroumsnatch
SINGLE_LEG_BARBELL_ROMANIAN_DEADLIFTS sdtunilb
STAGGERED_RDLS bstance
CABLE_RDL sdtpoulie pullthrough
BARBELL_STRAIGHT_LEG_DEADLIFT sdtjambestend
KETTLEBELL_DEADLIFT kbdeadlift
SINGLE_LEG_STRAIGHT_LEG_DEADLIFT kbsingleleg
BARBELL_GOOD_MORNING goodmorning seatedgm
BARBELL_POWER_CLEAN powerclean
BARBELL_HANG_POWER_CLEAN hangclean
BARBELL_POWER_SNATCH snatch
CLEAN_AND_JERK cleanjerk
KETTLEBELL_CLEAN kbclean
SINGLE_ARM_KETTLEBELL_SNATCH kbsnatch
KETTLEBELL_SWING kbswing
MACHINE_HIP_THRUST mhip smithhip
BARBELL_HIP_THRUST hipthrust
DUMBBELL_HIP_THRUST hipthh glutebridgeH
HIP_THRUST hipthelast
SINGLE_LEG_HIP_RAISE hipthunil
GLUTE_BRIDGE glutebridge
BARBELL_PARTIAL_GLUTE_BRIDGE glutebridgeb
SINGLE_LEG_GLUTE_BRIDGE kbridgeunil
FROG_PUMP frogpump
MACHINE_GLUTE_KICKBACK mglute mkickfess
CABLE_KICKBACK kickfess
DONKEY_KICKS donkeykick
FIRE_HYDRANTS firehydrant
CLAMS clam
MACHINE_HIP_ABDUCTION abduct
CABLE_HIP_ABDUCTION abductpoulie
STANDING_HIP_ABDUCTION abductelast
MACHINE_HIP_ADDUCTION adduct
STANDING_ADDUCTION adductpou
SUMO_SQUAT kbsumo squatsumoh
LATERAL_WALKS_WITH_BAND_AT_ANKLES elasticwalk
SL_COPENHAGEN_PLANK copenhague
STANDING_CALF_RAISE mollet molletsmith molletpdc molletbarre mollethack donkey molletdonkeyp
SEATED_CALF_RAISE molletass
MACHINE_CALF_PRESS molletpresse molletpreuni
SINGLE_LEG_DUMBBELL_STANDING_CALF_RAISE molletunil
DUMBBELL_DOUBLE_LEG_CALF_RAISE_ON_STEP molletdebp
SEATED_DUMBBELL_CALF_RAISE molletassh
FLOATING_HEEL_DROP molletexcent
POGO_JUMPS molletsaut
TIBIALIS_RAISE tibial tibialelast
DUMBBELL_WALKING_CALF_RAISES farmertoes
AB_CRUNCH_MACHINE crmach
CABLE_CRUNCH crpou crpoudeb
PALLOF_PRESS pallof gainpoulie
UP_TO_DOWN_CABLE_TWIST bucheron
DOWN_TO_UP_CABLE_TWIST bucheronbh
CHOP_GENERIC mrot landminerot
DUMBBELL_RUSSIAN_TWIST twist
SUITCASE_CARRY suitcase
HANGING_LEG_RAISE leg
TOES_TO_BAR toes
CORE_GENERIC windshield vacuum lsit
LEG_RAISE_PARALLEL_BARS genoux
LYING_STRAIGHT_LEG_RAISE relevesbanc
HANGING_KNEE_RAISE genouxsusp
DECLINE_CRUNCH crunchdecl
CRUNCH crunch crunchbal toetouch
REVERSE_CRUNCH crunchinv
BICYCLE_CRUNCH bicycle
V_UP vups
SIDE_BEND obliquesbanc
CABLE_SIDE_BEND flexlatpou
DUMBBELL_SIDE_BEND flexlath
SIT_UP_GENERIC situp situplest
FLUTTER_KICKS ciseaux
HEEL_TAPS heeltouch
DRAGON_FLAG dragonflag
PLANK_HOLD planche plancherkc planchelest
PLANK_SHOULDER_TAP plancheext
PLANK_ON_SWISSBALL planchebal
SWISSBALL_STIR_POT stirpot
SWISS_BALL_JACKKNIFE pikesangles
SIDE_PLANK_HOLD gainlat
HOLLOW_ROCK hollow
DEADBUG deadbug
BIRD_DOG birddog
MOUNTAIN_CLIMBER mountain
AB_WHEEL_ROLLOUT roue
BEAR_CRAWL bearcrawl
PRESS_UP_POSITION_WALK_OUT inchworm
MEDICINE_BALL_SLAM slam
LATERAL_MEDICINE_BALL_SLAM rotmedball
BARBELL_WRIST_CURL wristcurl
BARBELL_BEHIND_THE_BACK_BICEP_WRIST_CURL wristder
SEATED_PALMS_UP_WRIST_CURL wristpou
DUMBBELL_WRIST_CURL wristh pronosup
DUMBBELL_REVERSE_WRIST_CURL reversewrist
BARBELL_REVERSE_CURL curlinvez
WRIST_ROLLER wristroller
FARMERS_CARRY farmer farmerkb farmertrap
OVERHEAD_CARRY rackcarry
DEAD_HANG hang hangserv
BAR_HOLDS platepinch gripper plategrip
ROWING_MACHINE rameur rameurfrac
SKI_ERG skierg
CARDIO_GENERIC velosalle tapisinc elliptique velofrac spinning bikeerg boxeombre sac kbcomplex
ASSAULT_BIKE airbike
RUNNING tapiscourse tapisfrac
STAIRMASTER stepper stairmaster
SLED_PUSH sledpush
SLED_PULL sledpull
JUMP_ROPE corde
JUMPING_JACKS jumpingjack
HIGH_KNEES highknees
BATTLE_ROPES battle
BURPEE burpees
WALL_BALL wallball
DEVIL_PRESS devilpress
TOTAL_BODY_GENERIC manmaker
WALL_CHEST_STRETCH etpecs
LAT_STRETCH etdos
CHILDS_POSE_LAT_STRETCH etenfant
CAT_COW etchat
CROSS_BODY_SHOULDER_STRETCH etepaule
WALL_SLIDE etmur
OVERHEAD_TRICEP_STRETCH ettriceps
WALL_BICEP_STRETCH etbiceps
KNEELING_HIP_FLEXOR_STRETCH etpsoas etcouch
STANDING_QUAD_STRETCH etquad
STANDING_HAMSTRING_STRETCH etischios
SEATED_HAMSTRING_STRETCH etpince
PIGEON_POSE etpigeon
LYING_PIRIFORMIS_STRETCH etfess
NINETY_NINETY_HIP_ROLLS et9090
QUADRUPED_ROCKING etgrenouille
TOES_AGAINST_WALL_CALF_STRETCH etmollet etcheville
WORLDS_GREATEST_STRETCH etworld
THORACIC_ROTATION etthorax
COBRA etcobra
STRETCH etdisloc etavbras etpapillon etsquat
WARM_UP_GENERIC rlquad rldos rlfess rlmollet`;
/* Deux gestes sans nom propre chez Strava : le plus proche. */
const NEAR = { CABLE_FLY_ONE: 'CABLE_CROSSOVER', INCLINE_CABLE_PRESS: 'INCLINE_CABLE_FLY' };
const TYPE = new Map(); for (const l of MAP.trim().split('\n')) { const [t, ...ids] = l.trim().split(/\s+/); for (const id of ids) TYPE.set(id, NEAR[t] || t); }
const BY = { Pecs: 'BENCH_PRESS_GENERIC', Dos: 'ROW_GENERIC', 'Épaules': 'SHOULDER_PRESS_GENERIC', Biceps: 'CURL_GENERIC', Triceps: 'TRICEPS_EXTENSION_GENERIC', Quadriceps: 'SQUAT_GENERIC', Ischios: 'LEG_CURL_GENERIC', Fessiers: 'HIP_RAISE_GENERIC', Mollets: 'CALF_RAISE_GENERIC', Abdos: 'CORE_GENERIC', 'Avant-bras': 'CARRY_GENERIC', Cardio: 'CARDIO_GENERIC', 'Mobilité': 'WARM_UP_GENERIC' };
const typeOf = id => TYPE.get(String(id)) || BY[C().metaOf?.(id)?.m] || 'TOTAL_BODY_GENERIC';
/* Une valeur en secondes ou en minutes n'est pas un nombre de répétitions. */
const unitOf = (id, n) => /\(s(econdes)?\b/.test(n || '') ? 1 : C().metaOf?.(id)?.m === 'Mobilité' ? 1 : C().metaOf?.(id)?.m === 'Cardio' ? 60 : 0;

const F = v => String(Math.round(v * 100) / 100).replace('.', ',');
function text(l) {
  const out = (l.ex || []).filter(e => (e.sets || []).some(s => s.t !== 'e')).map(e => { const u = unitOf(e.id, e.n), top = e.sets.filter(s => s.t !== 'e');
    return e.n.replace(/\s*\((secondes|s \/ côté)\)/, '') + ' : ' + top.map(s => u ? `${s.r || 0} ${u === 60 ? 'min' : 's'}` : num(s.kg) ? `${F(num(s.kg))} kg × ${s.r || 0}` : `${s.r || 0} reps`).join(', '); });
  const prs = l.prs?.length ? [`Record${l.prs.length > 1 ? 's' : ''} : ${l.prs.join(', ')}`] : [];
  return [...prs, ...out].join('\n').slice(0, 1800) + '\n\nBraize';
}
/* La séance au format de Strava. L'heure d'une série n'est donnée que si l'app l'a vraiment notée. */
function build(l) {
  const start = Math.floor(l.start / 1000), end = Math.max(start + 60, Math.floor((l.end || l.start) / 1000)), sets = [];
  for (const e of l.ex || []) for (const s of e.sets || []) {
    const u = unitOf(e.id, e.n), one = (kg, r, at) => { r = Math.round(num(r)); if (r <= 0) return;
      sets.push({ exercise_type: typeOf(e.id), ...(u ? { duration: r * u } : { repetitions: r }), ...(num(kg) > 0 ? { weight: Math.round(num(kg) * 100) / 100 } : {}), ...(at ? { start_time: new Date(at).toISOString().replace(/\.\d+Z$/, 'Z') } : {}) }); };
    one(s.kg, s.r, s.at >= l.start && s.at <= (l.end || Infinity) ? s.at : 0); for (const d of s.d || []) one(d.kg, d.r, 0);
  }
  return { version: '1.0', start_time: new Date(start * 1000).toISOString().replace('.000Z', 'Z'), utc_offset: -new Date(l.start).getTimezoneOffset() * 60, elapsed_time: end - start, sets };
}

const admin = () => { const cf = window.SYNC?.cfg?.() || {}; return !!(window.SYNC?.on?.() && cf.user?.admin); };
const strength = l => l && l.kind !== 'run' && l.kind !== 'bike' && !l.from && (l.ex || []).some(e => (e.sets || []).some(s => num(s.r) > 0));
const st = l => !admin() || !strength(l) ? { on: false } : { on: true, auto: !!S().set.stravaEnvoi, sent: !!l.strava, act: l.strava?.act ? String(l.strava.act) : '', err: l.stravaErr || '' };
const find = id => S().log.find(x => String(x.id) === String(id));
const busy = new Map();
/* Un envoi à la fois par séance ; le serveur refuse de l'envoyer deux fois. */
function send(l) {
  const k = String(l.id); if (busy.has(k)) return busy.get(k);
  const p = (async () => {
    try {
      const r = await window.SYNC.api('/strava/push', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ id: k, name: String(l.name || 'Musculation').slice(0, 100), description: text(l), data: build(l) }) }), j = await r.json().catch(() => ({}));
      const x = find(k); if (!x) return { on: false }; // séance supprimée ou relue du serveur pendant l'envoi
      if (r.ok && j.ok) { x.strava = { act: j.act || 0, at: Date.now() }; delete x.stravaErr; }
      else if (!j.wait) x.stravaErr = r.status === 404 && !j.error ? 'Le serveur de Braize doit d\'abord être mis à jour.' : j.error || 'Strava ne répond pas. Réessaie dans un moment.';
      if (j.auth) S().set.stravaEnvoi = false;
      C().save(); return { ...st(x), auth: !!j.auth, wait: !!j.wait };
    } catch (_) { const x = find(k); return { ...st(x || l), err: 'Pas de connexion. L\'envoi reprendra tout seul.' }; }
    finally { busy.delete(k); }
  })();
  busy.set(k, p); return p;
}
/* Séances des derniers jours restées en route (réseau coupé en salle). Une erreur de Strava n'est pas relancée sans fin. */
async function retry() {
  if (!admin() || !S().set.stravaEnvoi || navigator.onLine === false) return 0; let n = 0;
  const since = Math.max(+S().set.stravaDepuis || 0, Date.now() - 5 * 864e5);
  for (const l of S().log.filter(x => strength(x) && !x.hide && !x.strava && !x.stravaErr && (x.end || x.start) >= since).slice(-5)) if ((await send(l)).sent) n++;
  return n;
}
/* La séance vient d'être enregistrée : la montre a quelques secondes pour ajouter ses mesures. */
function saved(l) { if (admin() && S().set.stravaEnvoi && strength(l)) setTimeout(retry, 4000); }
/* L'autorisation se passe dans une fenêtre de l'iPhone : ici, on donne l'adresse, puis on lit la réponse du serveur. */
async function etat() {
  if (!admin()) return { connected: false, write: false };
  const j = await window.SYNC.get('/strava/status'), l = S().log.filter(x => strength(x) && x.start).sort((a, b) => b.start - a.start)[0];
  return { connected: !!j.connected, write: !!j.write, last: l ? { id: String(l.id), n: String(l.name || 'Musculation') } : null };
}
const fns = {
  stravalien: async a => { if (!admin()) throw new Error('Réservé à l\'administrateur.'); const j = await window.SYNC.post('/strava/link', { write: !!a.write }); if (!j.url) throw new Error('Le serveur Strava ne répond pas. Réessaie dans un moment.'); return { url: j.url }; },
  stravaetat: () => etat(),
  strava: a => { const l = find(a.id); return l ? st(l) : { on: false }; },
  stravasend: a => { const l = find(a.id); if (!l || !st(l).on) throw new Error('Séance introuvable.'); delete l.stravaErr; return l.strava ? st(l) : send(l); },
  stravaauto: a => { if (!admin()) throw new Error('Réservé à l\'administrateur.'); const s = S().set; s.stravaEnvoi = !!a.on; if (a.on) { s.stravaDepuis = Date.now(); for (const l of S().log) delete l.stravaErr; /* les refus d'avant l'accord n'ont plus de sens */ } C().save(); return { ok: true }; },
};
window.STRAVA = { call: (fn, a) => { if (!fns[fn]) throw new Error('Fonction inconnue'); return fns[fn](a || {}); }, writes: fn => fn === 'stravasend' || fn === 'stravaauto', build, text, typeOf, saved, retry, TYPE };
addEventListener('online', () => retry());
document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'visible') setTimeout(retry, 5000); });
})();
