---
title: DoodhSetu Obsidian Knowledge Base
tags:
  - doodhsetu
  - index
  - moc
---

# DoodhSetu (દૂધસેતુ) — Knowledge Base

> [!info] How to use in Obsidian
> Open the `knowledgebase/` folder as an **Obsidian Vault** (`Open folder as vault`). Every guide, database schema, workflow, and source file is linked below using `[[wikilinks]]`.

---

## 1. Guides & Documentation
- [[user-guide|User Guide (Non-Technical)]] — Daily ledger, adding orders, `Kal nu Jama` / `Kal nu Baki`, `DNU` & `Vijay Bill`, payments, returns, reports, language & text size
- [[technical-architecture|Technical Architecture]] — App architecture, `x-app-secret` RLS, append-only day-close triggers, offline SQLite outbox sync, web fallback
- [[setup-and-backup|Setup & Backup Guide]] — Supabase schema, `.env` configuration, Android APK build, Google Drive nightly backups via GitHub Actions

---

## 2. Full Codebase Reference
- [[00 - Codebase Index|Codebase Index (Full Source Map)]]
  - [[core|Core & App Entrypoint]] — `main.dart`, `date_utils.dart`, `strings.dart`, `theme.dart`, `ui_scale.dart`, `local_prefs.dart`
  - [[models-and-data|Models, Local DB & Sync Engine]] — `models.dart`, `local_db.dart`, `sync_service.dart`
  - [[screens-ledger|Ledger & Order Screens]] — `register_screen.dart`, `customer_order_view_screen.dart`, `order_entry_screen.dart`, `dealers_screen.dart`
  - [[screens-management|Management Screens]] — `customers_screen.dart`, `products_screen.dart`, `payments_screen.dart`, `returns_screen.dart`
  - [[screens-reports-and-settings|Reports, Export & Settings]] — `dashboard_screen.dart`, `share_table_screen.dart`, `settings_screen.dart`
  - [[backend-and-workflows|Backend SQL, Tests & GitHub Actions]] — `supabase/schema.sql`, `docs/sqlite_schema.sql`, `nightly-backup.yml`, `build-demo-release.yml`, `pubspec.yaml`, `widget_test.dart`
