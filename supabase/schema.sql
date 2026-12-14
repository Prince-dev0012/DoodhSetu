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
