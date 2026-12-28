-- Comptes de l'app (Cloudflare D1). Appliqué à chaque déploiement : ne doit jamais rien effacer.
CREATE TABLE IF NOT EXISTS accounts (
  u TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  email TEXT UNIQUE,
  google TEXT UNIQUE,
  apple TEXT UNIQUE,
  created INTEGER NOT NULL DEFAULT 0,
  data TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS accounts_created ON accounts (created DESC, u);
CREATE TABLE IF NOT EXISTS meta (k TEXT PRIMARY KEY, v TEXT NOT NULL);
-- Amitiés et notifications (worker/live.js) : toujours à jour, contrairement à KV.
CREATE TABLE IF NOT EXISTS live (k TEXT PRIMARY KEY, v TEXT NOT NULL);
-- Séances, sessions, liens à usage unique et liste des photos (worker/store.js). Sans rowid : une écriture compte pour une ligne, pas deux.
CREATE TABLE IF NOT EXISTS states (
  u TEXT NOT NULL,
  part INTEGER NOT NULL,
  rev INTEGER NOT NULL,
  at INTEGER NOT NULL,
  tok TEXT NOT NULL,
  kv INTEGER NOT NULL DEFAULT 0,
  data TEXT NOT NULL,
  PRIMARY KEY (u, part)
) WITHOUT ROWID;
CREATE TABLE IF NOT EXISTS cles (k TEXT PRIMARY KEY, v TEXT NOT NULL, exp INTEGER NOT NULL) WITHOUT ROWID;
CREATE TABLE IF NOT EXISTS photos (u TEXT NOT NULL, uid TEXT NOT NULL, meta TEXT NOT NULL DEFAULT '{}', PRIMARY KEY (u, uid)) WITHOUT ROWID;
