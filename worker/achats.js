/* Achats Premium : vérifie qu'un achat vient vraiment de l'App Store, sans rien demander à Apple.
   Apple signe chaque achat (JWS) et joint trois certificats : signature, intermédiaire, racine. On remonte la chaîne
   jusqu'à la racine « Apple Root CA - G3 », dont l'empreinte publique est écrite ici. Sans elle, n'importe qui pourrait se déclarer Premium. */
const ROOT = '63343abfb89a6a03ebb57e9b3f5fa7be7c4f5c756f3017b3a8c488c3653e9179'; // support.apple.com/fr-fr/149945
const OID = { leaf: '2a864886f7636406' + '0b01', inter: '2a864886f7636406' + '0201', ca: '551d13', p256: '2a8648ce3d030107', p384: '2b81040022', sha256: '2a8648ce3d040302', sha384: '2a8648ce3d040303' };
export const PREMIUM_IDS = ['com.nathfun.premium.mensuel', 'com.nathfun.premium.annuel'];

const hex = b => [...new Uint8Array(b)].map(x => x.toString(16).padStart(2, '0')).join('');
const bytes = s => { const b = String(s).replace(/-/g, '+').replace(/_/g, '/').replace(/=+$/, ''); return Uint8Array.from(atob(b + '='.repeat((4 - b.length % 4) % 4)), c => c.charCodeAt(0)); };
const no = m => { throw new Error(m); };

/* ---------- lecture d'un certificat (format DER) ---------- */
function node(b, at, end) {
  if (at + 2 > end) no('certificat tronqué');
  let n = b[at + 1], p = at + 2;
  if (n & 128) { const k = n & 127; if (!k || k > 3 || p + k > end) no('longueur illisible'); n = 0; for (let i = 0; i < k; i++) n = n * 256 + b[p++]; }
  if (p + n > end) no('certificat tronqué');
  return { tag: b[at], from: at, start: p, end: p + n, raw: () => b.slice(at, p + n), val: () => b.slice(p, p + n) };
}
function kids(b, n) { const out = []; for (let p = n.start; p < n.end;) { const c = node(b, p, n.end); out.push(c); p = c.end; } return out; }
function date(b, n) {
  const s = String.fromCharCode(...n.val()), long = n.tag === 0x18, m = s.match(long ? /^(\d{4})(\d\d)(\d\d)(\d\d)(\d\d)(\d\d)Z$/ : /^(\d\d)(\d\d)(\d\d)(\d\d)(\d\d)(\d\d)Z$/) || no('date illisible');
  return Date.UTC(long ? +m[1] : +m[1] + (+m[1] < 50 ? 2000 : 1900), m[2] - 1, +m[3], +m[4], +m[5], +m[6]);
}
export function readCert(b) {
  const [tbs, alg, sig] = kids(b, node(b, 0, b.length)), T = kids(b, tbs); if (T[0].tag !== 0xa0) no('version inattendue');
  const [, , , issuer, valid, subject, spki] = T, [from, to] = kids(b, valid).map(n => date(b, n)), curve = hex(kids(b, kids(b, spki)[0])[1].val()), ext = new Map();
  const X = T.find(n => n.tag === 0xa3); if (X) for (const e of kids(b, kids(b, X)[0])) { const k = kids(b, e); ext.set(hex(k[0].val()), k.at(-1).val()); }
  return { tbs: tbs.raw(), alg: hex(kids(b, alg)[0].val()), sig: sig.val().slice(1), issuer: hex(issuer.raw()), subject: hex(subject.raw()), from, to, ext,
    curve: curve === OID.p256 ? 'P-256' : curve === OID.p384 ? 'P-384' : no('clé inattendue'), spki: spki.raw() };
}
/* Signature DER (deux entiers) vers le format de WebCrypto (deux blocs de même taille). */
function flat(sig, size) {
  const [r, s] = kids(sig, node(sig, 0, sig.length)), out = new Uint8Array(size * 2);
  [r, s].forEach((n, i) => { let v = n.val(); while (v.length > size && v[0] === 0) v = v.slice(1); if (v.length > size) no('signature illisible'); out.set(v, size * (i + 1) - v.length); });
  return out;
}
const keyOf = c => crypto.subtle.importKey('spki', c.spki, { name: 'ECDSA', namedCurve: c.curve }, false, ['verify']);
async function signedBy(c, parent) {
  const hash = c.alg === OID.sha384 ? 'SHA-384' : c.alg === OID.sha256 ? 'SHA-256' : no('algorithme inattendu');
  return c.issuer === parent.subject && crypto.subtle.verify({ name: 'ECDSA', hash }, await keyOf(parent), flat(c.sig, parent.curve === 'P-384' ? 48 : 32), c.tbs);
}
const isCA = c => { const v = c.ext.get(OID.ca); return !!v && hex(v).startsWith('30') && hex(v).includes('0101ff'); };

