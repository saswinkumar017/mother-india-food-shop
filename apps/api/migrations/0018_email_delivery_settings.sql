-- Developer-managed Gmail SMTP sender for login OTP emails.
-- The App Password is stored encrypted (AES-GCM) and never returned by the API.
CREATE TABLE IF NOT EXISTS email_delivery_settings (
  id              TEXT PRIMARY KEY CHECK (id = 'smtp'),
  username        TEXT NOT NULL,
  password_cipher TEXT NOT NULL,
  password_iv     TEXT NOT NULL,
  updated_by      TEXT NOT NULL,
  updated_at      INTEGER NOT NULL
);
