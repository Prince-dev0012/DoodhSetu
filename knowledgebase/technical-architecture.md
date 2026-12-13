# DoodhSetu — Technical Architecture

DoodhSetu is a **single-user, single-device, offline-first** Flutter (Dart) application targeting Android 8+ (API 26+) and tuned for **2 GB RAM** devices.

## System Overview

```text
Flutter App (Android API 26+ / Web preview)
 ├── LocalDb (SQLite via sqflite on Android; in-memory mirror on Web)
 │    ├── Mirror tables: products, customers, daily_order_entries, payments, returns_breakage
 │    ├── sync_outbox (FIFO write queue)
 │    └── sync_meta (device_id, last_sync_at, ui_scale, app_lang)
 └── SyncService (lightweight HTTP PostgREST client, no heavy Auth SDK)
      └── Sends header `x-app-secret` on every request
           ▼
Supabase Postgres
 ├── app_private.config (private schema, NOT exposed by PostgREST)
 ├── public.is_authorized_request() (SECURITY DEFINER, checks x-app-secret header)
 ├── RLS ENABLE + FORCE on all 5 tables
 └── Append-only day-close triggers (Asia/Kolkata timezone)
           ▼
GitHub Actions Cron (02:00 AM IST daily)
 └── pg_dump --no-owner --no-privileges | gzip → Google Drive via rclone (kept forever)
```

## Key Design Decisions

### 1. Zero-Auth Shared-Secret Access Control
- There is no `users` table, no `tenant_id`, and no login screen.
- Hosted Supabase restricts `ALTER DATABASE ... SET app.settings.*` (`ERROR 42501`), so the shared secret is stored in **`app_private.config`** (a schema revoked from `public`, `anon`, and `authenticated` and not exposed via PostgREST).
- `public.is_authorized_request()` runs as `SECURITY DEFINER` with `set search_path = ''`, comparing the HTTP request header `x-app-secret` (`current_setting('request.headers', true)::json->>'x-app-secret'`) against the stored secret.
- All 5 tables enforce `ENABLE ROW LEVEL SECURITY` and `FORCE ROW LEVEL SECURITY` using this helper.

### 2. Append-Only Day-Close Enforcement
- `public.today_ist()` computes today's date in `Asia/Kolkata`.
- Same-day original rows (`date = today_ist() AND correction_of_id IS NULL`) can be updated in place.
- Past-dated original rows reject `UPDATE` and `DELETE`; past-dated `INSERT`s are rejected unless `correction_of_id` is set.
- Correction rows (`correction_of_id IS NOT NULL`) are immutable.
- A partial unique index `uq_daily_order_original` enforces at most one original row per `(date, customer_id, product_id)`.
- `v_effective_daily_orders` resolves the latest row per `(date, customer_id, product_id)` by `(created_at DESC, id DESC)`.

### 3. Historical Integrity on Deactivation
- Customers and products are soft-deactivated (`active = false`) instead of deleted.
- Read views (`RegisterScreen`, `ShareTableScreen`, `DashboardScreen`) load all rows and display every **active** record **plus** any inactive record that has stored orders in the viewed date/range.

### 4. Offline-First Sync Queue
- Local writes commit immediately to SQLite and append an operation to `sync_outbox` inside the same transaction.
- `SyncService.syncNow()` runs on launch, app resume, and manual tap in Settings:
  1. Pushes `sync_outbox` rows FIFO (converting SQLite `0/1` booleans to JSON booleans).
  2. Pulls all rows with `updated_at > last_sync_at` and merges them (correction rows are never overwritten).

### 5. Single-Language + Bilingual Display Handling
- Default language is English (`AppLang.en`); switching to Gujarati (`AppLang.gu`) persists in `sync_meta` and rebuilds `MaterialApp` live.
- `AppStrings.displayName(raw)` splits `"English / ગુજરાતી"` values cleanly when rendering UI lists, while `CustomerOrderViewScreen` always exports both languages when sharing a customer's order.
- `NotoSansGujarati.ttf` is bundled under `assets/fonts/` for consistent rendering on older Android versions.

### 6. Responsive Layout & Scaling
- `UiScaleController` persists a `0.90`–`1.45` scale factor applied via `MediaQuery.textScaler`.
- `OrderEntryScreen` uses `LayoutBuilder` to stack product name and `- [qty] +` stepper vertically below `340px` width to prevent overflow on narrow screens.
- Modal bottom sheets (`Menu`, `Dealer Note`) use `isScrollControlled: true` + `SingleChildScrollView`.
