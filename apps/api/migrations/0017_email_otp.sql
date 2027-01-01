-- Email one-time codes for password sign-in second factor.
CREATE TABLE IF NOT EXISTS email_otps (
  id          TEXT PRIMARY KEY,
  uid         TEXT NOT NULL,
  email       TEXT NOT NULL,
  code_hash   TEXT NOT NULL,
  salt        TEXT NOT NULL,
  attempts    INTEGER NOT NULL DEFAULT 0,
  expires_at  INTEGER NOT NULL,
  consumed_at INTEGER,
  created_at  INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_email_otps_uid_email_created
  ON email_otps (uid, email, created_at DESC);
