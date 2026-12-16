---
title: Backend SQL, Tests & GitHub Actions
tags:
  - doodhsetu
  - codebase
  - sql
  - supabase
  - tests
  - github-actions
---

# Backend SQL, Tests & GitHub Actions

Back to [[00 - Codebase Index|Codebase Index]] | [[00 - Index|Knowledge Base Home]]

> [!abstract] Overview
> Supabase Postgres schema, SQLite schema, pubspec dependencies, widget tests, nightly Google Drive backup, and offline demo APK release workflow.

## Files
- `supabase/schema.sql`
- `docs/sqlite_schema.sql`
- `pubspec.yaml`
- `test/widget_test.dart`
- `.github/workflows/nightly-backup.yml`
- `.github/workflows/build-demo-release.yml`

---
## supabase/schema.sql
```sql
-- =============================================================================
-- DoodhSetu — Supabase / Postgres Schema
-- Single-user, single-device wholesale dairy ledger.
-- NO Supabase Auth, NO users table, NO tenant_id, NO bills/statements table.
-- Access control: fixed `x-app-secret` HTTP header checked via RLS against
-- Postgres custom setting `app.settings.shared_secret`.
-- =============================================================================

create extension if not exists pgcrypto;

-- -----------------------------------------------------------------------------
-- 1. Shared-secret configuration & RLS helper
-- -----------------------------------------------------------------------------
-- Hosted Supabase restricts `ALTER DATABASE postgres SET app.settings.*`
-- (ERROR 42501). Instead, we store the shared secret in a private schema
-- `app_private` that PostgREST does NOT expose, and read it only through a
-- `SECURITY DEFINER` helper function.
--
-- Run this once in the Supabase SQL Editor with your real secret (NEVER commit):
--   INSERT INTO app_private.config (key, value)
--   VALUES ('shared_secret', '<your-long-random-secret>')
--   ON CONFLICT (key) DO UPDATE SET value = excluded.value;

create schema if not exists app_private;

revoke all on schema app_private from public, anon, authenticated;

create table if not exists app_private.config (
  key    text primary key,
  value  text not null
);

alter table app_private.config enable row level security;
revoke all on table app_private.config from public, anon, authenticated;

create or replace function public.is_authorized_request()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from app_private.config c
    where c.key = 'shared_secret'
      and nullif(c.value, '') is not null
      and coalesce(
        nullif(current_setting('request.headers', true), '')::json->>'x-app-secret',
        ''
      ) = c.value
  );
$$;

-- Helper returning today's date in IST (Asia/Kolkata).
create or replace function public.today_ist()
returns date
language sql
stable
as $$
  select (now() at time zone 'Asia/Kolkata')::date;
$$;

-- Generic updated_at trigger function (for pull-sync).
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- -----------------------------------------------------------------------------
-- 2. Tables
-- -----------------------------------------------------------------------------

create table if not exists public.products (
  id          uuid primary key default gen_random_uuid(),
  name        text not null,
  brand       text not null default '',
  unit_type   text not null check (unit_type in ('litre', 'kg', 'piece', 'crate')),
  active      boolean not null default true,
  sort_order  integer not null default 0,
  updated_at  timestamptz not null default now()
);

create index if not exists idx_products_sort_order
  on public.products (sort_order, name);
create index if not exists idx_products_updated_at
  on public.products (updated_at);

create table if not exists public.customers (
  id          uuid primary key default gen_random_uuid(),
  name        text not null,
  phone       text,
  type        text not null check (type in ('hotel', 'dairy', 'shop', 'other')),
  active      boolean not null default true,
  updated_at  timestamptz not null default now()
);

create index if not exists idx_customers_name
  on public.customers (name);
create index if not exists idx_customers_updated_at
  on public.customers (updated_at);

create table if not exists public.daily_order_entries (
  id                uuid primary key default gen_random_uuid(),
  date              date not null,
  customer_id       uuid not null references public.customers(id) on delete restrict,
  product_id        uuid not null references public.products(id) on delete restrict,
  quantity          numeric(10, 2) not null check (quantity >= 0),
  unit_type         text not null check (unit_type in ('litre', 'kg', 'piece', 'crate')),
  delivered         boolean not null default false,
  correction_of_id  uuid references public.daily_order_entries(id) on delete restrict,
  device_id         text not null,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now()
);

-- At most one ORIGINAL row per (date, customer_id, product_id).
-- Multiple append-only correction rows (correction_of_id IS NOT NULL) are allowed.
create unique index if not exists uq_daily_order_original
  on public.daily_order_entries (date, customer_id, product_id)
  where correction_of_id is null;

create index if not exists idx_daily_order_date
  on public.daily_order_entries (date);
create index if not exists idx_daily_order_customer_date
  on public.daily_order_entries (customer_id, date);
create index if not exists idx_daily_order_updated_at
  on public.daily_order_entries (updated_at);
create index if not exists idx_daily_order_correction_of
  on public.daily_order_entries (correction_of_id)
  where correction_of_id is not null;

create table if not exists public.payments (
  id            uuid primary key default gen_random_uuid(),
  customer_id   uuid not null references public.customers(id) on delete restrict,
  date          date not null,
  amount        numeric(12, 2) not null check (amount > 0),
  note          text,
  payment_type  text not null check (payment_type in ('per_delivery', 'lump_sum')),
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

create index if not exists idx_payments_customer_date
  on public.payments (customer_id, date desc);
create index if not exists idx_payments_updated_at
  on public.payments (updated_at);

create table if not exists public.returns_breakage (
  id                uuid primary key default gen_random_uuid(),
  date              date not null,
  product_id        uuid not null references public.products(id) on delete restrict,
  customer_id       uuid references public.customers(id) on delete restrict,
  quantity          numeric(10, 2) not null check (quantity > 0),
  reason            text not null default '',
  correction_of_id  uuid references public.returns_breakage(id) on delete restrict,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now()
);

create index if not exists idx_returns_date
  on public.returns_breakage (date desc);
create index if not exists idx_returns_updated_at
  on public.returns_breakage (updated_at);

create table if not exists public.app_kv (
  key         text primary key,
  value       text not null,
  updated_at  timestamptz not null default now()
);

create index if not exists idx_app_kv_updated_at
  on public.app_kv (updated_at);

-- -----------------------------------------------------------------------------
-- 3. updated_at triggers (used by pull-sync)
-- -----------------------------------------------------------------------------
drop trigger if exists trg_products_updated_at on public.products;
create trigger trg_products_updated_at
  before update on public.products
  for each row execute function public.set_updated_at();

drop trigger if exists trg_customers_updated_at on public.customers;
create trigger trg_customers_updated_at
  before update on public.customers
  for each row execute function public.set_updated_at();

drop trigger if exists trg_daily_order_updated_at on public.daily_order_entries;
create trigger trg_daily_order_updated_at
  before update on public.daily_order_entries
  for each row execute function public.set_updated_at();

drop trigger if exists trg_payments_updated_at on public.payments;
create trigger trg_payments_updated_at
  before update on public.payments
  for each row execute function public.set_updated_at();

drop trigger if exists trg_returns_updated_at on public.returns_breakage;
create trigger trg_returns_updated_at
  before update on public.returns_breakage
  for each row execute function public.set_updated_at();

drop trigger if exists trg_app_kv_updated_at on public.app_kv;
create trigger trg_app_kv_updated_at
  before update on public.app_kv
  for each row execute function public.set_updated_at();

-- -----------------------------------------------------------------------------
-- 4. Append-only day-close triggers
-- -----------------------------------------------------------------------------
-- Rule:
--   - Same-day original rows (date = today_ist() and correction_of_id IS NULL)
--     can be edited freely.
--   - Once the day closes (date < today_ist()), UPDATE/DELETE on original rows
--     is REJECTED.
--   - Correction rows (correction_of_id IS NOT NULL) are always immutable.
--   - Past-dated INSERTs are REJECTED unless correction_of_id is set.

create or replace function public.enforce_daily_order_day_close()
returns trigger
language plpgsql
as $$
declare
  v_today date := public.today_ist();
begin
  if tg_op = 'INSERT' then
    -- Allow inserting a missed entry on a past date (append-only);
    -- UPDATE/DELETE on past-dated rows remains strictly blocked below.
    return new;
  end if;

  if tg_op = 'UPDATE' then
    if old.correction_of_id is not null then
      raise exception 'Correction rows are append-only and cannot be updated.';
    end if;
    if old.date < v_today then
      raise exception
        'Past-dated original entry (%) is closed and cannot be updated. Insert a correction row with correction_of_id instead.',
        old.date;
    end if;
    if new.date <> old.date then
      raise exception 'Cannot change the date of an existing entry.';
    end if;
    return new;
  end if;

  if tg_op = 'DELETE' then
    if old.correction_of_id is not null then
      raise exception 'Correction rows are append-only and cannot be deleted.';
    end if;
    if old.date < v_today then
      raise exception
        'Past-dated original entry (%) is closed and cannot be deleted. Insert a correction row with correction_of_id instead.',
        old.date;
    end if;
    return old;
  end if;

  return null;
end;
$$;

drop trigger if exists trg_daily_order_day_close on public.daily_order_entries;
create trigger trg_daily_order_day_close
  before insert or update or delete on public.daily_order_entries
  for each row execute function public.enforce_daily_order_day_close();

-- Same append-only protection for returns_breakage.
create or replace function public.enforce_returns_day_close()
returns trigger
language plpgsql
as $$
declare
  v_today date := public.today_ist();
begin
  if tg_op = 'INSERT' then
    if new.date < v_today and new.correction_of_id is null then
      raise exception
        'Cannot insert a new original return/breakage entry for past date % (today is %). Use correction_of_id.',
        new.date, v_today;
    end if;
    return new;
  end if;

  if tg_op in ('UPDATE', 'DELETE') then
    if old.correction_of_id is not null then
      raise exception 'Correction rows are append-only and cannot be modified.';
    end if;
    if old.date < v_today then
      raise exception
        'Past-dated return/breakage entry (%) is closed. Insert a correction row with correction_of_id instead.',
        old.date;
    end if;
    if tg_op = 'DELETE' then
      return old;
    end if;
    return new;
  end if;

  return null;
end;
$$;

drop trigger if exists trg_returns_day_close on public.returns_breakage;
create trigger trg_returns_day_close
  before insert or update or delete on public.returns_breakage
  for each row execute function public.enforce_returns_day_close();

-- -----------------------------------------------------------------------------
-- 5. Effective daily orders view (resolves append-only corrections)
-- -----------------------------------------------------------------------------
create or replace view public.v_effective_daily_orders
with (security_invoker = true) as
select distinct on (date, customer_id, product_id)
  id,
  date,
  customer_id,
  product_id,
  quantity,
  unit_type,
  delivered,
  correction_of_id,
  device_id,
  created_at,
  updated_at
from public.daily_order_entries
order by date, customer_id, product_id, created_at desc, id desc;

-- -----------------------------------------------------------------------------
-- 6. Row Level Security (RLS) — shared-secret header only
-- -----------------------------------------------------------------------------
alter table public.products            enable row level security;
alter table public.customers           enable row level security;
alter table public.daily_order_entries enable row level security;
alter table public.payments            enable row level security;
alter table public.returns_breakage    enable row level security;
alter table public.app_kv              enable row level security;

-- Force RLS even if queried by table owner in non-superuser contexts.
alter table public.products            force row level security;
alter table public.customers           force row level security;
alter table public.daily_order_entries force row level security;
alter table public.payments            force row level security;
alter table public.returns_breakage    force row level security;
alter table public.app_kv              force row level security;

drop policy if exists products_secret_all on public.products;
create policy products_secret_all on public.products
  for all
  using (public.is_authorized_request())
  with check (public.is_authorized_request());

drop policy if exists customers_secret_all on public.customers;
create policy customers_secret_all on public.customers
  for all
  using (public.is_authorized_request())
  with check (public.is_authorized_request());

drop policy if exists daily_order_entries_secret_all on public.daily_order_entries;
create policy daily_order_entries_secret_all on public.daily_order_entries
  for all
  using (public.is_authorized_request())
  with check (public.is_authorized_request());

drop policy if exists payments_secret_all on public.payments;
create policy payments_secret_all on public.payments
  for all
  using (public.is_authorized_request())
  with check (public.is_authorized_request());

drop policy if exists returns_breakage_secret_all on public.returns_breakage;
create policy returns_breakage_secret_all on public.returns_breakage
  for all
  using (public.is_authorized_request())
  with check (public.is_authorized_request());

drop policy if exists app_kv_secret_all on public.app_kv;
create policy app_kv_secret_all on public.app_kv
  for all
  using (public.is_authorized_request())
  with check (public.is_authorized_request());
```

