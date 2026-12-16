---
title: DoodhSetu Codebase Index
tags:
  - doodhsetu
  - codebase
  - index
---

# Codebase Index

Back to [[00 - Index|Knowledge Base Home]].

## Modules

### [[core|Core & App Entrypoint]]
App entrypoint, IST date helpers, English/Gujarati strings, paper-ledger theme, UI scaling, and local preferences.
- [[core#lib/main.dart|lib/main.dart]]
- [[core#lib/core/date_utils.dart|lib/core/date_utils.dart]]
- [[core#lib/core/strings.dart|lib/core/strings.dart]]
- [[core#lib/core/theme.dart|lib/core/theme.dart]]
- [[core#lib/core/ui_scale.dart|lib/core/ui_scale.dart]]
- [[core#lib/core/local_prefs.dart|lib/core/local_prefs.dart]]

### [[models-and-data|Models, Local DB & Sync Engine]]
Data models, on-device SQLite cache + web in-memory store, and two-way Supabase PostgREST sync service.
- [[models-and-data#lib/models/models.dart|lib/models/models.dart]]
- [[models-and-data#lib/data/local_db.dart|lib/data/local_db.dart]]
- [[models-and-data#lib/data/sync_service.dart|lib/data/sync_service.dart]]

### [[screens-ledger|Ledger, Orders & Dealers Screens]]
Main zoomable register grid, customer order view (with Kal nu Jama/Baki), order entry, and dealers screen (DNU & Vijay Bill).
- [[screens-ledger#lib/screens/register_screen.dart|lib/screens/register_screen.dart]]
- [[screens-ledger#lib/screens/customer_order_view_screen.dart|lib/screens/customer_order_view_screen.dart]]
- [[screens-ledger#lib/screens/order_entry_screen.dart|lib/screens/order_entry_screen.dart]]
- [[screens-ledger#lib/screens/dealers_screen.dart|lib/screens/dealers_screen.dart]]

### [[screens-management|Customers, Products, Payments & Returns]]
CRUD screens for customers, multi-brand products & per-customer pricing, pending payments, and returns/breakage.
- [[screens-management#lib/screens/customers_screen.dart|lib/screens/customers_screen.dart]]
- [[screens-management#lib/screens/products_screen.dart|lib/screens/products_screen.dart]]
- [[screens-management#lib/screens/payments_screen.dart|lib/screens/payments_screen.dart]]
- [[screens-management#lib/screens/returns_screen.dart|lib/screens/returns_screen.dart]]

### [[screens-reports-and-settings|Reports, Share/Export & Settings]]
Day/Week/Month/Year dashboard & PDF export, table sharing & JSON import/export, and app settings.
- [[screens-reports-and-settings#lib/screens/dashboard_screen.dart|lib/screens/dashboard_screen.dart]]
- [[screens-reports-and-settings#lib/screens/share_table_screen.dart|lib/screens/share_table_screen.dart]]
- [[screens-reports-and-settings#lib/screens/settings_screen.dart|lib/screens/settings_screen.dart]]

### [[backend-and-workflows|Backend SQL, Tests & GitHub Actions]]
Supabase Postgres schema, SQLite schema, pubspec dependencies, widget tests, nightly Google Drive backup, and offline demo APK release workflow.
- [[backend-and-workflows#supabase/schema.sql|supabase/schema.sql]]
- [[backend-and-workflows#docs/sqlite_schema.sql|docs/sqlite_schema.sql]]
- [[backend-and-workflows#pubspec.yaml|pubspec.yaml]]
- [[backend-and-workflows#test/widget_test.dart|test/widget_test.dart]]
- [[backend-and-workflows#.github/workflows/nightly-backup.yml|.github/workflows/nightly-backup.yml]]
- [[backend-and-workflows#.github/workflows/build-demo-release.yml|.github/workflows/build-demo-release.yml]]