/* Rend le contenu signé par Apple, ou lève une erreur. root ne change que dans les tests. */
export async function verifyJWS(jws, root = ROOT) {
  const P = String(jws || '').split('.'); if (P.length !== 3 || jws.length > 60000) no('format');
  const dec = x => JSON.parse(new TextDecoder().decode(bytes(x))), head = dec(P[0]), info = dec(P[1]);
  if (head.alg !== 'ES256' || !Array.isArray(head.x5c) || head.x5c.length !== 3) no('en-tête');
  const der = head.x5c.map(bytes), [leaf, inter, top] = der.map(readCert);
  if (hex(await crypto.subtle.digest('SHA-256', der[2])) !== root) no('racine inconnue');
  if (!leaf.ext.has(OID.leaf) || !inter.ext.has(OID.inter) || !isCA(inter) || leaf.curve !== 'P-256') no('certificat d\'un autre usage');
  if (!await signedBy(inter, top) || !await signedBy(leaf, inter)) no('chaîne rompue');
  if (!await crypto.subtle.verify({ name: 'ECDSA', hash: 'SHA-256' }, await keyOf(leaf), bytes(P[2]), new TextEncoder().encode(P[0] + '.' + P[1]))) no('signature');
  const at = +info.signedDate; if (!(at > 0) || at > Date.now() + 3600e3 || [leaf, inter, top].some(c => at < c.from || at > c.to)) no('date'); // un achat ancien reste valable après le certificat
  return info;
}

/* ---------- achats ---------- */
/* Production, et Sandbox : l'équipe d'Apple qui valide l'app et les testeurs TestFlight achètent en Sandbox, sur ce même serveur. */
const fits = (x, apps) => apps.includes(x.bundleId) && ['Production', 'Sandbox'].includes(x.environment);
/* Le serveur de test accepte aussi les achats simulés par Xcode, qu'Apple ne signe pas. */
export async function readPurchase(jws, { apps, dev, root }) {
  try {
    if (dev) { const t = JSON.parse(new TextDecoder().decode(bytes(String(jws).split('.')[1]))); if (t.environment === 'Xcode') return PREMIUM_IDS.includes(t.productId) ? { ...t, simulated: true } : null; }
    const t = await verifyJWS(jws, root); return fits(t, apps) && PREMIUM_IDS.includes(t.productId) && t.originalTransactionId ? t : null;
  } catch (_) { return null; }
}
/* Message envoyé par Apple au serveur : renouvellement, remboursement, paiement refusé… */
export async function readNotice(signed, { apps, root }) {
  try {
    const n = await verifyJWS(signed, root), d = n.data; if (!d || !d.signedTransactionInfo) return n.notificationType ? { none: true } : null; // TEST, par exemple
    const t = await verifyJWS(d.signedTransactionInfo, root), r = d.signedRenewalInfo ? await verifyJWS(d.signedRenewalInfo, root) : {};
    if (!fits(t, apps) || !t.originalTransactionId) return null;
    return PREMIUM_IDS.includes(t.productId) ? { t: { ...t, signedDate: Math.max(+t.signedDate, +n.signedDate) }, grace: +r.gracePeriodExpiresDate || 0 } : { none: true };
  } catch (_) { return null; }
}
/* Suivi d'un abonnement, clé tx:<numéro Apple> : { u, product, until, at, off }.
   Un abonnement ne sert qu'à un compte à la fois : le dernier qui le présente. off retient un remboursement : un vieux reçu ne peut pas le contourner.
   Rend { until, product, prev } (prev : l'ancien compte, à qui le retirer), ou null si l'abonnement n'est plus valable. */
export async function track(env, t, u, grace = 0) {
  const k = 'tx:' + t.originalTransactionId, old = (await env.KV.get(k, 'json')) || {}, at = +t.signedDate || 0, x = { ...old }, put = () => env.KV.put(k, JSON.stringify(x));
  /* Un remboursement d'une ancienne période ne coupe pas celle qui court. */
  if (t.revocationDate) { if (at >= (old.at || 0) && (+t.expiresDate || 0) >= (old.until || 0)) { x.off = x.at = at; x.until = 0; await put(); } }
  else if (!(old.off && at <= old.off)) {
    x.until = Math.max(old.until || 0, +t.expiresDate || 0, grace); if (at >= (old.at || 0)) { x.product = t.productId; x.at = at; } delete x.off;
    if (u && x.until > Date.now()) x.u = u;
    if (JSON.stringify(x) !== JSON.stringify(old)) await put();
  }
  return { u: x.u || '', prev: old.u && old.u !== x.u ? old.u : '', premium: x.until > Date.now() ? { product: x.product, until: x.until, tx: String(t.originalTransactionId) } : null };
}
