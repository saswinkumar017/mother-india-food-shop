-- Mother India API: initial schema.
-- Money is integer paise. Timestamps are integer milliseconds since epoch.
-- Arrays and complex objects are stored as TEXT JSON.

CREATE TABLE IF NOT EXISTS identities (
  id         TEXT PRIMARY KEY,
  uid        TEXT NOT NULL UNIQUE,
  issuer     TEXT NOT NULL,
  subject    TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  UNIQUE (issuer, subject)
);

CREATE TABLE IF NOT EXISTS customers (
  uid                  TEXT PRIMARY KEY,
  name                 TEXT NOT NULL,
  phone                TEXT NOT NULL DEFAULT '',
  role                 TEXT NOT NULL DEFAULT 'regular' CHECK (role IN ('regular', 'admin')),
  is_active            INTEGER NOT NULL DEFAULT 0 CHECK (is_active IN (0, 1)),
  must_change_password INTEGER NOT NULL DEFAULT 0 CHECK (must_change_password IN (0, 1)),
  balance_paise        INTEGER NOT NULL DEFAULT 0,
  oldest_unpaid_at     INTEGER,
  created_at           INTEGER NOT NULL,
  updated_at           INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS categories (
  id         TEXT PRIMARY KEY,
  slug       TEXT NOT NULL UNIQUE,
  name       TEXT NOT NULL,
  name_ta    TEXT NOT NULL DEFAULT '',
  sort_order INTEGER NOT NULL DEFAULT 0,
  is_active  INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1))
);

CREATE TABLE IF NOT EXISTS products (
  id                TEXT PRIMARY KEY,
  slug              TEXT NOT NULL UNIQUE,
  name              TEXT NOT NULL,
  name_ta           TEXT NOT NULL DEFAULT '',
  description       TEXT NOT NULL DEFAULT '',
  description_ta    TEXT NOT NULL DEFAULT '',
  category_id       TEXT NOT NULL REFERENCES categories(id),
  price_paise       INTEGER NOT NULL CHECK (price_paise >= 0),
  regular_price_paise INTEGER,
  image_url         TEXT NOT NULL DEFAULT '',
  is_available      INTEGER NOT NULL DEFAULT 1 CHECK (is_available IN (0, 1)),
  sort_order        INTEGER NOT NULL DEFAULT 0,
  tags              TEXT NOT NULL DEFAULT '[]',
  is_featured       INTEGER NOT NULL DEFAULT 0 CHECK (is_featured IN (0, 1))
);

