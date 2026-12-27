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
