import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/date_utils.dart';
import 'local_db.dart';

class SyncResult {
  final bool configured;
  final int pushed;
  final int pulled;
  final String? error;
  final String? syncedAt;

  const SyncResult({
    required this.configured,
    this.pushed = 0,
    this.pulled = 0,
    this.error,
    this.syncedAt,
  });
}

/// Lightweight Supabase PostgREST sync engine (no Supabase Auth, no heavy SDK).
/// Authorizes every request with the fixed `x-app-secret` header supplied via
/// `--dart-define-from-file=.env` (never hardcoded in source control).
class SyncService {
  SyncService._();
  static final SyncService instance = SyncService._();

  static const String _supabaseUrl =
      String.fromEnvironment('SUPABASE_URL', defaultValue: '');
  static const String _supabaseAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: '');
  static const String _appSharedSecret =
      String.fromEnvironment('APP_SHARED_SECRET', defaultValue: '');

  static const List<String> _tables = [
    'products',
    'customers',
    'daily_order_entries',
    'payments',
    'returns_breakage',
    'app_kv',
  ];

  bool _syncing = false;
  bool _rerunRequested = false;

  bool get isConfigured =>
      _supabaseUrl.isNotEmpty &&
      _supabaseAnonKey.isNotEmpty &&
      _appSharedSecret.isNotEmpty;

  Map<String, String> get _headers => {
        'apikey': _supabaseAnonKey,
        'Authorization': 'Bearer $_supabaseAnonKey',
        'x-app-secret': _appSharedSecret,
        'Content-Type': 'application/json',
        'Prefer': 'resolution=merge-duplicates,return=minimal',
      };

  /// Pushes pending outbox rows, then pulls all rows changed since last sync.
  /// Safe to call on app launch, app resume, and reconnect.
  Future<SyncResult> syncNow() async {
    if (!isConfigured) {
      return const SyncResult(configured: false);
    }
    if (_syncing) {
      _rerunRequested = true;
      return const SyncResult(configured: true);
    }
    _syncing = true;
    int pushed = 0;
    int pulled = 0;

    try {
      // 1) Push ALL pending outbox items in dependency order (loops until empty,
      // and re-runs if another Save queued items while syncing).
      while (true) {
        _rerunRequested = false;
        final pending = List<Map<String, Object?>>.from(
          await LocalDb.instance.getPendingOutbox(limit: 200),
        );
        if (pending.isEmpty && !_rerunRequested) break;
        if (pending.isEmpty) continue;

        int tablePriority(String t) {
          switch (t) {
            case 'products':
              return 0;
            case 'customers':
              return 1;
            default:
              return 2;
          }
        }

        pending.sort((a, b) {
          final pa = tablePriority(a['table_name'] as String);
          final pb = tablePriority(b['table_name'] as String);
          if (pa != pb) return pa.compareTo(pb);
          return (a['seq'] as int).compareTo(b['seq'] as int);
        });

        for (final item in pending) {
          final seq = item['seq'] as int;
          final table = item['table_name'] as String;
          final op = item['operation'] as String;
          final payload =
              jsonDecode(item['payload_json'] as String) as Map<String, dynamic>;

          // Convert SQLite integer booleans (0/1) to JSON booleans for Postgres.
          final pgPayload = _sqliteToPostgresPayload(table, payload);
          final conflictCol = table == 'app_kv' ? 'key' : 'id';
          final uri =
              Uri.parse('$_supabaseUrl/rest/v1/$table?on_conflict=$conflictCol');

          http.Response res;
          if (op == 'INSERT' || op == 'UPDATE') {
            res = await http
                .post(uri, headers: _headers, body: jsonEncode(pgPayload))
                .timeout(const Duration(seconds: 15));
          } else {
            final id = item['record_id'] as String;
            res = await http
                .delete(
                  Uri.parse('$_supabaseUrl/rest/v1/$table?id=eq.$id'),
                  headers: _headers,
                )
                .timeout(const Duration(seconds: 15));
          }

          if (res.statusCode >= 200 && res.statusCode < 300) {
            await LocalDb.instance.markOutboxSynced(seq, IstDate.nowIsoUtc());
            pushed++;
          } else {
            await LocalDb.instance.markOutboxError(
              seq,
              'HTTP ${res.statusCode}: ${res.body}',
            );
            // Stop pushing further rows out-of-order if a parent row failed.
            return SyncResult(
              configured: true,
              pushed: pushed,
              pulled: pulled,
              error: '$table HTTP ${res.statusCode}: ${res.body}',
            );
          }
        }

        if (!_rerunRequested) {
          // Check once more in case an item was queued right as the loop ended.
          final remaining = await LocalDb.instance.getPendingOutboxCount();
          if (remaining == 0) break;
        }
      }

      // 2) Pull-sync all tables updated since last sync
      final lastSync =
          await LocalDb.instance.getMeta('last_sync_at') ?? '1970-01-01T00:00:00Z';
      final pullHeaders = {
        'apikey': _supabaseAnonKey,
        'Authorization': 'Bearer $_supabaseAnonKey',
        'x-app-secret': _appSharedSecret,
      };

      for (final table in _tables) {
        final uri = Uri.parse(
          '$_supabaseUrl/rest/v1/$table?updated_at=gt.$lastSync&order=updated_at.asc',
        );
        final res = await http
            .get(uri, headers: pullHeaders)
            .timeout(const Duration(seconds: 15));

        if (res.statusCode >= 200 && res.statusCode < 300) {
          final rows = jsonDecode(res.body) as List<dynamic>;
          if (rows.isNotEmpty) {
            await LocalDb.instance.mergePulledRows(
              table,
              rows.cast<Map<String, dynamic>>(),
            );
            pulled += rows.length;
          }
        } else {
          return SyncResult(
            configured: true,
            pushed: pushed,
            pulled: pulled,
            error: 'Pull $table HTTP ${res.statusCode}',
          );
        }
      }

      final syncedAt = IstDate.nowIsoUtc();
      await LocalDb.instance.setMeta('last_sync_at', syncedAt);
      return SyncResult(
        configured: true,
        pushed: pushed,
        pulled: pulled,
        syncedAt: syncedAt,
      );
    } catch (e) {
      return SyncResult(
        configured: true,
        pushed: pushed,
        pulled: pulled,
        error: e.toString(),
      );
    } finally {
      _syncing = false;
    }
  }

  Map<String, dynamic> _sqliteToPostgresPayload(
    String table,
    Map<String, dynamic> row,
  ) {
    final copy = Map<String, dynamic>.from(row);
    if (table == 'products' || table == 'customers') {
      if (copy['active'] is int) copy['active'] = copy['active'] == 1;
    }
    if (table == 'daily_order_entries') {
      if (copy['delivered'] is int) copy['delivered'] = copy['delivered'] == 1;
    }
    return copy;
  }
}