---
## docs/sqlite_schema.sql
```sql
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
```

---
## pubspec.yaml
```yaml
name: doodhsetu
description: "A new Flutter project."
# The following line prevents the package from being accidentally published to
# pub.dev using `flutter pub publish`. This is preferred for private packages.
publish_to: 'none' # Remove this line if you wish to publish to pub.dev

# The following defines the version and build number for your application.
# A version number is three numbers separated by dots, like 1.2.43
# followed by an optional build number separated by a +.
# Both the version and the builder number may be overridden in flutter
# build by specifying --build-name and --build-number, respectively.
# In Android, build-name is used as versionName while build-number used as versionCode.
# Read more about Android versioning at https://developer.android.com/studio/publish/versioning
# In iOS, build-name is used as CFBundleShortVersionString while build-number is used as CFBundleVersion.
# Read more about iOS versioning at
# https://developer.apple.com/library/archive/documentation/General/Reference/InfoPlistKeyReference/Articles/CoreFoundationKeys.html
# In Windows, build-name is used as the major, minor, and patch parts
# of the product and file versions while build-number is used as the build suffix.
version: 1.0.0+1

environment:
  sdk: ^3.12.2

# Dependencies specify other packages that your package needs in order to work.
# To automatically upgrade your package dependencies to the latest versions
# consider running `flutter pub upgrade --major-versions`. Alternatively,
# dependencies can be manually updated by changing the version numbers below to
# the latest version available on pub.dev. To see which dependencies have newer
# versions available, run `flutter pub outdated`.
dependencies:
  flutter:
    sdk: flutter

  # The following adds the Cupertino Icons font to your application.
  # Use with the CupertinoIcons class for iOS style icons.
  cupertino_icons: ^1.0.8
  sqflite: ^2.4.1
  path: ^1.9.1
  path_provider: ^2.1.5
  uuid: ^4.5.1
  intl: ^0.20.2
  http: ^1.2.2
  flutter_dotenv: ^5.2.1
  share_plus: ^10.1.4
  file_picker: ^8.1.7
  pdf: ^3.11.1
  printing: ^5.13.4

dev_dependencies:
  flutter_test:
    sdk: flutter

  # The "flutter_lints" package below contains a set of recommended lints to
  # encourage good coding practices. The lint set provided by the package is
  # activated in the `analysis_options.yaml` file located at the root of your
  # package. See that file for information about deactivating specific lint
  # rules and activating additional ones.
  flutter_lints: ^6.0.0

# For information on the generic Dart part of this file, see the
# following page: https://dart.dev/tools/pub/pubspec

# The following section is specific to Flutter packages.
flutter:

  # The following line ensures that the Material Icons font is
  # included with your application, so that you can use the icons in
  # the material Icons class.
  uses-material-design: true

  assets:
    - assets/images/logo.png

  # To add assets to your application, add an assets section, like this:
  # assets:
  #   - images/a_dot_burr.jpeg
  #   - images/a_dot_ham.jpeg

  # An image asset can refer to one or more resolution-specific "variants", see
  # https://flutter.dev/to/resolution-aware-images

  # For details regarding adding assets from package dependencies, see
  # https://flutter.dev/to/asset-from-package

  # To add custom fonts to your application, add a fonts section here,
  # in this "flutter" section. Each entry in this list should have a
  # "family" key with the font family name, and a "fonts" key with a
  # list giving the asset and other descriptors for the font. For
  # example:
  fonts:
    - family: NotoSansGujarati
      fonts:
        - asset: assets/fonts/NotoSansGujarati.ttf
  #
  # For details regarding fonts from package dependencies,
  # see https://flutter.dev/to/font-from-package
```

