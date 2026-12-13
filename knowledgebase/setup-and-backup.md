# DoodhSetu — Setup & Backup Guide

## 1. Supabase Setup
1. Create a Supabase project (recommended region: **Mumbai `ap-south-1`**).
2. Open **SQL Editor**, paste [`supabase/schema.sql`](../supabase/schema.sql), and click **Run**.
3. Set your shared secret (30+ random characters):
   ```sql
   INSERT INTO app_private.config (key, value)
   VALUES ('shared_secret', 'YOUR_LONG_RANDOM_SECRET')
   ON CONFLICT (key) DO UPDATE SET value = excluded.value;
   ```
4. Collect:
   - **Project Settings → API → Project URL** (`SUPABASE_URL`)
   - **Project Settings → API → anon public key** (`SUPABASE_ANON_KEY`)
   - **Connect → URI → Session pooler** (`SUPABASE_DB_URL`, with your DB password filled in)

---

## 2. Local `.env` Configuration
Copy `.env.example` to `.env` (gitignored — never commit):

```env
SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co
SUPABASE_ANON_KEY=YOUR_ANON_KEY
APP_SHARED_SECRET=YOUR_LONG_RANDOM_SECRET
```

Never commit `.env`, `rclone.conf`, or `github-recovery-codes.txt`.

---

## 3. Running & Building

```powershell
# Run in Chrome (connected to live Supabase)
flutter run -d chrome --dart-define-from-file=.env

# Run on Android device/emulator
flutter run --dart-define-from-file=.env

# Build release Android APK
flutter build apk --dart-define-from-file=.env
```

---

## 4. Nightly Google Drive Backup (GitHub Actions)
Workflow file: [`.github/workflows/nightly-backup.yml`](../.github/workflows/nightly-backup.yml)  
Schedule: **Every night at 02:00 AM IST** (`30 20 * * *` UTC). Keeps every backup forever (no auto-deletion).

1. Install `rclone` on your PC:
   ```powershell
   winget install Rclone.Rclone
   rclone config
   ```
   - Create remote named **`gdrive`**
   - Storage: **Google Drive**
   - Leave `client_id` / `client_secret` blank
   - Scope: `1` (Full access)
   - Auto config: `y` → sign in with Google in browser
2. Find the config file:
   ```powershell
   rclone config file
   ```
   Copy the full contents of `rclone.conf`.
3. Create a folder in Google Drive named **`DoodhSetu-Backups`**.
4. In GitHub → **Settings → Secrets and variables → Actions → New repository secret**, add:
   - `SUPABASE_DB_URL` — Session pooler URI from Supabase
   - `RCLONE_GDRIVE_CONFIG` — Full contents of `rclone.conf`
   - `GDRIVE_FOLDER_NAME` — `DoodhSetu-Backups`
5. Go to **Actions → Nightly Supabase Backup to Google Drive → Run workflow** once to verify a `.sql.gz` file appears in Drive.
