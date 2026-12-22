-- Private customer <-> shop chat.
--
-- The server is a temporary delivery relay, not the permanent archive: each
-- device keeps its own durable local history and acknowledges messages after
-- saving them. A message is pruned once both sides have acknowledged it and
-- CHAT_RETENTION_DAYS have passed since the later acknowledgement.
--
-- A conversation is keyed by the customer's immutable D1 uid, so either side
-- reopening the thread always lands on the same conversation.
CREATE TABLE IF NOT EXISTS chat_conversations (
  customer_uid         TEXT PRIMARY KEY REFERENCES customers(uid),
  created_at           INTEGER NOT NULL,
  updated_at           INTEGER NOT NULL,
  last_message_at      INTEGER,
  last_message_preview TEXT NOT NULL DEFAULT ''
);

CREATE TABLE IF NOT EXISTS chat_messages (
  id               TEXT PRIMARY KEY,
  customer_uid     TEXT NOT NULL REFERENCES customers(uid),
  sender_uid       TEXT NOT NULL,
  sender_role      TEXT NOT NULL CHECK (sender_role IN ('customer', 'admin')),
  body             TEXT NOT NULL,
  created_at       INTEGER NOT NULL,
  customer_read_at INTEGER,
  admin_read_at    INTEGER,
  customer_ack_at  INTEGER,
  admin_ack_at     INTEGER
);

CREATE INDEX IF NOT EXISTS idx_chat_messages_thread
  ON chat_messages(customer_uid, created_at, id);

CREATE INDEX IF NOT EXISTS idx_chat_messages_unread_customer
  ON chat_messages(customer_uid, sender_role, customer_read_at);

CREATE INDEX IF NOT EXISTS idx_chat_messages_unread_admin
  ON chat_messages(customer_uid, sender_role, admin_read_at);
