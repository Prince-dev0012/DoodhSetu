-- =============================================================================
-- DoodhSetu — Local SQLite Schema (On-Device Cache + Offline Outbox)
-- Mirrors Supabase Postgres tables for instant offline reads/writes.
-- Always holds today + previous day + recent history.
-- =============================================================================

PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS products (
  id          TEXT PRIMARY KEY,
  name        TEXT NOT NULL,
  brand       TEXT NOT NULL DEFAULT '',
  unit_type   TEXT NOT NULL CHECK (unit_type IN ('litre', 'kg', 'piece', 'crate')),
  active      INTEGER NOT NULL DEFAULT 1,
  sort_order  INTEGER NOT NULL DEFAULT 0,
  updated_at  TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_products_sort_order
  ON products (sort_order, name);

CREATE TABLE IF NOT EXISTS customers (
  id          TEXT PRIMARY KEY,
  name        TEXT NOT NULL,
  phone       TEXT,
  type        TEXT NOT NULL CHECK (type IN ('hotel', 'dairy', 'shop', 'other')),
  active      INTEGER NOT NULL DEFAULT 1,
  updated_at  TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_customers_name
  ON customers (name);

CREATE TABLE IF NOT EXISTS daily_order_entries (
  id                TEXT PRIMARY KEY,
  date              TEXT NOT NULL, -- YYYY-MM-DD (IST)
  customer_id       TEXT NOT NULL,
  product_id        TEXT NOT NULL,
  quantity          REAL NOT NULL CHECK (quantity >= 0),
  unit_type         TEXT NOT NULL CHECK (unit_type IN ('litre', 'kg', 'piece', 'crate')),
  delivered         INTEGER NOT NULL DEFAULT 0,
  correction_of_id  TEXT,
  device_id         TEXT NOT NULL,
  created_at        TEXT NOT NULL,
  updated_at        TEXT NOT NULL,
  FOREIGN KEY (customer_id) REFERENCES customers(id),
  FOREIGN KEY (product_id) REFERENCES products(id),
  FOREIGN KEY (correction_of_id) REFERENCES daily_order_entries(id)
);

-- Mirrors Supabase: at most one original row per (date, customer_id, product_id).
CREATE UNIQUE INDEX IF NOT EXISTS uq_daily_order_original
  ON daily_order_entries (date, customer_id, product_id)
  WHERE correction_of_id IS NULL;

CREATE INDEX IF NOT EXISTS idx_daily_order_date
  ON daily_order_entries (date);
CREATE INDEX IF NOT EXISTS idx_daily_order_customer_date
  ON daily_order_entries (customer_id, date);

CREATE TABLE IF NOT EXISTS payments (
  id            TEXT PRIMARY KEY,
  customer_id   TEXT NOT NULL,
  date          TEXT NOT NULL, -- YYYY-MM-DD (IST)
  amount        REAL NOT NULL CHECK (amount > 0),
  note          TEXT,
  payment_type  TEXT NOT NULL CHECK (payment_type IN ('per_delivery', 'lump_sum')),
  created_at    TEXT NOT NULL,
  updated_at    TEXT NOT NULL,
  FOREIGN KEY (customer_id) REFERENCES customers(id)
);

CREATE INDEX IF NOT EXISTS idx_payments_customer_date
  ON payments (customer_id, date DESC);

CREATE TABLE IF NOT EXISTS returns_breakage (
  id                TEXT PRIMARY KEY,
  date              TEXT NOT NULL, -- YYYY-MM-DD (IST)
  product_id        TEXT NOT NULL,
  customer_id       TEXT,
  quantity          REAL NOT NULL CHECK (quantity > 0),
  reason            TEXT NOT NULL DEFAULT '',
  correction_of_id  TEXT,
  created_at        TEXT NOT NULL,
  updated_at        TEXT NOT NULL,
  FOREIGN KEY (product_id) REFERENCES products(id),
  FOREIGN KEY (customer_id) REFERENCES customers(id),
  FOREIGN KEY (correction_of_id) REFERENCES returns_breakage(id)
);

CREATE INDEX IF NOT EXISTS idx_returns_date
  ON returns_breakage (date DESC);

-- -----------------------------------------------------------------------------
-- Offline Sync Outbox Queue
-- Every local write appends a row here; pushed to Supabase on reconnect.
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS sync_outbox (
  seq          INTEGER PRIMARY KEY AUTOINCREMENT,
  table_name   TEXT NOT NULL,
  record_id    TEXT NOT NULL,
  operation    TEXT NOT NULL CHECK (operation IN ('INSERT', 'UPDATE', 'DELETE')),
  payload_json TEXT NOT NULL,
  created_at   TEXT NOT NULL,
  attempts     INTEGER NOT NULL DEFAULT 0,
  last_error   TEXT,
  synced_at    TEXT
);

CREATE INDEX IF NOT EXISTS idx_sync_outbox_pending
  ON sync_outbox (synced_at, seq)
  WHERE synced_at IS NULL;

-- -----------------------------------------------------------------------------
-- Sync Metadata (last pull timestamp, device id, backup status cache)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS sync_meta (
  key    TEXT PRIMARY KEY,
  value  TEXT NOT NULL
);
