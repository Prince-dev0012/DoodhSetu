<p align="center">
  <img src="assets/images/logo.png" alt="DoodhSetu Logo" width="128" height="128" />
</p>

<h1 align="center">DoodhSetu (દૂધસેતુ)</h1>

<p align="center">
  <strong>Offline-first wholesale dairy order ledger replacing the paper register.</strong><br/>
  Built for a single milk, buttermilk &amp; dahi distributor — zero login, zero clutter, daylight-readable.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-Android%208%2B%20(API%2026%2B)-1E5AA8?style=flat-square&logo=flutter" alt="Flutter" />
  <img src="https://img.shields.io/badge/Database-Supabase%20Postgres-3ECF8E?style=flat-square&logo=supabase" alt="Supabase" />
  <img src="https://img.shields.io/badge/Offline%20Cache-SQLite-003B57?style=flat-square&logo=sqlite" alt="SQLite" />
  <img src="https://img.shields.io/badge/Backup-Nightly%20Google%20Drive-4285F4?style=flat-square&logo=googledrive" alt="Google Drive Backup" />
</p>

---

## Demo Video (Offline Demo — No Database Credentials)

<p align="center">
  <video src="https://github.com/Prince-dev0012/DoodhSetu/raw/main/docs/demo/doodhsetu-demo.mp4" controls width="360"></video>
</p>

> Direct file: [doodhsetu-demo.mp4](docs/demo/doodhsetu-demo.mp4) (recorded in offline demo mode with sample data only).

---

## Screenshots

| New Order (Prefilled) | Edit Order | Reports Dashboard | Share Table |
| :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/new-order.png" width="200" alt="New Order Screen" /> | <img src="docs/screenshots/edit-order.png" width="200" alt="Edit Order Screen" /> | <img src="docs/screenshots/dashboard.png" width="200" alt="Reports Dashboard" /> | <img src="docs/screenshots/share-table.jpg" width="200" alt="Share Table Screen" /> |

---

## What DoodhSetu Does

**DoodhSetu** replaces a handwritten wholesale dairy register with a fast, high-contrast paper-ledger mobile app tuned for **2 GB RAM Android devices** and bright outdoor daylight.

- Opens **directly to the main Register table** on launch — no login, no accounts, no onboarding, no tutorial.
- Works **100% offline** using on-device SQLite and syncs automatically to **Supabase Postgres** whenever connected.
- Supports **English (default)** and **Gujarati (`ગુજરાતી`)**, switchable anytime in Settings, with **Noto Sans Gujarati** bundled inside the app.

---

## Features

- **Main Register View (Paper Ledger Grid)**
  - Rows = customers, columns = products (multiple brands of the same product appear as separate columns).
  - Independent **horizontal & vertical scrolling** with **pinned customer names** (left), **pinned product headers** (top), and a live **pinned `Total` row** (bottom).
  - **Pinch-to-zoom** (0.72×–1.80×) with quick reset badge.
  - One-tap **Today**, **Yesterday**, and **Date** calendar picker to view or edit any day.
- **Customer Order View & Bilingual Sharing**
  - Tap any customer row to view **only that customer's order** for the selected day.
  - One-tap **Share** sends that customer's order in **both English and Gujarati** (WhatsApp / SMS).
  - One-tap **Edit** opens the order editor.
- **New / Edit Order**
  - Pick customer from a list (never typed from scratch).
  - Quantities auto-prefill from the **previous day's entry**.
  - Pressing **Back** returns to the customer picker when switching customers (`Change`).
  - Responsive layout stacks cleanly on narrow screens with zero overflow.
- **Historical Integrity**
  - Deactivating or removing a customer or product **never hides past orders** — earlier days always render stored records as they were.
- **Customers & Products Management**
  - Simple lists to add, edit, or deactivate/reactivate customers (`hotel`, `dairy`, `shop`, `other`) and multi-brand products measured in **Pieces (`નંગ`)**.
- **Payments & Returns**
  - Per-customer running total received (`lump_sum` / `per_delivery`) with notes.
  - Quick **Returns** logging linked to product and optional customer.
- **Reports Dashboard (`Settings → Open Reports Dashboard`)**
  - Full summaries for **Day**, **Week**, **Month**, and **Year**.
  - KPI totals + breakdowns **By Product** and **By Customer**.
- **Dealer Note, Share Table & Import**
  - One-tap **Dealer Note** generates today's total pickup quantities to copy or share.
  - **Share Table** previews and exports **per-day, per-person** breakdowns for Today, This Month, or a Custom range, plus JSON backup export.
  - **Import** restores exported snapshots while safely **skipping and reporting duplicate `(date, customer_id, product_id)` entries**.
