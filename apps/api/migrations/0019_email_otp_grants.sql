-- Server-side email OTP grants. Password sign-in JWTs are not trusted for
-- account access until the email code has been verified for that auth_time.
CREATE TABLE IF NOT EXISTS email_otp_grants (
  id           TEXT PRIMARY KEY,
  uid          TEXT NOT NULL,
  email        TEXT NOT NULL,
  token_hash   TEXT NOT NULL,
  auth_time_ms INTEGER NOT NULL DEFAULT 0,
  expires_at   INTEGER NOT NULL,
  created_at   INTEGER NOT NULL,
  revoked_at   INTEGER
);

CREATE INDEX IF NOT EXISTS idx_email_otp_grants_uid_email
  ON email_otp_grants (uid, email, created_at DESC);

CREATE UNIQUE INDEX IF NOT EXISTS idx_email_otp_grants_token_hash
  ON email_otp_grants (token_hash);