---
## test/widget_test.dart
```dart
import 'package:doodhsetu/core/strings.dart';
import 'package:doodhsetu/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formatQty trims trailing zeros cleanly', () {
    expect(formatQty(0), '');
    expect(formatQty(12.0), '12');
    expect(formatQty(0.5), '0.5');
    expect(formatQty(2.25), '2.25');
    expect(formatTotalQty(0), '0');
    expect(formatTotalQty(15.0), '15');
  });

  test('defaults to English and switches to Gujarati cleanly', () {
    AppStrings.language.value = AppLang.en;
    expect(AppStrings.returnsLabel, 'Returns');
    expect(AppStrings.importLabel, 'Import');
    expect(AppStrings.shareTable, 'Share Table');

    AppStrings.language.value = AppLang.gu;
    expect(AppStrings.returnsLabel, 'પરત');
    expect(AppStrings.importLabel, 'આયાત');
    expect(AppStrings.shareTable, 'ટેબલ શેર કરો');

    // Reset back to default English
    AppStrings.language.value = AppLang.en;
  });
}
```

---
## .github/workflows/nightly-backup.yml
```yaml
name: Nightly Supabase Backup to Google Drive

on:
  schedule:
    # Runs every day at 02:00 AM IST (20:30 UTC)
    - cron: '30 20 * * *'
  workflow_dispatch: # Allows manual test run from GitHub Actions tab

jobs:
  backup:
    runs-on: ubuntu-latest
    steps:
      - name: Install PostgreSQL client and rclone
        run: |
          sudo apt-get update -qq
          sudo apt-get install -y postgresql-client rclone

      - name: Run pg_dump and app-importable JSON export
        env:
          SUPABASE_DB_URL: ${{ secrets.SUPABASE_DB_URL }}
        run: |
          BACKUP_DATE=$(TZ="Asia/Kolkata" date +%Y-%m-%d)
          SQL_FILE="doodhsetu-${BACKUP_DATE}.sql.gz"
          JSON_FILE="doodhsetu-${BACKUP_DATE}.json"
          echo "SQL_FILE=${SQL_FILE}" >> "$GITHUB_ENV"
          echo "JSON_FILE=${JSON_FILE}" >> "$GITHUB_ENV"

          # 1) Full compressed Postgres dump (disaster recovery)
          pg_dump "$SUPABASE_DB_URL" --no-owner --no-privileges | gzip > "$SQL_FILE"

          # 2) App-importable full JSON snapshot (all tables + dealers/prices/Extra/Order/Jama/Baki)
          HAS_APP_KV=$(psql "$SUPABASE_DB_URL" -t -A -c "SELECT to_regclass('public.app_kv') IS NOT NULL;")
          if [ "$HAS_APP_KV" = "t" ]; then
            APP_KV_SQL="COALESCE((SELECT json_agg(t) FROM public.app_kv t), '[]'::json)"
          else
            APP_KV_SQL="'[]'::json"
          fi

          psql "$SUPABASE_DB_URL" -t -A -c "
            SELECT json_build_object(
              'app', 'DoodhSetu',
              'format_version', 2,
              'exported_at', now(),
              'products', COALESCE((SELECT json_agg(t) FROM public.products t), '[]'::json),
              'customers', COALESCE((SELECT json_agg(t) FROM public.customers t), '[]'::json),
              'daily_order_entries', COALESCE((SELECT json_agg(t) FROM public.daily_order_entries t), '[]'::json),
              'payments', COALESCE((SELECT json_agg(t) FROM public.payments t), '[]'::json),
              'returns_breakage', COALESCE((SELECT json_agg(t) FROM public.returns_breakage t), '[]'::json),
              'app_kv', ${APP_KV_SQL}
            );
          " > "$JSON_FILE"

          cp "$SQL_FILE" doodhsetu-latest.sql.gz
          cp "$JSON_FILE" doodhsetu-latest.json
          ls -lh "$SQL_FILE" "$JSON_FILE"

      - name: Configure rclone for Google Drive
        env:
          RCLONE_GDRIVE_CONFIG: ${{ secrets.RCLONE_GDRIVE_CONFIG }}
        run: |
          mkdir -p ~/.config/rclone
          printf "%s" "$RCLONE_GDRIVE_CONFIG" > ~/.config/rclone/rclone.conf

      - name: Auto-create folders and upload to both history and latest
        env:
          GDRIVE_FOLDER_NAME: ${{ secrets.GDRIVE_FOLDER_NAME }}
        run: |
          BASE="${GDRIVE_FOLDER_NAME:-DoodhSetu-Backups}"

          # Ensure both folders exist (no manual creation required)
          rclone mkdir "gdrive:${BASE}/history"
          rclone mkdir "gdrive:${BASE}/latest"

          # Folder 1: history/ — keeps EVERY daily backup forever
          rclone copy "$SQL_FILE" "gdrive:${BASE}/history/" --progress
          rclone copy "$JSON_FILE" "gdrive:${BASE}/history/" --progress

          # Folder 2: latest/ — removes old files and keeps ONLY today's copy
          rclone delete "gdrive:${BASE}/latest/"
          rclone copy "doodhsetu-latest.sql.gz" "gdrive:${BASE}/latest/" --progress
          rclone copy "doodhsetu-latest.json" "gdrive:${BASE}/latest/" --progress
```

