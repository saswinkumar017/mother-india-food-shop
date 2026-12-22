-- In-app notification center and FCM device tokens.
-- Notifications are stored before any push is attempted; delivery outcomes are
-- recorded per device so a failed push never loses the stored notification.
-- Timestamps are integer milliseconds since epoch.

CREATE TABLE IF NOT EXISTS notifications (
  id           TEXT PRIMARY KEY,
  title        TEXT NOT NULL,
  body         TEXT NOT NULL,
  kind         TEXT NOT NULL CHECK (kind IN ('announcement', 'offer', 'festival')),
  audience     TEXT NOT NULL CHECK (audience IN ('all', 'customer')),
  target_uid   TEXT REFERENCES customers(uid),
  link_payload TEXT,
  created_by   TEXT NOT NULL,
  created_at   INTEGER NOT NULL,
  CHECK ((audience = 'all' AND target_uid IS NULL) OR (audience = 'customer' AND target_uid IS NOT NULL))
);

CREATE INDEX IF NOT EXISTS idx_notifications_feed ON notifications(created_at DESC, id DESC);
CREATE INDEX IF NOT EXISTS idx_notifications_target ON notifications(target_uid, created_at DESC, id DESC);
CREATE INDEX IF NOT EXISTS idx_notifications_creator ON notifications(created_by, created_at DESC);

-- One row per customer per notification once opened. Absence means unread.
CREATE TABLE IF NOT EXISTS notification_reads (
  notification_id TEXT NOT NULL REFERENCES notifications(id) ON DELETE CASCADE,
  user_id         TEXT NOT NULL REFERENCES customers(uid),
  read_at         INTEGER NOT NULL,
  PRIMARY KEY (notification_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_notification_reads_user ON notification_reads(user_id, notification_id);

-- One row per customer install/device. Tokens are never returned by the API.
-- status = 'stale' means FCM rejected the token and future sends skip it.
CREATE TABLE IF NOT EXISTS device_tokens (
  id           TEXT PRIMARY KEY,
  user_id      TEXT NOT NULL REFERENCES customers(uid),
  device_id    TEXT NOT NULL,
  token        TEXT NOT NULL,
  platform     TEXT NOT NULL CHECK (platform IN ('android', 'ios')),
  status       TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'stale')),
  stale_at     INTEGER,
  last_error   TEXT,
  last_seen_at INTEGER NOT NULL,
  created_at   INTEGER NOT NULL,
  UNIQUE (user_id, device_id),
  UNIQUE (token)
);

CREATE INDEX IF NOT EXISTS idx_device_tokens_user ON device_tokens(user_id, status);

-- Per-device push outcome for a stored notification. device_token_id is a
-- historical reference (no foreign key) so unregistering a device never erases
-- delivery history.
CREATE TABLE IF NOT EXISTS notification_deliveries (
  id              TEXT PRIMARY KEY,
  notification_id TEXT NOT NULL REFERENCES notifications(id) ON DELETE CASCADE,
  device_token_id TEXT NOT NULL,
  device_id       TEXT NOT NULL,
  platform        TEXT NOT NULL,
  status          TEXT NOT NULL CHECK (status IN ('delivered', 'failed', 'skipped')),
  error_code      TEXT,
  attempted_at    INTEGER NOT NULL,
  UNIQUE (notification_id, device_token_id)
);

CREATE INDEX IF NOT EXISTS idx_notification_deliveries_notification
  ON notification_deliveries(notification_id, status);
