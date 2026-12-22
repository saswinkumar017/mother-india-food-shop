-- Chat-message push notifications.
--
-- Chat is a private relay, not a broadcast: a new message queues one outbox
-- row keyed by its immutable message id, so a replayed send or a retried
-- insert never produces a duplicate push. Delivery outcomes live in their own
-- tables so chat pushes never appear in the admin broadcast notification
-- history or the customer notification center.
CREATE TABLE IF NOT EXISTS chat_push_outbox (
  id            TEXT PRIMARY KEY,
  message_id    TEXT NOT NULL UNIQUE REFERENCES chat_messages(id) ON DELETE CASCADE,
  customer_uid  TEXT NOT NULL,
  sender_role   TEXT NOT NULL CHECK (sender_role IN ('customer', 'admin')),
  title         TEXT NOT NULL,
  body          TEXT NOT NULL,
  link_payload  TEXT NOT NULL,
  status        TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'done')),
  attempts      INTEGER NOT NULL DEFAULT 0,
  available_at  INTEGER NOT NULL,
  last_error    TEXT,
  created_at    INTEGER NOT NULL,
  processed_at  INTEGER
);

CREATE INDEX IF NOT EXISTS idx_chat_push_outbox_pending
  ON chat_push_outbox(status, available_at, created_at);

CREATE TABLE IF NOT EXISTS chat_push_deliveries (
  id              TEXT PRIMARY KEY,
  outbox_id       TEXT NOT NULL REFERENCES chat_push_outbox(id) ON DELETE CASCADE,
  user_id         TEXT NOT NULL,
  device_token_id TEXT NOT NULL,
  device_id       TEXT NOT NULL,
  platform        TEXT NOT NULL,
  status          TEXT NOT NULL CHECK (status IN ('delivered', 'failed', 'skipped')),
  error_code      TEXT,
  attempted_at    INTEGER NOT NULL,
  UNIQUE (outbox_id, device_token_id)
);

CREATE INDEX IF NOT EXISTS idx_chat_push_deliveries_outbox
  ON chat_push_deliveries(outbox_id, status);