- **Settings**
  - **Language switch** (`English` / `ગુજરાતી`).
  - **Text & Button Size slider** (`90%`–`145%`).
  - **Backup & Sync status** (pending queue count, last sync timestamp, manual **Sync Now**).
- **Security & Backups**
  - No Supabase Auth — every request carries a fixed `x-app-secret` header verified by **Postgres RLS** against a private schema (`app_private.config`).
  - **Append-only day-close triggers** (`Asia/Kolkata` timezone) reject edits/deletes on past-dated original rows, allowing only immutable correction rows.
  - **Nightly `pg_dump` backup** via GitHub Actions uploaded to **Google Drive** (kept forever).

---

## Project Structure

```text
DoodhSetu/
├── .github/workflows/
│   └── nightly-backup.yml          # Daily 02:00 AM IST pg_dump → Google Drive
├── android/                        # Android 8+ (API 26+) config & launcher icons
├── assets/
│   ├── fonts/NotoSansGujarati.ttf  # Bundled Gujarati + Latin font
│   └── images/logo.png             # App icon & AppBar logo
├── docs/
│   ├── screenshots/                # README screenshots
│   └── sqlite_schema.sql           # On-device SQLite mirror + outbox schema
├── knowledgebase/
│   ├── README.md                   # Knowledge base index
│   ├── user-guide.md               # Non-technical daily operator guide
│   ├── technical-architecture.md   # Architecture, RLS, sync & triggers
│   └── setup-and-backup.md         # Supabase, .env, build & Drive backup setup
├── lib/
│   ├── core/
│   │   ├── date_utils.dart         # IST (Asia/Kolkata) date helpers
│   │   ├── strings.dart            # Single-language EN/GU + bilingual helpers
│   │   ├── theme.dart              # Cream paper ledger theme (high contrast)
│   │   └── ui_scale.dart           # Persisted Text & Button Size controller
│   ├── data/
│   │   ├── local_db.dart           # SQLite cache + web in-memory fallback + outbox
│   │   └── sync_service.dart       # PostgREST sync engine with x-app-secret header
│   ├── models/
│   │   └── models.dart             # Product, Customer, DailyOrderEntry, Payment, ReturnEntry
│   ├── screens/
│   │   ├── register_screen.dart            # Main zoomable 2D-scrolling ledger
│   │   ├── customer_order_view_screen.dart # Read-only view + bilingual Share + Edit
│   │   ├── order_entry_screen.dart         # New/Edit order with prefill & responsive layout
│   │   ├── customers_screen.dart           # Customers management
│   │   ├── products_screen.dart            # Products management
│   │   ├── payments_screen.dart            # Payments & running totals
│   │   ├── returns_screen.dart             # Returns tracking
│   │   ├── dashboard_screen.dart           # Day / Week / Month / Year reports
│   │   ├── share_table_screen.dart         # Per-day export & JSON Import
│   │   └── settings_screen.dart            # Language, Text/Button Size, Sync status
│   └── main.dart                   # App entrypoint (no login)
├── supabase/
│   └── schema.sql                  # Postgres schema, RLS & day-close triggers
├── test/
│   └── widget_test.dart            # Unit tests
├── web/                            # Chrome preview support & icons
├── .env.example                    # Placeholder config (real .env is gitignored)
└── pubspec.yaml
```

---

## Knowledge Base (Obsidian Vault)

Open the [`knowledgebase/`](knowledgebase/) folder as an **Obsidian Vault** (`00 - Index.md`) for full `[[wikilink]]` navigation, guides, and the complete source codebase:

- [Obsidian Vault Index](knowledgebase/00%20-%20Index.md)
- [User Guide (Non-Technical)](knowledgebase/user-guide.md)
- [Technical Architecture](knowledgebase/technical-architecture.md)
- [Setup & Backup Guide](knowledgebase/setup-and-backup.md)
- [Full Codebase in Obsidian](knowledgebase/codebase/00%20-%20Codebase%20Index.md)

---

## Quick Start

```powershell
# 1. Copy environment template and fill in Supabase keys
copy .env.example .env

# 2. Install dependencies
flutter pub get

# 3. Run in Chrome with live Supabase sync
flutter run -d chrome --dart-define-from-file=.env

# 4. Run on Android device or build release APK
flutter run --dart-define-from-file=.env
flutter build apk --dart-define-from-file=.env
```
