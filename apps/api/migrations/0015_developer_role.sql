-- Allow the developer role used for internal management access.
-- SQLite cannot alter a CHECK constraint, so rebuild customers. D1 enforces
-- foreign keys even with defer_foreign_keys, and DROP TABLE cannot leave rows
-- referencing the dropped parent, so referencing rows are held in temporary
-- backup tables inside this same transaction and restored after the rebuild.
PRAGMA defer_foreign_keys = true;

CREATE TABLE _m0015_chat_conversations AS SELECT * FROM chat_conversations;
CREATE TABLE _m0015_chat_messages AS SELECT * FROM chat_messages;
CREATE TABLE _m0015_chat_push_outbox AS SELECT * FROM chat_push_outbox;
CREATE TABLE _m0015_chat_push_deliveries AS SELECT * FROM chat_push_deliveries;
CREATE TABLE _m0015_device_tokens AS SELECT * FROM device_tokens;
CREATE TABLE _m0015_notifications AS SELECT * FROM notifications;
CREATE TABLE _m0015_notification_reads AS SELECT * FROM notification_reads;
CREATE TABLE _m0015_notification_deliveries AS SELECT * FROM notification_deliveries;
CREATE TABLE _m0015_orders AS SELECT * FROM orders;
CREATE TABLE _m0015_order_items AS SELECT * FROM order_items;
CREATE TABLE _m0015_status_history AS SELECT * FROM status_history;

DELETE FROM chat_push_deliveries;
DELETE FROM chat_push_outbox;
DELETE FROM chat_messages;
DELETE FROM notification_deliveries;
DELETE FROM notification_reads;
DELETE FROM notifications;
DELETE FROM status_history;
DELETE FROM order_items;
DELETE FROM orders;
DELETE FROM chat_conversations;
DELETE FROM device_tokens;

CREATE TABLE customers_new (
  uid                  TEXT PRIMARY KEY,
  name                 TEXT NOT NULL,
  phone                TEXT NOT NULL DEFAULT '',
  role                 TEXT NOT NULL DEFAULT 'regular' CHECK (role IN ('regular', 'admin', 'developer')),
  is_active            INTEGER NOT NULL DEFAULT 0 CHECK (is_active IN (0, 1)),
  must_change_password INTEGER NOT NULL DEFAULT 0 CHECK (must_change_password IN (0, 1)),
  created_at           INTEGER NOT NULL,
  updated_at           INTEGER NOT NULL
);

INSERT INTO customers_new (uid, name, phone, role, is_active, must_change_password, created_at, updated_at)
SELECT uid, name, phone, role, is_active, must_change_password, created_at, updated_at FROM customers;

DROP TABLE customers;
ALTER TABLE customers_new RENAME TO customers;
CREATE INDEX IF NOT EXISTS idx_customers_active_role ON customers(is_active, role);

INSERT INTO device_tokens SELECT * FROM _m0015_device_tokens;
INSERT INTO chat_conversations SELECT * FROM _m0015_chat_conversations;
INSERT INTO notifications SELECT * FROM _m0015_notifications;
INSERT INTO notification_reads SELECT * FROM _m0015_notification_reads;
INSERT INTO notification_deliveries SELECT * FROM _m0015_notification_deliveries;
INSERT INTO orders SELECT * FROM _m0015_orders;
INSERT INTO order_items SELECT * FROM _m0015_order_items;
INSERT INTO status_history SELECT * FROM _m0015_status_history;
INSERT INTO chat_messages SELECT * FROM _m0015_chat_messages;
INSERT INTO chat_push_outbox SELECT * FROM _m0015_chat_push_outbox;
INSERT INTO chat_push_deliveries SELECT * FROM _m0015_chat_push_deliveries;

DROP TABLE _m0015_chat_conversations;
DROP TABLE _m0015_chat_messages;
DROP TABLE _m0015_chat_push_outbox;
DROP TABLE _m0015_chat_push_deliveries;
DROP TABLE _m0015_device_tokens;
DROP TABLE _m0015_notifications;
DROP TABLE _m0015_notification_reads;
DROP TABLE _m0015_notification_deliveries;
DROP TABLE _m0015_orders;
DROP TABLE _m0015_order_items;
DROP TABLE _m0015_status_history;
