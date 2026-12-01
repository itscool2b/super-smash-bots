-- Anonymous visit analytics for supersmashbots.com. No raw IPs are stored:
-- visitors are a hash of (IP + User-Agent + a random salt that rotates daily and is then deleted).
CREATE TABLE IF NOT EXISTS pageviews (
  id INTEGER PRIMARY KEY,
  ts INTEGER NOT NULL,          -- unix seconds
  day TEXT NOT NULL,            -- YYYY-MM-DD in America/New_York
  vid TEXT NOT NULL,            -- daily-salted visitor hash
  path TEXT,
  referrer TEXT,                -- referring host only, NULL = direct
  country TEXT,
  device TEXT
);
CREATE INDEX IF NOT EXISTS pageviews_day ON pageviews(day);

CREATE TABLE IF NOT EXISTS sessions (
  sid TEXT PRIMARY KEY,         -- random per-tab id from the page heartbeat
  vid TEXT NOT NULL,
  day TEXT NOT NULL,
  started INTEGER NOT NULL,
  last_seen INTEGER NOT NULL,
  country TEXT,
  device TEXT,
  referrer TEXT,
  game_started INTEGER NOT NULL DEFAULT 0,
  matches INTEGER NOT NULL DEFAULT 0,
  matches_done INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS sessions_last_seen ON sessions(last_seen);
CREATE INDEX IF NOT EXISTS sessions_day ON sessions(day);
CREATE INDEX IF NOT EXISTS sessions_started ON sessions(started);

CREATE TABLE IF NOT EXISTS salts (day TEXT PRIMARY KEY, salt TEXT NOT NULL);

CREATE TABLE IF NOT EXISTS counters (k TEXT PRIMARY KEY, n INTEGER NOT NULL DEFAULT 0);

CREATE TABLE IF NOT EXISTS login_fail (ipkey TEXT NOT NULL, ts INTEGER NOT NULL);
CREATE INDEX IF NOT EXISTS login_fail_ip ON login_fail(ipkey, ts);
