-- Allow the read-only-ish developer role used for internal management access.
-- SQLite cannot alter a CHECK constraint, so rebuild customers while keeping
-- foreign keys deferred and preserving all existing rows.
PRAGMA defer_foreign_keys = true;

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