CREATE TABLE IF NOT EXISTS offers (
  id             TEXT PRIMARY KEY,
  title          TEXT NOT NULL,
  title_ta       TEXT NOT NULL DEFAULT '',
  description    TEXT NOT NULL DEFAULT '',
  audience       TEXT NOT NULL CHECK (audience IN ('public', 'regular')),
  kind           TEXT NOT NULL CHECK (kind IN ('percent', 'flat')),
  percent_bps    INTEGER,
  flat_off_paise INTEGER,
  product_ids    TEXT NOT NULL DEFAULT '[]',
  starts_at      INTEGER NOT NULL,
  ends_at        INTEGER NOT NULL,
  is_active      INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
  banner_image_url TEXT NOT NULL DEFAULT '',
  sort_order     INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS settings (
  id         TEXT PRIMARY KEY CHECK (id = 'shop'),
  payload    TEXT NOT NULL,
  version    INTEGER NOT NULL DEFAULT 1,
  updated_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS campaigns (
  id           TEXT PRIMARY KEY,
  name         TEXT NOT NULL,
  slug         TEXT NOT NULL UNIQUE,
  status       TEXT NOT NULL CHECK (status IN ('draft', 'published')),
  published_at INTEGER,
  published_by TEXT,
  starts_at    INTEGER NOT NULL,
  ends_at      INTEGER NOT NULL,
  theme        TEXT NOT NULL DEFAULT '{}',
  hero         TEXT NOT NULL DEFAULT '{}',
  sections     TEXT NOT NULL DEFAULT '[]',
  version      INTEGER NOT NULL DEFAULT 1,
  updated_at   INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS orders (
  id              TEXT PRIMARY KEY,
  user_id         TEXT NOT NULL REFERENCES customers(uid),
  customer_name   TEXT NOT NULL,
  customer_phone  TEXT NOT NULL DEFAULT '',
  total_paise     INTEGER NOT NULL CHECK (total_paise >= 0),
  status          TEXT NOT NULL CHECK (status IN ('placed', 'confirmed', 'ready', 'completed', 'cancelled', 'rejected')),
  pickup_at       INTEGER NOT NULL,
  note            TEXT NOT NULL DEFAULT '',
  ledger_entry_id TEXT,
  idempotency_key TEXT NOT NULL,
  created_at      INTEGER NOT NULL,
  updated_at      INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS order_items (
  id              INTEGER PRIMARY KEY AUTOINCREMENT,
  order_id        TEXT NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  product_id      TEXT NOT NULL,
  name            TEXT NOT NULL,
  price_paise     INTEGER NOT NULL CHECK (price_paise >= 0),
  qty             INTEGER NOT NULL CHECK (qty > 0),
  line_total_paise INTEGER NOT NULL CHECK (line_total_paise >= 0)
);

CREATE TABLE IF NOT EXISTS status_history (
  id        INTEGER PRIMARY KEY AUTOINCREMENT,
  order_id  TEXT NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  status    TEXT NOT NULL,
  at        INTEGER NOT NULL,
  actor_uid TEXT NOT NULL
);

-- Append-only: there is deliberately no update or delete route for ledger rows.
-- A charge is created exactly once, when an order is completed.
CREATE TABLE IF NOT EXISTS ledger (
  id                 TEXT PRIMARY KEY,
  user_id            TEXT NOT NULL REFERENCES customers(uid),
  type               TEXT NOT NULL CHECK (type IN ('charge', 'settlement', 'adjustment')),
  order_id           TEXT REFERENCES orders(id),
  charge_paise       INTEGER NOT NULL DEFAULT 0 CHECK (charge_paise >= 0),
  discount_paise     INTEGER NOT NULL DEFAULT 0 CHECK (discount_paise >= 0),
  paid_paise         INTEGER NOT NULL DEFAULT 0 CHECK (paid_paise >= 0),
  balance_after_paise INTEGER NOT NULL,
  method             TEXT CHECK (method IS NULL OR method IN ('cash', 'upi')),
  note               TEXT NOT NULL DEFAULT '',
  created_by         TEXT NOT NULL,
  created_by_device  TEXT,
  created_at         INTEGER NOT NULL,
  idempotency_key    TEXT
);

-- Corrections are new rows, never edits to an existing charge.
CREATE UNIQUE INDEX IF NOT EXISTS ledger_one_charge_per_order
  ON ledger(order_id) WHERE order_id IS NOT NULL AND type = 'charge';

CREATE TABLE IF NOT EXISTS audit (
  id         TEXT PRIMARY KEY,
  actor_uid  TEXT NOT NULL,
  actor_name TEXT NOT NULL,
  action     TEXT NOT NULL,
  entity     TEXT NOT NULL,
  entity_id  TEXT NOT NULL,
  summary    TEXT NOT NULL,
  device     TEXT NOT NULL,
  at         INTEGER NOT NULL
);

-- Replay is bound to actor + operation + key; the fingerprint detects a
-- changed payload. The index also lets us reject a key reused by another actor.
CREATE TABLE IF NOT EXISTS idempotency (
  id          TEXT PRIMARY KEY,
  actor_uid   TEXT NOT NULL,
  operation   TEXT NOT NULL,
  idem_key    TEXT NOT NULL,
  fingerprint TEXT NOT NULL,
  entity      TEXT NOT NULL,
  entity_id   TEXT NOT NULL,
  response    TEXT NOT NULL,
  created_at  INTEGER NOT NULL,
  UNIQUE (actor_uid, operation, idem_key)
);

CREATE INDEX IF NOT EXISTS idx_identities_issuer_subject ON identities(issuer, subject);
CREATE INDEX IF NOT EXISTS idx_customers_active_role ON customers(is_active, role);
CREATE INDEX IF NOT EXISTS idx_products_category ON products(category_id, sort_order);
CREATE INDEX IF NOT EXISTS idx_offers_audience_window ON offers(audience, is_active, starts_at, ends_at);
CREATE INDEX IF NOT EXISTS idx_campaigns_status ON campaigns(status);
CREATE INDEX IF NOT EXISTS idx_orders_user_created ON orders(user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_orders_status ON orders(status, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_order_items_order ON order_items(order_id);
CREATE INDEX IF NOT EXISTS idx_status_history_order ON status_history(order_id, id);
CREATE INDEX IF NOT EXISTS idx_ledger_user_created ON ledger(user_id, created_at, id);
CREATE INDEX IF NOT EXISTS idx_ledger_type ON ledger(type, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_ledger_idempotency ON ledger(idempotency_key);
CREATE INDEX IF NOT EXISTS idx_audit_entity ON audit(entity, entity_id, at DESC);
CREATE INDEX IF NOT EXISTS idx_audit_actor ON audit(actor_uid, at DESC);
CREATE INDEX IF NOT EXISTS idx_idempotency_operation_key ON idempotency(operation, idem_key);