---
## .github/workflows/build-demo-release.yml
```yaml
name: Build Demo APK & Publish GitHub Release

on:
  push:
    tags:
      - 'v*'
  workflow_dispatch:
    inputs:
      tag:
        description: 'Release tag name (e.g. v1.0.0)'
        required: true
        default: 'v1.0.0'

permissions:
  contents: write

jobs:
  build-demo-apk:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout repository
        uses: actions/checkout@v4

      - name: Set up Java 17
        uses: actions/setup-java@v4
        with:
          distribution: 'temurin'
          java-version: '17'

      - name: Set up Flutter
        uses: subosito/flutter-action@v2
        with:
          flutter-version: '3.44.4'
          channel: 'stable'
          cache: true

      - name: Install dependencies and run tests
        run: |
          flutter pub get
          flutter test

      - name: Build local-only Demo APK (no .env / no Supabase keys)
        run: |
          flutter build apk --release
          cp build/app/outputs/flutter-apk/app-release.apk DoodhSetu-demo.apk
          ls -lh DoodhSetu-demo.apk

      - name: Publish Demo APK to GitHub Release
        uses: softprops/action-gh-release@v2
        with:
          tag_name: ${{ inputs.tag || github.ref_name }}
          name: DoodhSetu ${{ inputs.tag || github.ref_name }} (Offline Demo)
          body: |
            **Offline Demo Release** — runs 100% locally on-device with pre-loaded sample data (no Supabase connection or credentials included).
          files: DoodhSetu-demo.apk
          draft: false
          prerelease: false
```
