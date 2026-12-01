-- Admin password hash (set via one-time /admin/setup) and setup-token used flag.
-- Login prefers password_hash here, then falls back to the ADMIN_PASSWORD_HASH secret.
CREATE TABLE IF NOT EXISTS admin_config (
  k TEXT PRIMARY KEY,
  v TEXT NOT NULL
);
