---
title: Models, Local DB & Sync Engine
tags:
  - doodhsetu
  - codebase
  - models
  - sqlite
  - supabase
  - sync
---

# Models, Local DB & Sync Engine

Back to [[00 - Codebase Index|Codebase Index]] | [[00 - Index|Knowledge Base Home]]

> [!abstract] Overview
> Data models, on-device SQLite cache + web in-memory store, and two-way Supabase PostgREST sync service.

## Files
- `lib/models/models.dart`
- `lib/data/local_db.dart`
- `lib/data/sync_service.dart`

---
## lib/models/models.dart
```dart
class Product {
  final String id;
  final String name;
  final String brand;
  final String unitType; // litre | kg | piece | crate
  final bool active;
  final int sortOrder;
  final String updatedAt;

  const Product({
    required this.id,
    required this.name,
    required this.brand,
    required this.unitType,
    this.active = true,
    this.sortOrder = 0,
    required this.updatedAt,
  });

  factory Product.fromMap(Map<String, Object?> map) => Product(
        id: map['id'] as String,
        name: map['name'] as String,
        brand: (map['brand'] as String?) ?? '',
        unitType: map['unit_type'] as String,
        active: (map['active'] as int) == 1,
        sortOrder: (map['sort_order'] as int?) ?? 0,
        updatedAt: map['updated_at'] as String,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'brand': brand,
        'unit_type': unitType,
        'active': active ? 1 : 0,
        'sort_order': sortOrder,
        'updated_at': updatedAt,
      };
}

class Customer {
  final String id;
  final String name;
  final String? phone;
  final String type; // hotel | dairy | shop | other
  final bool active;
  final String updatedAt;

  const Customer({
    required this.id,
    required this.name,
    this.phone,
    required this.type,
    this.active = true,
    required this.updatedAt,
  });

  factory Customer.fromMap(Map<String, Object?> map) => Customer(
        id: map['id'] as String,
        name: map['name'] as String,
        phone: map['phone'] as String?,
        type: map['type'] as String,
        active: (map['active'] as int) == 1,
        updatedAt: map['updated_at'] as String,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'phone': phone,
        'type': type,
        'active': active ? 1 : 0,
        'updated_at': updatedAt,
      };
}

class DailyOrderEntry {
  final String id;
  final String date; // YYYY-MM-DD (IST)
  final String customerId;
  final String productId;
  final double quantity;
  final String unitType;
  final bool delivered;
  final String? correctionOfId;
  final String deviceId;
  final String createdAt;
  final String updatedAt;

  const DailyOrderEntry({
    required this.id,
    required this.date,
    required this.customerId,
    required this.productId,
    required this.quantity,
    required this.unitType,
    this.delivered = false,
    this.correctionOfId,
    required this.deviceId,
    required this.createdAt,
    required this.updatedAt,
  });

  factory DailyOrderEntry.fromMap(Map<String, Object?> map) => DailyOrderEntry(
        id: map['id'] as String,
        date: map['date'] as String,
        customerId: map['customer_id'] as String,
        productId: map['product_id'] as String,
        quantity: (map['quantity'] as num).toDouble(),
        unitType: map['unit_type'] as String,
        delivered: (map['delivered'] as int) == 1,
        correctionOfId: map['correction_of_id'] as String?,
        deviceId: map['device_id'] as String,
        createdAt: map['created_at'] as String,
        updatedAt: map['updated_at'] as String,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'date': date,
        'customer_id': customerId,
        'product_id': productId,
        'quantity': quantity,
        'unit_type': unitType,
        'delivered': delivered ? 1 : 0,
        'correction_of_id': correctionOfId,
        'device_id': deviceId,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };
}

class Payment {
  final String id;
  final String customerId;
  final String date; // YYYY-MM-DD (IST)
  final double amount;
  final String? note;
  final String paymentType; // per_delivery | lump_sum
  final String createdAt;
  final String updatedAt;

  const Payment({
    required this.id,
    required this.customerId,
    required this.date,
    required this.amount,
    this.note,
    required this.paymentType,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Payment.fromMap(Map<String, Object?> map) => Payment(
        id: map['id'] as String,
        customerId: map['customer_id'] as String,
        date: map['date'] as String,
        amount: (map['amount'] as num).toDouble(),
        note: map['note'] as String?,
        paymentType: map['payment_type'] as String,
        createdAt: map['created_at'] as String,
        updatedAt: map['updated_at'] as String,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'customer_id': customerId,
        'date': date,
        'amount': amount,
        'note': note,
        'payment_type': paymentType,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };
}

class ReturnEntry {
  final String id;
  final String date; // YYYY-MM-DD (IST)
  final String productId;
  final String? customerId;
  final double quantity;
  final String reason;
  final String? correctionOfId;
  final String createdAt;
  final String updatedAt;

  const ReturnEntry({
    required this.id,
    required this.date,
    required this.productId,
    this.customerId,
    required this.quantity,
    required this.reason,
    this.correctionOfId,
    required this.createdAt,
    required this.updatedAt,
  });

  factory ReturnEntry.fromMap(Map<String, Object?> map) => ReturnEntry(
        id: map['id'] as String,
        date: map['date'] as String,
        productId: map['product_id'] as String,
        customerId: map['customer_id'] as String?,
        quantity: (map['quantity'] as num).toDouble(),
        reason: (map['reason'] as String?) ?? '',
        correctionOfId: map['correction_of_id'] as String?,
        createdAt: map['created_at'] as String,
        updatedAt: map['updated_at'] as String,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'date': date,
        'product_id': productId,
        'customer_id': customerId,
        'quantity': quantity,
        'reason': reason,
        'correction_of_id': correctionOfId,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };
}

/// Format quantity cleanly: `12` instead of `12.0`, `12.5` kept as `12.5`.
String formatQty(double? value) {
  final v = value ?? 0;
  if (v == 0) return '';
  if (v == v.roundToDouble()) return v.toInt().toString();
  return v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
}

String formatTotalQty(double? value) {
  final v = value ?? 0;
  if (v == v.roundToDouble()) return v.toInt().toString();
  return v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
}
```

---
## lib/data/local_db.dart
```dart
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../core/date_utils.dart';
import '../models/models.dart';
import 'sync_service.dart';

class LocalDb {
  LocalDb._();
  static final LocalDb instance = LocalDb._();

  static const _dbName = 'doodhsetu.db';
  static const _dbVersion = 1;
  static const _uuid = Uuid();

  Database? _db;

  // Lightweight in-memory fallback used ONLY when previewing on Flutter Web
  // (`flutter run -d chrome`). Android always uses real on-device SQLite.
  bool _webInitialized = false;
  String _webDeviceId = '';
  final List<Product> _webProducts = [];
  final List<Customer> _webCustomers = [];
  final List<DailyOrderEntry> _webOrders = [];
  final List<Payment> _webPayments = [];
  final List<ReturnEntry> _webReturns = [];
  final Map<String, String> _webMeta = {};
  final List<Map<String, Object?>> _webOutbox = [];
  int _webOutboxSeq = 0;

  Future<void> init() async {
    if (kIsWeb) {
      if (!_webInitialized) {
        _webDeviceId = _uuid.v4();
        // Only seed fake sample rows when running without Supabase (.env).
        if (!SyncService.instance.isConfigured) {
          _seedWebSampleData();
        }
        _webInitialized = true;
      }
      return;
    }
    await database;
  }

  void _seedWebSampleData() {
    final now = IstDate.nowIsoUtc();
    final today = IstDate.today();
    final yesterday = IstDate.yesterday();

    _webProducts.addAll([
      Product(id: _uuid.v4(), name: 'Milk / દૂધ', brand: 'Gold', unitType: 'piece', sortOrder: 1, updatedAt: now),
      Product(id: _uuid.v4(), name: 'Milk / દૂધ', brand: 'Taaza', unitType: 'piece', sortOrder: 2, updatedAt: now),
      Product(id: _uuid.v4(), name: 'Buttermilk / છાશ', brand: 'Plain', unitType: 'piece', sortOrder: 3, updatedAt: now),
      Product(id: _uuid.v4(), name: 'Dahi / દહીં', brand: 'Masti', unitType: 'piece', sortOrder: 4, updatedAt: now),
      Product(id: _uuid.v4(), name: 'Cow Milk / ગાય દૂધ', brand: 'Fresh', unitType: 'piece', sortOrder: 5, updatedAt: now),
      Product(id: _uuid.v4(), name: 'Milk Crate / ક્રેટ', brand: 'Full', unitType: 'piece', sortOrder: 6, updatedAt: now),
    ]);

    _webCustomers.addAll([
      Customer(id: _uuid.v4(), name: 'Shreeji Hotel / શ્રીજી હોટલ', type: 'hotel', updatedAt: now),
      Customer(id: _uuid.v4(), name: 'Patel Dairy / પટેલ ડેરી', type: 'dairy', updatedAt: now),
      Customer(id: _uuid.v4(), name: 'Ambika Tea / અંબિકા ટી', type: 'shop', updatedAt: now),
      Customer(id: _uuid.v4(), name: 'Khodiyar Parlor / ખોડિયાર', type: 'dairy', updatedAt: now),
      Customer(id: _uuid.v4(), name: 'Ganesh Provision / ગણેશ', type: 'shop', updatedAt: now),
      Customer(id: _uuid.v4(), name: 'Royal Palace / રોયલ હોટલ', type: 'hotel', updatedAt: now),
      Customer(id: _uuid.v4(), name: 'Uma Kirana / ઉમા કિરાણા', type: 'shop', updatedAt: now),
      Customer(id: _uuid.v4(), name: 'Surya Canteen / સૂર્ય કેન્ટીન', type: 'hotel', updatedAt: now),
    ]);

    final yMatrix = <List<double>>[
      [12, 6, 8, 2, 0, 1],
      [20, 10, 15, 5, 4, 2],
      [6, 4, 5, 1, 0, 0],
      [15, 8, 12, 4, 2, 1],
      [4, 2, 6, 1, 0, 0],
      [18, 12, 10, 3, 2, 2],
      [3, 3, 4, 0.5, 0, 0],
      [10, 5, 8, 2, 1, 1],
    ];
    final tMatrix = <List<double>>[
      [14, 6, 10, 2, 0, 1],
      [22, 10, 15, 6, 4, 2],
      [6, 4, 5, 1, 0, 0],
      [16, 8, 12, 4, 2, 1],
      [5, 2, 6, 1, 0, 0],
      [20, 12, 12, 3, 2, 2],
      [3, 3, 4, 0.5, 0, 0],
      [0, 0, 0, 0, 0, 0],
    ];

    void addMatrix(String date, List<List<double>> matrix, {bool allDelivered = false}) {
      for (var r = 0; r < _webCustomers.length; r++) {
        for (var c = 0; c < _webProducts.length; c++) {
          final qty = matrix[r][c];
          if (qty <= 0) continue;
          _webOrders.add(DailyOrderEntry(
            id: _uuid.v4(),
            date: date,
            customerId: _webCustomers[r].id,
            productId: _webProducts[c].id,
            quantity: qty,
            unitType: _webProducts[c].unitType,
            delivered: allDelivered || r < 3,
            deviceId: _webDeviceId,
            createdAt: now,
            updatedAt: now,
          ));
        }
      }
    }

    addMatrix(yesterday, yMatrix, allDelivered: true);
    addMatrix(today, tMatrix, allDelivered: false);
  }

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, _dbName);
    _db = await openDatabase(
      fullPath,
      version: _dbVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
    );
    return _db!;
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS products (
        id          TEXT PRIMARY KEY,
        name        TEXT NOT NULL,
        brand       TEXT NOT NULL DEFAULT '',
        unit_type   TEXT NOT NULL CHECK (unit_type IN ('litre', 'kg', 'piece', 'crate')),
        active      INTEGER NOT NULL DEFAULT 1,
        sort_order  INTEGER NOT NULL DEFAULT 0,
        updated_at  TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_products_sort_order ON products (sort_order, name)',
    );

    await db.execute('''
      CREATE TABLE IF NOT EXISTS customers (
        id          TEXT PRIMARY KEY,
        name        TEXT NOT NULL,
        phone       TEXT,
        type        TEXT NOT NULL CHECK (type IN ('hotel', 'dairy', 'shop', 'other')),
        active      INTEGER NOT NULL DEFAULT 1,
        updated_at  TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_customers_name ON customers (name)',
    );

    await db.execute('''
      CREATE TABLE IF NOT EXISTS daily_order_entries (
        id                TEXT PRIMARY KEY,
        date              TEXT NOT NULL,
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
      )
    ''');
    await db.execute('''
      CREATE UNIQUE INDEX IF NOT EXISTS uq_daily_order_original
      ON daily_order_entries (date, customer_id, product_id)
      WHERE correction_of_id IS NULL
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_daily_order_date ON daily_order_entries (date)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_daily_order_customer_date ON daily_order_entries (customer_id, date)',
    );

    await db.execute('''
      CREATE TABLE IF NOT EXISTS payments (
        id            TEXT PRIMARY KEY,
        customer_id   TEXT NOT NULL,
        date          TEXT NOT NULL,
        amount        REAL NOT NULL CHECK (amount > 0),
        note          TEXT,
        payment_type  TEXT NOT NULL CHECK (payment_type IN ('per_delivery', 'lump_sum')),
        created_at    TEXT NOT NULL,
        updated_at    TEXT NOT NULL,
        FOREIGN KEY (customer_id) REFERENCES customers(id)
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_payments_customer_date ON payments (customer_id, date DESC)',
    );

    await db.execute('''
      CREATE TABLE IF NOT EXISTS returns_breakage (
        id                TEXT PRIMARY KEY,
        date              TEXT NOT NULL,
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
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_returns_date ON returns_breakage (date DESC)',
    );

    await db.execute('''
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
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_meta (
        key    TEXT PRIMARY KEY,
        value  TEXT NOT NULL
      )
    ''');

    // Device ID generated once per install.
    final deviceId = _uuid.v4();
    await db.insert('sync_meta', {'key': 'device_id', 'value': deviceId});

    // Only seed fake sample rows when running without Supabase (.env).
    if (!SyncService.instance.isConfigured) {
      await _seedSampleData(db, deviceId);
    }
  }

  Future<String?> getMeta(String key) async {
    if (kIsWeb) return _webMeta[key];
    final db = await database;
    final rows = await db.query(
      'sync_meta',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String;
  }

  static const Set<String> _localOnlyMetaKeys = {'device_id', 'last_sync_at'};

  Future<void> setMeta(String key, String value) async {
    final now = IstDate.nowIsoUtc();
    final shouldSync = !_localOnlyMetaKeys.contains(key);
    if (kIsWeb) {
      _webMeta[key] = value;
      if (shouldSync) {
        _queueWebOutbox(
          'app_kv',
          key,
          'INSERT',
          {'key': key, 'value': value, 'updated_at': now},
          now,
        );
        unawaited(SyncService.instance.syncNow());
      }
      return;
    }
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert(
        'sync_meta',
        {'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      if (shouldSync) {
        await txn.insert('sync_outbox', {
          'table_name': 'app_kv',
          'record_id': key,
          'operation': 'INSERT',
          'payload_json': jsonEncode({
            'key': key,
            'value': value,
            'updated_at': now,
          }),
          'created_at': now,
        });
      }
    });
    if (shouldSync) {
      unawaited(SyncService.instance.syncNow());
    }
  }

  void _queueWebOutbox(String table, String recordId, String op, Map<String, Object?> payload, String now) {
    _webOutboxSeq++;
    _webOutbox.add({
      'seq': _webOutboxSeq,
      'table_name': table,
      'record_id': recordId,
      'operation': op,
      'payload_json': jsonEncode(payload),
      'created_at': now,
      'attempts': 0,
      'last_error': null,
      'synced_at': null,
    });
  }

  Future<List<Map<String, Object?>>> getPendingOutbox({int limit = 100}) async {
    if (kIsWeb) {
      return _webOutbox
          .where((e) => e['synced_at'] == null)
          .take(limit)
          .toList();
    }
    final db = await database;
    return db.query(
      'sync_outbox',
      where: 'synced_at IS NULL',
      orderBy: 'seq ASC',
      limit: limit,
    );
  }

  Future<int> getPendingOutboxCount() async {
    if (kIsWeb) {
      return _webOutbox.where((e) => e['synced_at'] == null).length;
    }
    final db = await database;
    final res = await db.rawQuery(
      'SELECT COUNT(*) AS cnt FROM sync_outbox WHERE synced_at IS NULL',
    );
    return (res.first['cnt'] as int?) ?? 0;
  }

  Future<void> markOutboxSynced(int seq, String syncedAt) async {
    if (kIsWeb) {
      final idx = _webOutbox.indexWhere((e) => e['seq'] == seq);
      if (idx != -1) {
        _webOutbox[idx]['synced_at'] = syncedAt;
        _webOutbox[idx]['last_error'] = null;
      }
      return;
    }
    final db = await database;
    await db.update(
      'sync_outbox',
      {'synced_at': syncedAt, 'last_error': null},
      where: 'seq = ?',
      whereArgs: [seq],
    );
  }

  Future<void> markOutboxError(int seq, String error) async {
    if (kIsWeb) {
      final idx = _webOutbox.indexWhere((e) => e['seq'] == seq);
      if (idx != -1) {
        _webOutbox[idx]['attempts'] = ((_webOutbox[idx]['attempts'] as int?) ?? 0) + 1;
        _webOutbox[idx]['last_error'] = error;
      }
      return;
    }
    final db = await database;
    await db.rawUpdate(
      'UPDATE sync_outbox SET attempts = attempts + 1, last_error = ? WHERE seq = ?',
      [error, seq],
    );
  }

  /// Merges rows pulled from Supabase into SQLite (or in-memory store on web).
  /// For `daily_order_entries`, append-only correction rows are never overwritten.
  Future<void> mergePulledRows(
    String table,
    List<Map<String, dynamic>> rows,
  ) async {
    if (kIsWeb) {
      for (final raw in rows) {
        final row = Map<String, Object?>.from(raw);
        if (table == 'products') {
          if (row['active'] is bool) row['active'] = (row['active'] as bool) ? 1 : 0;
          final p = Product.fromMap(row);
          final idx = _webProducts.indexWhere((e) => e.id == p.id);
          if (idx == -1) {
            _webProducts.add(p);
          } else {
            _webProducts[idx] = p;
          }
        } else if (table == 'customers') {
          if (row['active'] is bool) row['active'] = (row['active'] as bool) ? 1 : 0;
          final c = Customer.fromMap(row);
          final idx = _webCustomers.indexWhere((e) => e.id == c.id);
          if (idx == -1) {
            _webCustomers.add(c);
          } else {
            _webCustomers[idx] = c;
          }
        } else if (table == 'daily_order_entries') {
          if (row['delivered'] is bool) {
            row['delivered'] = (row['delivered'] as bool) ? 1 : 0;
          }
          final o = DailyOrderEntry.fromMap(row);
          final idx = _webOrders.indexWhere((e) => e.id == o.id);
          if (idx == -1) {
            _webOrders.add(o);
          } else if (o.correctionOfId == null) {
            _webOrders[idx] = o;
          }
        } else if (table == 'payments') {
          final pay = Payment.fromMap(row);
          final idx = _webPayments.indexWhere((e) => e.id == pay.id);
          if (idx == -1) {
            _webPayments.add(pay);
          } else {
            _webPayments[idx] = pay;
          }
        } else if (table == 'returns_breakage') {
          final ret = ReturnEntry.fromMap(row);
          final idx = _webReturns.indexWhere((e) => e.id == ret.id);
          if (idx == -1) {
            _webReturns.add(ret);
          } else if (ret.correctionOfId == null) {
            _webReturns[idx] = ret;
          }
        } else if (table == 'app_kv') {
          final k = row['key'] as String?;
          final v = row['value'] as String?;
          if (k != null && v != null && !_localOnlyMetaKeys.contains(k)) {
            _webMeta[k] = v;
          }
        }
      }
      return;
    }
    final db = await database;
    await db.transaction((txn) async {
      for (final raw in rows) {
        final row = Map<String, Object?>.from(raw);
        if (table == 'app_kv') {
          final k = row['key'] as String?;
          final v = row['value'] as String?;
          if (k != null && v != null && !_localOnlyMetaKeys.contains(k)) {
            await txn.insert(
              'sync_meta',
              {'key': k, 'value': v},
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
          continue;
        }
        if (table == 'products' || table == 'customers') {
          if (row['active'] is bool) row['active'] = (row['active'] as bool) ? 1 : 0;
        }
        if (table == 'daily_order_entries') {
          if (row['delivered'] is bool) {
            row['delivered'] = (row['delivered'] as bool) ? 1 : 0;
          }
          if (row['correction_of_id'] != null) {
            await txn.insert(
              table,
              row,
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
            continue;
          }
        }
        await txn.insert(
          table,
          row,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  /// Effective orders across a date range (for Share Table export).
  Future<List<DailyOrderEntry>> getEffectiveOrdersForRange(
    String startDate,
    String endDate, {
    String? customerId,
  }) async {
    if (kIsWeb) {
      await init();
      final filtered = _webOrders.where((e) {
        if (e.date.compareTo(startDate) < 0 || e.date.compareTo(endDate) > 0) {
          return false;
        }
        if (customerId != null && e.customerId != customerId) return false;
        return true;
      }).toList()
        ..sort((a, b) {
          final cmp = a.createdAt.compareTo(b.createdAt);
          return cmp != 0 ? cmp : a.id.compareTo(b.id);
        });
      final latest = <String, DailyOrderEntry>{};
      for (final e in filtered) {
        latest['${e.date}|${e.customerId}|${e.productId}'] = e;
      }
      return latest.values.toList();
    }
    final db = await database;
    final where = customerId == null
        ? 'date >= ? AND date <= ?'
        : 'date >= ? AND date <= ? AND customer_id = ?';
    final args = customerId == null
        ? [startDate, endDate]
        : [startDate, endDate, customerId];
    final rows = await db.query(
      'daily_order_entries',
      where: where,
      whereArgs: args,
      orderBy: 'created_at ASC, id ASC',
    );
    final latest = <String, DailyOrderEntry>{};
    for (final r in rows) {
      final e = DailyOrderEntry.fromMap(r);
      latest['${e.date}|${e.customerId}|${e.productId}'] = e;
    }
    return latest.values.toList();
  }

  /// Exports EVERYTHING stored in the local database (all 6 tables: products,
  /// customers, daily_order_entries, payments, returns_breakage, and sync_meta
  /// as app_kv) in the exact v2 format that `importFullBackup` restores.
  Future<String> exportFullDatabaseJson() async {
    final now = IstDate.nowIsoUtc();
    if (kIsWeb) {
      await init();
      final payload = {
        'app': 'DoodhSetu',
        'format_version': 2,
        'exported_at': now,
        'products': _webProducts
            .map((e) => {...e.toMap(), 'active': e.active})
            .toList(),
        'customers': _webCustomers
            .map((e) => {...e.toMap(), 'active': e.active})
            .toList(),
        'daily_order_entries': _webOrders
            .map((e) => {...e.toMap(), 'delivered': e.delivered})
            .toList(),
        'payments': _webPayments.map((e) => e.toMap()).toList(),
        'returns_breakage': _webReturns.map((e) => e.toMap()).toList(),
        'app_kv': _webMeta.entries
            .where((e) => !_localOnlyMetaKeys.contains(e.key))
            .map((e) => {'key': e.key, 'value': e.value, 'updated_at': now})
            .toList(),
      };
      return const JsonEncoder.withIndent('  ').convert(payload);
    }

    final db = await database;
    final products = await db.query('products');
    final customers = await db.query('customers');
    final orders = await db.query('daily_order_entries');
    final payments = await db.query('payments');
    final returns = await db.query('returns_breakage');
    final meta = await db.query('sync_meta');

    final payload = {
      'app': 'DoodhSetu',
      'format_version': 2,
      'exported_at': now,
      'products': products
          .map((r) => {...r, 'active': (r['active'] as int?) == 1})
          .toList(),
      'customers': customers
          .map((r) => {...r, 'active': (r['active'] as int?) == 1})
          .toList(),
      'daily_order_entries': orders
          .map((r) => {...r, 'delivered': (r['delivered'] as int?) == 1})
          .toList(),
      'payments': payments,
      'returns_breakage': returns,
      'app_kv': meta
          .where((r) => !_localOnlyMetaKeys.contains(r['key'] as String?))
          .map((r) => {
                'key': r['key'],
                'value': r['value'],
                'updated_at': now,
              })
          .toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Imports a full backup snapshot (format v2 with all tables, or v1 with
  /// `daily_order_entries` only).
  /// Restores products, customers, payments, returns, and `app_kv` settings,
  /// and imports order rows while skipping duplicate original entries.
  Future<({int inserted, int skipped})> importFullBackup(
    Map<String, dynamic> decoded,
  ) async {
    final products = (decoded['products'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    final customers = (decoded['customers'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    final payments = (decoded['payments'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    final returns = (decoded['returns_breakage'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    final appKv = (decoded['app_kv'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    final orders = (decoded['daily_order_entries'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();

    if (products.isNotEmpty) await mergePulledRows('products', products);
    if (customers.isNotEmpty) await mergePulledRows('customers', customers);
    if (payments.isNotEmpty) await mergePulledRows('payments', payments);
    if (returns.isNotEmpty) await mergePulledRows('returns_breakage', returns);
    if (appKv.isNotEmpty) await mergePulledRows('app_kv', appKv);

    final orderOutcome = await importOrderRows(orders);
    return (
      inserted: orderOutcome.inserted +
          products.length +
          customers.length +
          payments.length +
          returns.length +
          appKv.length,
      skipped: orderOutcome.skipped,
    );
  }

  /// Imports rows from a Share Table JSON snapshot.
  /// Skips and counts any row that would duplicate an existing original
  /// `(date, customer_id, product_id)` entry rather than overwriting it.
  Future<({int inserted, int skipped})> importOrderRows(
    List<Map<String, dynamic>> rows,
  ) async {
    int inserted = 0;
    int skipped = 0;
    final now = IstDate.nowIsoUtc();
    final deviceId = await getDeviceId();

    if (kIsWeb) {
      await init();
      for (final raw in rows) {
        final date = raw['date'] as String;
        final customerId = raw['customer_id'] as String;
        final productId = raw['product_id'] as String;
        final exists = _webOrders.any(
          (e) =>
              e.date == date &&
              e.customerId == customerId &&
              e.productId == productId &&
              e.correctionOfId == null,
        );
        if (exists) {
          skipped++;
          continue;
        }
        _webOrders.add(DailyOrderEntry(
          id: (raw['id'] as String?) ?? _uuid.v4(),
          date: date,
          customerId: customerId,
          productId: productId,
          quantity: (raw['quantity'] as num).toDouble(),
          unitType: (raw['unit_type'] as String?) ?? 'litre',
          delivered: raw['delivered'] == true || raw['delivered'] == 1,
          correctionOfId: null,
          deviceId: deviceId,
          createdAt: (raw['created_at'] as String?) ?? now,
          updatedAt: now,
        ));
        inserted++;
      }
      return (inserted: inserted, skipped: skipped);
    }

    final db = await database;
    await db.transaction((txn) async {
      for (final raw in rows) {
        final date = raw['date'] as String;
        final customerId = raw['customer_id'] as String;
        final productId = raw['product_id'] as String;
        final existing = await txn.query(
          'daily_order_entries',
          columns: ['id'],
          where:
              'date = ? AND customer_id = ? AND product_id = ? AND correction_of_id IS NULL',
          whereArgs: [date, customerId, productId],
          limit: 1,
        );
        if (existing.isNotEmpty) {
          skipped++;
          continue;
        }
        final entry = DailyOrderEntry(
          id: (raw['id'] as String?) ?? _uuid.v4(),
          date: date,
          customerId: customerId,
          productId: productId,
          quantity: (raw['quantity'] as num).toDouble(),
          unitType: (raw['unit_type'] as String?) ?? 'litre',
          delivered: raw['delivered'] == true || raw['delivered'] == 1,
          correctionOfId: null,
          deviceId: deviceId,
          createdAt: (raw['created_at'] as String?) ?? now,
          updatedAt: now,
        );
        await txn.insert('daily_order_entries', entry.toMap());
        await txn.insert('sync_outbox', {
          'table_name': 'daily_order_entries',
          'record_id': entry.id,
          'operation': 'INSERT',
          'payload_json': jsonEncode(entry.toMap()),
          'created_at': now,
        });
        inserted++;
      }
    });
    if (inserted > 0) unawaited(SyncService.instance.syncNow());
    return (inserted: inserted, skipped: skipped);
  }

  Future<String> getDeviceId() async {
    if (kIsWeb) return _webDeviceId;
    final db = await database;
    final rows = await db.query(
      'sync_meta',
      where: 'key = ?',
      whereArgs: ['device_id'],
      limit: 1,
    );
    if (rows.isNotEmpty) return rows.first['value'] as String;
    final newId = _uuid.v4();
    await db.insert('sync_meta', {'key': 'device_id', 'value': newId});
    return newId;
  }

  /// Sample starter data so the Register View can be verified immediately.
  /// All items can be edited or deactivated once Step 3 screens are added.
  Future<void> _seedSampleData(Database db, String deviceId) async {
    final now = IstDate.nowIsoUtc();
    final today = IstDate.today();
    final yesterday = IstDate.yesterday();

    final sampleProducts = [
      Product(id: _uuid.v4(), name: 'Milk / દૂધ', brand: 'Gold', unitType: 'piece', sortOrder: 1, updatedAt: now),
      Product(id: _uuid.v4(), name: 'Milk / દૂધ', brand: 'Taaza', unitType: 'piece', sortOrder: 2, updatedAt: now),
      Product(id: _uuid.v4(), name: 'Buttermilk / છાશ', brand: 'Plain', unitType: 'piece', sortOrder: 3, updatedAt: now),
      Product(id: _uuid.v4(), name: 'Dahi / દહીં', brand: 'Masti', unitType: 'piece', sortOrder: 4, updatedAt: now),
      Product(id: _uuid.v4(), name: 'Cow Milk / ગાય દૂધ', brand: 'Fresh', unitType: 'piece', sortOrder: 5, updatedAt: now),
      Product(id: _uuid.v4(), name: 'Milk Crate / ક્રેટ', brand: 'Full', unitType: 'piece', sortOrder: 6, updatedAt: now),
    ];

    for (final prod in sampleProducts) {
      await db.insert('products', prod.toMap());
    }

    final sampleCustomers = [
      Customer(id: _uuid.v4(), name: 'Shreeji Hotel / શ્રીજી હોટલ', type: 'hotel', updatedAt: now),
      Customer(id: _uuid.v4(), name: 'Patel Dairy / પટેલ ડેરી', type: 'dairy', updatedAt: now),
      Customer(id: _uuid.v4(), name: 'Ambika Tea / અંબિકા ટી', type: 'shop', updatedAt: now),
      Customer(id: _uuid.v4(), name: 'Khodiyar Parlor / ખોડિયાર', type: 'dairy', updatedAt: now),
      Customer(id: _uuid.v4(), name: 'Ganesh Provision / ગણેશ', type: 'shop', updatedAt: now),
      Customer(id: _uuid.v4(), name: 'Royal Palace / રોયલ હોટલ', type: 'hotel', updatedAt: now),
      Customer(id: _uuid.v4(), name: 'Uma Kirana / ઉમા કિરાણા', type: 'shop', updatedAt: now),
      Customer(id: _uuid.v4(), name: 'Surya Canteen / સૂર્ય કેન્ટીન', type: 'hotel', updatedAt: now),
    ];

    for (final cust in sampleCustomers) {
      await db.insert('customers', cust.toMap());
    }

    // Seed yesterday + today sample orders for visual verification of Register View.
    final yMatrix = <List<double>>[
      [12, 6, 8, 2, 0, 1],
      [20, 10, 15, 5, 4, 2],
      [6, 4, 5, 1, 0, 0],
      [15, 8, 12, 4, 2, 1],
      [4, 2, 6, 1, 0, 0],
      [18, 12, 10, 3, 2, 2],
      [3, 3, 4, 0.5, 0, 0],
      [10, 5, 8, 2, 1, 1],
    ];
    final tMatrix = <List<double>>[
      [14, 6, 10, 2, 0, 1],
      [22, 10, 15, 6, 4, 2],
      [6, 4, 5, 1, 0, 0],
      [16, 8, 12, 4, 2, 1],
      [5, 2, 6, 1, 0, 0],
      [20, 12, 12, 3, 2, 2],
      [3, 3, 4, 0.5, 0, 0],
      [0, 0, 0, 0, 0, 0], // one pending customer to test prefill from yesterday
    ];

    Future<void> insertMatrix(String date, List<List<double>> matrix, {bool allDelivered = false}) async {
      for (var r = 0; r < sampleCustomers.length; r++) {
        for (var c = 0; c < sampleProducts.length; c++) {
          final qty = matrix[r][c];
          if (qty <= 0) continue;
          final entry = DailyOrderEntry(
            id: _uuid.v4(),
            date: date,
            customerId: sampleCustomers[r].id,
            productId: sampleProducts[c].id,
            quantity: qty,
            unitType: sampleProducts[c].unitType,
            delivered: allDelivered || r < 3,
            deviceId: deviceId,
            createdAt: now,
            updatedAt: now,
          );
          await db.insert('daily_order_entries', entry.toMap());
        }
      }
    }

    await insertMatrix(yesterday, yMatrix, allDelivered: true);
    await insertMatrix(today, tMatrix, allDelivered: false);
  }

  Future<List<Product>> getActiveProducts() async {
    if (kIsWeb) {
      await init();
      final list = _webProducts.where((p) => p.active).toList()
        ..sort((a, b) {
          final cmp = a.sortOrder.compareTo(b.sortOrder);
          return cmp != 0 ? cmp : a.name.compareTo(b.name);
        });
      return list;
    }
    final db = await database;
    final rows = await db.query(
      'products',
      where: 'active = 1',
      orderBy: 'sort_order ASC, name ASC',
    );
    return rows.map(Product.fromMap).toList();
  }

  /// Exact photo ledger order for known customers (`bbbb0000-...-0001`..`0027`),
  /// followed by any newly added customers alphabetically.
  static int _customerSortCompare(Customer a, Customer b) {
    const prefix = 'bbbb0000-0000-0000-0000-';
    final aPhoto = a.id.startsWith(prefix);
    final bPhoto = b.id.startsWith(prefix);
    if (aPhoto && bPhoto) return a.id.compareTo(b.id);
    if (aPhoto) return -1;
    if (bPhoto) return 1;
    return a.name.compareTo(b.name);
  }

  Future<List<Customer>> getActiveCustomers() async {
    if (kIsWeb) {
      await init();
      final list = _webCustomers.where((c) => c.active).toList()
        ..sort(_customerSortCompare);
      return list;
    }
    final db = await database;
    final rows = await db.query(
      'customers',
      where: 'active = 1',
      orderBy: 'id ASC, name ASC',
    );
    return rows.map(Customer.fromMap).toList()..sort(_customerSortCompare);
  }

  Future<List<Customer>> getAllCustomers() async {
    if (kIsWeb) {
      await init();
      final list = List<Customer>.from(_webCustomers)
        ..sort((a, b) {
          if (a.active != b.active) return a.active ? -1 : 1;
          return _customerSortCompare(a, b);
        });
      return list;
    }
    final db = await database;
    final rows = await db.query(
      'customers',
      orderBy: 'active DESC, id ASC, name ASC',
    );
    return rows.map(Customer.fromMap).toList()
      ..sort((a, b) {
        if (a.active != b.active) return a.active ? -1 : 1;
        return _customerSortCompare(a, b);
      });
  }

  Future<void> saveCustomer({
    String? id,
    required String name,
    String? phone,
    required String type,
    bool active = true,
  }) async {
    final now = IstDate.nowIsoUtc();
    final isNew = id == null;
    final customer = Customer(
      id: id ?? _uuid.v4(),
      name: name.trim(),
      phone: (phone?.trim().isEmpty ?? true) ? null : phone!.trim(),
      type: type,
      active: active,
      updatedAt: now,
    );
    if (kIsWeb) {
      await init();
      final idx = _webCustomers.indexWhere((c) => c.id == customer.id);
      if (idx == -1) {
        _webCustomers.add(customer);
      } else {
        _webCustomers[idx] = customer;
      }
      _queueWebOutbox('customers', customer.id, isNew ? 'INSERT' : 'UPDATE', customer.toMap(), now);
      unawaited(SyncService.instance.syncNow());
      return;
    }
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert(
        'customers',
        customer.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.insert('sync_outbox', {
        'table_name': 'customers',
        'record_id': customer.id,
        'operation': isNew ? 'INSERT' : 'UPDATE',
        'payload_json': jsonEncode(customer.toMap()),
        'created_at': now,
      });
    });
    unawaited(SyncService.instance.syncNow());
  }

  Future<List<Product>> getAllProducts() async {
    if (kIsWeb) {
      await init();
      final list = List<Product>.from(_webProducts)
        ..sort((a, b) {
          if (a.active != b.active) return a.active ? -1 : 1;
          final cmp = a.sortOrder.compareTo(b.sortOrder);
          return cmp != 0 ? cmp : a.name.compareTo(b.name);
        });
      return list;
    }
    final db = await database;
    final rows = await db.query(
      'products',
      orderBy: 'active DESC, sort_order ASC, name ASC',
    );
    return rows.map(Product.fromMap).toList();
  }

  Future<void> saveProduct({
    String? id,
    required String name,
    required String brand,
    required String unitType,
    bool active = true,
    int? sortOrder,
  }) async {
    final now = IstDate.nowIsoUtc();
    final isNew = id == null;
    final productId = id ?? _uuid.v4();
    if (kIsWeb) {
      await init();
      final order = sortOrder ?? (_webProducts.length + 1);
      final product = Product(
        id: productId,
        name: name.trim(),
        brand: brand.trim(),
        unitType: unitType,
        active: active,
        sortOrder: order,
        updatedAt: now,
      );
      final idx = _webProducts.indexWhere((p) => p.id == product.id);
      if (idx == -1) {
        _webProducts.add(product);
      } else {
        _webProducts[idx] = product;
      }
      _queueWebOutbox('products', product.id, isNew ? 'INSERT' : 'UPDATE', product.toMap(), now);
      unawaited(SyncService.instance.syncNow());
      return;
    }
    final db = await database;
    await db.transaction((txn) async {
      int order = sortOrder ?? 0;
      if (sortOrder == null && isNew) {
        final res = await txn.rawQuery(
          'SELECT COALESCE(MAX(sort_order), 0) + 1 AS next_order FROM products',
        );
        order = (res.first['next_order'] as int?) ?? 1;
      }
      final product = Product(
        id: productId,
        name: name.trim(),
        brand: brand.trim(),
        unitType: unitType,
        active: active,
        sortOrder: order,
        updatedAt: now,
      );
      await txn.insert(
        'products',
        product.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.insert('sync_outbox', {
        'table_name': 'products',
        'record_id': product.id,
        'operation': isNew ? 'INSERT' : 'UPDATE',
        'payload_json': jsonEncode(product.toMap()),
        'created_at': now,
      });
    });
    unawaited(SyncService.instance.syncNow());
  }

  Future<List<Payment>> getPaymentsForCustomer(String customerId) async {
    if (kIsWeb) {
      await init();
      final list = _webPayments
          .where((p) => p.customerId == customerId)
          .toList()
        ..sort((a, b) {
          final cmp = b.date.compareTo(a.date);
          return cmp != 0 ? cmp : b.createdAt.compareTo(a.createdAt);
        });
      return list;
    }
    final db = await database;
    final rows = await db.query(
      'payments',
      where: 'customer_id = ?',
      whereArgs: [customerId],
      orderBy: 'date DESC, created_at DESC',
    );
    return rows.map(Payment.fromMap).toList();
  }

  Future<Map<String, Payment>> getLastPaymentsByCustomer() async {
    if (kIsWeb) {
      await init();
      final sorted = List<Payment>.from(_webPayments)
        ..sort((a, b) {
          final cmp = b.date.compareTo(a.date);
          return cmp != 0 ? cmp : b.createdAt.compareTo(a.createdAt);
        });
      final map = <String, Payment>{};
      for (final p in sorted) {
        map.putIfAbsent(p.customerId, () => p);
      }
      return map;
    }
    final db = await database;
    final rows = await db.query(
      'payments',
      orderBy: 'date DESC, created_at DESC',
    );
    final map = <String, Payment>{};
    for (final r in rows) {
      final p = Payment.fromMap(r);
      map.putIfAbsent(p.customerId, () => p);
    }
    return map;
  }

  /// Marks a `[PENDING]` payment entry as Paid by stripping the `[PENDING]` tag.
  Future<void> markPaymentPaid(String paymentId) async {
    final now = IstDate.nowIsoUtc();
    String stripTag(String? note) {
      if (note == null) return 'Paid';
      final cleaned = note.startsWith('[PENDING]')
          ? note.substring('[PENDING]'.length).trim()
          : note.trim();
      return cleaned.isEmpty ? 'Paid' : cleaned;
    }

    if (kIsWeb) {
      await init();
      final idx = _webPayments.indexWhere((p) => p.id == paymentId);
      if (idx == -1) return;
      final old = _webPayments[idx];
      final updated = Payment(
        id: old.id,
        customerId: old.customerId,
        date: old.date,
        amount: old.amount,
        note: stripTag(old.note),
        paymentType: old.paymentType,
        createdAt: old.createdAt,
        updatedAt: now,
      );
      _webPayments[idx] = updated;
      _queueWebOutbox('payments', updated.id, 'UPDATE', updated.toMap(), now);
      unawaited(SyncService.instance.syncNow());
      return;
    }

    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'payments',
        where: 'id = ?',
        whereArgs: [paymentId],
        limit: 1,
      );
      if (rows.isEmpty) return;
      final old = Payment.fromMap(rows.first);
      final updated = Payment(
        id: old.id,
        customerId: old.customerId,
        date: old.date,
        amount: old.amount,
        note: stripTag(old.note),
        paymentType: old.paymentType,
        createdAt: old.createdAt,
        updatedAt: now,
      );
      await txn.update(
        'payments',
        updated.toMap(),
        where: 'id = ?',
        whereArgs: [paymentId],
      );
      await txn.insert('sync_outbox', {
        'table_name': 'payments',
        'record_id': updated.id,
        'operation': 'UPDATE',
        'payload_json': jsonEncode(updated.toMap()),
        'created_at': now,
      });
    });
    unawaited(SyncService.instance.syncNow());
  }

  /// Sets (creates or updates) the single daily `Jama` (paid) entry for a
  /// customer on a given date, synced live with the `payments` table.
  Future<void> setDailyJama({
    required String customerId,
    required String date,
    required double amount,
  }) async {
    final now = IstDate.nowIsoUtc();
    if (kIsWeb) {
      await init();
      final idx = _webPayments.indexWhere(
        (p) =>
            p.customerId == customerId &&
            p.date == date &&
            !(p.note ?? '').startsWith('[PENDING]'),
      );
      if (amount <= 0) {
        if (idx != -1) _webPayments.removeAt(idx);
        return;
      }
      if (idx != -1) {
        final old = _webPayments[idx];
        final updated = Payment(
          id: old.id,
          customerId: customerId,
          date: date,
          amount: amount,
          note: 'Jama',
          paymentType: 'per_delivery',
          createdAt: old.createdAt,
          updatedAt: now,
        );
        _webPayments[idx] = updated;
        _queueWebOutbox('payments', updated.id, 'UPDATE', updated.toMap(), now);
      } else {
        final created = Payment(
          id: _uuid.v4(),
          customerId: customerId,
          date: date,
          amount: amount,
          note: 'Jama',
          paymentType: 'per_delivery',
          createdAt: now,
          updatedAt: now,
        );
        _webPayments.add(created);
        _queueWebOutbox('payments', created.id, 'INSERT', created.toMap(), now);
      }
      unawaited(SyncService.instance.syncNow());
      return;
    }

    final db = await database;
    await db.transaction((txn) async {
      final existing = await txn.query(
        'payments',
        where:
            "customer_id = ? AND date = ? AND (note IS NULL OR note NOT LIKE '[PENDING]%')",
        whereArgs: [customerId, date],
        orderBy: 'created_at ASC',
        limit: 1,
      );
      if (amount <= 0) {
        for (final row in existing) {
          final id = row['id'] as String;
          await txn.delete('payments', where: 'id = ?', whereArgs: [id]);
          await txn.insert('sync_outbox', {
            'table_name': 'payments',
            'record_id': id,
            'operation': 'DELETE',
            'payload_json': jsonEncode({'id': id}),
            'created_at': now,
          });
        }
        return;
      }
      if (existing.isNotEmpty) {
        final old = Payment.fromMap(existing.first);
        final updated = Payment(
          id: old.id,
          customerId: customerId,
          date: date,
          amount: amount,
          note: 'Jama',
          paymentType: 'per_delivery',
          createdAt: old.createdAt,
          updatedAt: now,
        );
        await txn.update(
          'payments',
          updated.toMap(),
          where: 'id = ?',
          whereArgs: [old.id],
        );
        await txn.insert('sync_outbox', {
          'table_name': 'payments',
          'record_id': updated.id,
          'operation': 'UPDATE',
          'payload_json': jsonEncode(updated.toMap()),
          'created_at': now,
        });
      } else {
        final created = Payment(
          id: _uuid.v4(),
          customerId: customerId,
          date: date,
          amount: amount,
          note: 'Jama',
          paymentType: 'per_delivery',
          createdAt: now,
          updatedAt: now,
        );
        await txn.insert('payments', created.toMap());
        await txn.insert('sync_outbox', {
          'table_name': 'payments',
          'record_id': created.id,
          'operation': 'INSERT',
          'payload_json': jsonEncode(created.toMap()),
          'created_at': now,
        });
      }
    });
    unawaited(SyncService.instance.syncNow());
  }

  /// Sum of non-pending `Jama` payments for one customer on one date.
  Future<double> getDailyJamaForCustomer(String customerId, String date) async {
    final list = await getPaymentsForRange(date, date);
    return list
        .where((p) =>
            p.customerId == customerId &&
            !(p.note ?? '').startsWith('[PENDING]'))
        .fold<double>(0, (s, p) => s + p.amount);
  }

  /// Returns total `[PENDING]` amount per customer ONLY for entries dated
  /// on or before [upToDate], so newer pending amounts never leak backward
  /// onto older dates.
  Future<Map<String, double>> getPendingByCustomerUpToDate(
    String upToDate,
  ) async {
    bool isPendingNote(String? note) => (note ?? '').startsWith('[PENDING]');
    if (kIsWeb) {
      await init();
      final map = <String, double>{};
      for (final p in _webPayments) {
        if (!isPendingNote(p.note)) continue;
        if (p.date.compareTo(upToDate) > 0) continue;
        map[p.customerId] = (map[p.customerId] ?? 0) + p.amount;
      }
      return map;
    }
    final db = await database;
    final rows = await db.query(
      'payments',
      columns: ['customer_id', 'amount', 'note'],
      where: "date <= ? AND note LIKE '[PENDING]%'",
      whereArgs: [upToDate],
    );
    final map = <String, double>{};
    for (final r in rows) {
      final cid = r['customer_id'] as String;
      final amt = ((r['amount'] as num?) ?? 0).toDouble();
      map[cid] = (map[cid] ?? 0) + amt;
    }
    return map;
  }

  Future<Map<String, ({double received, double pending})>>
      getPaymentBreakdownByCustomer() async {
    bool isPendingNote(String? note) => (note ?? '').startsWith('[PENDING]');
    if (kIsWeb) {
      await init();
      final map = <String, ({double received, double pending})>{};
      for (final p in _webPayments) {
        final cur = map[p.customerId] ?? (received: 0.0, pending: 0.0);
        map[p.customerId] = isPendingNote(p.note)
            ? (received: cur.received, pending: cur.pending + p.amount)
            : (received: cur.received + p.amount, pending: cur.pending);
      }
      return map;
    }
    final db = await database;
    final rows = await db.query('payments', columns: ['customer_id', 'amount', 'note']);
    final map = <String, ({double received, double pending})>{};
    for (final r in rows) {
      final cid = r['customer_id'] as String;
      final amt = ((r['amount'] as num?) ?? 0).toDouble();
      final cur = map[cid] ?? (received: 0.0, pending: 0.0);
      map[cid] = isPendingNote(r['note'] as String?)
          ? (received: cur.received, pending: cur.pending + amt)
          : (received: cur.received + amt, pending: cur.pending);
    }
    return map;
  }

  Future<Map<String, double>> getPaymentTotalsByCustomer() async {
    if (kIsWeb) {
      await init();
      final totals = <String, double>{};
      for (final p in _webPayments) {
        totals[p.customerId] = (totals[p.customerId] ?? 0) + p.amount;
      }
      return totals;
    }
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT customer_id, SUM(amount) AS total FROM payments GROUP BY customer_id',
    );
    return {
      for (final r in rows)
        r['customer_id'] as String: ((r['total'] as num?) ?? 0).toDouble(),
    };
  }

  Future<void> addPayment({
    required String customerId,
    required String date,
    required double amount,
    required String paymentType,
    String? note,
  }) async {
    final now = IstDate.nowIsoUtc();
    final payment = Payment(
      id: _uuid.v4(),
      customerId: customerId,
      date: date,
      amount: amount,
      note: (note?.trim().isEmpty ?? true) ? null : note!.trim(),
      paymentType: paymentType,
      createdAt: now,
      updatedAt: now,
    );
    if (kIsWeb) {
      await init();
      _webPayments.add(payment);
      _queueWebOutbox('payments', payment.id, 'INSERT', payment.toMap(), now);
      unawaited(SyncService.instance.syncNow());
      return;
    }
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert('payments', payment.toMap());
      await txn.insert('sync_outbox', {
        'table_name': 'payments',
        'record_id': payment.id,
        'operation': 'INSERT',
        'payload_json': jsonEncode(payment.toMap()),
        'created_at': now,
      });
    });
    unawaited(SyncService.instance.syncNow());
  }

  Future<List<ReturnEntry>> getRecentReturns({int limit = 50}) async {
    if (kIsWeb) {
      await init();
      final list = List<ReturnEntry>.from(_webReturns)
        ..sort((a, b) {
          final cmp = b.date.compareTo(a.date);
          return cmp != 0 ? cmp : b.createdAt.compareTo(a.createdAt);
        });
      return list.take(limit).toList();
    }
    final db = await database;
    final rows = await db.query(
      'returns_breakage',
      orderBy: 'date DESC, created_at DESC',
      limit: limit,
    );
    return rows.map(ReturnEntry.fromMap).toList();
  }

  Future<List<Payment>> getPaymentsForRange(
    String startDate,
    String endDate,
  ) async {
    if (kIsWeb) {
      await init();
      return _webPayments
          .where((p) =>
              p.date.compareTo(startDate) >= 0 &&
              p.date.compareTo(endDate) <= 0)
          .toList();
    }
    final db = await database;
    final rows = await db.query(
      'payments',
      where: 'date >= ? AND date <= ?',
      whereArgs: [startDate, endDate],
      orderBy: 'date DESC, created_at DESC',
    );
    return rows.map(Payment.fromMap).toList();
  }

  Future<List<ReturnEntry>> getReturnsForRange(
    String startDate,
    String endDate,
  ) async {
    if (kIsWeb) {
      await init();
      return _webReturns
          .where((r) =>
              r.date.compareTo(startDate) >= 0 &&
              r.date.compareTo(endDate) <= 0)
          .toList();
    }
    final db = await database;
    final rows = await db.query(
      'returns_breakage',
      where: 'date >= ? AND date <= ?',
      whereArgs: [startDate, endDate],
      orderBy: 'date DESC, created_at DESC',
    );
    return rows.map(ReturnEntry.fromMap).toList();
  }

  Future<void> addReturnEntry({
    required String date,
    required String productId,
    String? customerId,
    required double quantity,
    required String reason,
  }) async {
    final now = IstDate.nowIsoUtc();
    final entry = ReturnEntry(
      id: _uuid.v4(),
      date: date,
      productId: productId,
      customerId: customerId,
      quantity: quantity,
      reason: reason.trim(),
      correctionOfId: null,
      createdAt: now,
      updatedAt: now,
    );
    if (kIsWeb) {
      await init();
      _webReturns.add(entry);
      _queueWebOutbox('returns_breakage', entry.id, 'INSERT', entry.toMap(), now);
      unawaited(SyncService.instance.syncNow());
      return;
    }
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert('returns_breakage', entry.toMap());
      await txn.insert('sync_outbox', {
        'table_name': 'returns_breakage',
        'record_id': entry.id,
        'operation': 'INSERT',
        'payload_json': jsonEncode(entry.toMap()),
        'created_at': now,
      });
    });
    unawaited(SyncService.instance.syncNow());
  }

  /// Resolves append-only corrections so each (customer_id, product_id) returns
  /// the latest row by (created_at, id) for the given date.
  Future<List<DailyOrderEntry>> getEffectiveOrdersForDate(String date) async {
    if (kIsWeb) {
      await init();
      final rows = _webOrders.where((e) => e.date == date).toList()
        ..sort((a, b) {
          final cmp = a.createdAt.compareTo(b.createdAt);
          return cmp != 0 ? cmp : a.id.compareTo(b.id);
        });
      final latestByKey = <String, DailyOrderEntry>{};
      for (final entry in rows) {
        latestByKey['${entry.customerId}|${entry.productId}'] = entry;
      }
      return latestByKey.values.toList();
    }
    final db = await database;
    final rows = await db.query(
      'daily_order_entries',
      where: 'date = ?',
      whereArgs: [date],
      orderBy: 'created_at ASC, id ASC',
    );
    final latestByKey = <String, DailyOrderEntry>{};
    for (final row in rows) {
      final entry = DailyOrderEntry.fromMap(row);
      latestByKey['${entry.customerId}|${entry.productId}'] = entry;
    }
    return latestByKey.values.toList();
  }

  /// Returns a map of productId -> effective DailyOrderEntry for one customer & date.
  Future<Map<String, DailyOrderEntry>> getEffectiveOrdersForCustomerDate(
    String customerId,
    String date,
  ) async {
    if (kIsWeb) {
      await init();
      final rows = _webOrders
          .where((e) => e.customerId == customerId && e.date == date)
          .toList()
        ..sort((a, b) {
          final cmp = a.createdAt.compareTo(b.createdAt);
          return cmp != 0 ? cmp : a.id.compareTo(b.id);
        });
      final latestByProduct = <String, DailyOrderEntry>{};
      for (final entry in rows) {
        latestByProduct[entry.productId] = entry;
      }
      return latestByProduct;
    }
    final db = await database;
    final rows = await db.query(
      'daily_order_entries',
      where: 'customer_id = ? AND date = ?',
      whereArgs: [customerId, date],
      orderBy: 'created_at ASC, id ASC',
    );
    final latestByProduct = <String, DailyOrderEntry>{};
    for (final row in rows) {
      final entry = DailyOrderEntry.fromMap(row);
      latestByProduct[entry.productId] = entry;
    }
    return latestByProduct;
  }

  /// Saves all product quantities for a single customer + date.
  /// - Today/future: upserts the original row in-place.
  /// - Past date: inserts an append-only correction row referencing
  ///   `correction_of_id` (matching Postgres day-close trigger).
  /// Also queues each write in `sync_outbox`.
  Future<void> saveCustomerOrders({
    required String date,
    required String customerId,
    required List<Product> products,
    required Map<String, double> quantities,
    required bool delivered,
  }) async {
    if (kIsWeb) {
      await init();
      final now = IstDate.nowIsoUtc();
      final isPast = IstDate.isPastDate(date);
      for (final product in products) {
        final qty = quantities[product.id] ?? 0;
        final origIdx = _webOrders.indexWhere(
          (e) =>
              e.date == date &&
              e.customerId == customerId &&
              e.productId == product.id &&
              e.correctionOfId == null,
        );
        final matching = _webOrders
            .where((e) =>
                e.date == date &&
                e.customerId == customerId &&
                e.productId == product.id)
            .toList()
          ..sort((a, b) {
            final cmp = b.createdAt.compareTo(a.createdAt);
            return cmp != 0 ? cmp : b.id.compareTo(a.id);
          });

        if (origIdx == -1 && qty <= 0) continue;

        if (isPast) {
          if (matching.isEmpty) {
            // Allow adding a new product entry on yesterday / any past day.
            if (qty <= 0) continue;
            final entry = DailyOrderEntry(
              id: _uuid.v4(),
              date: date,
              customerId: customerId,
              productId: product.id,
              quantity: qty,
              unitType: product.unitType,
              delivered: delivered,
              correctionOfId: null,
              deviceId: _webDeviceId,
              createdAt: now,
              updatedAt: now,
            );
            _webOrders.add(entry);
            _queueWebOutbox('daily_order_entries', entry.id, 'INSERT', entry.toMap(), now);
            continue;
          }
          final prev = matching.first;
          if (prev.quantity == qty && prev.delivered == delivered) continue;
          final corr = DailyOrderEntry(
            id: _uuid.v4(),
            date: date,
            customerId: customerId,
            productId: product.id,
            quantity: qty,
            unitType: product.unitType,
            delivered: delivered,
            correctionOfId: origIdx != -1 ? _webOrders[origIdx].id : prev.id,
            deviceId: _webDeviceId,
            createdAt: now,
            updatedAt: now,
          );
          _webOrders.add(corr);
          _queueWebOutbox('daily_order_entries', corr.id, 'INSERT', corr.toMap(), now);
        } else {
          if (origIdx != -1) {
            final orig = _webOrders[origIdx];
            final upd = DailyOrderEntry(
              id: orig.id,
              date: orig.date,
              customerId: orig.customerId,
              productId: orig.productId,
              quantity: qty,
              unitType: product.unitType,
              delivered: delivered,
              correctionOfId: null,
              deviceId: _webDeviceId,
              createdAt: orig.createdAt,
              updatedAt: now,
            );
            _webOrders[origIdx] = upd;
            _queueWebOutbox('daily_order_entries', upd.id, 'UPDATE', upd.toMap(), now);
          } else if (qty > 0) {
            final entry = DailyOrderEntry(
              id: _uuid.v4(),
              date: date,
              customerId: customerId,
              productId: product.id,
              quantity: qty,
              unitType: product.unitType,
              delivered: delivered,
              correctionOfId: null,
              deviceId: _webDeviceId,
              createdAt: now,
              updatedAt: now,
            );
            _webOrders.add(entry);
            _queueWebOutbox('daily_order_entries', entry.id, 'INSERT', entry.toMap(), now);
          }
        }
      }
      unawaited(SyncService.instance.syncNow());
      return;
    }
    final db = await database;
    final deviceId = await getDeviceId();
    final now = IstDate.nowIsoUtc();
    final isPast = IstDate.isPastDate(date);

    await db.transaction((txn) async {
      for (final product in products) {
        final qty = quantities[product.id] ?? 0;

        // Check if an original row already exists.
        final existingOrigRows = await txn.query(
          'daily_order_entries',
          where: 'date = ? AND customer_id = ? AND product_id = ? AND correction_of_id IS NULL',
          whereArgs: [date, customerId, product.id],
          limit: 1,
        );

        // Latest effective row (might be a correction).
        final latestRows = await txn.query(
          'daily_order_entries',
          where: 'date = ? AND customer_id = ? AND product_id = ?',
          whereArgs: [date, customerId, product.id],
          orderBy: 'created_at DESC, id DESC',
          limit: 1,
        );

        if (existingOrigRows.isEmpty && qty <= 0) {
          // Nothing existed and user left it 0 — skip.
          continue;
        }

        if (isPast) {
          // Skip if unchanged from latest.
          if (latestRows.isNotEmpty) {
            final prev = DailyOrderEntry.fromMap(latestRows.first);
            if (prev.quantity == qty && prev.delivered == delivered) continue;
            final correction = DailyOrderEntry(
              id: _uuid.v4(),
              date: date,
              customerId: customerId,
              productId: product.id,
              quantity: qty,
              unitType: product.unitType,
              delivered: delivered,
              correctionOfId: existingOrigRows.isNotEmpty
                  ? existingOrigRows.first['id'] as String
                  : prev.id,
              deviceId: deviceId,
              createdAt: now,
              updatedAt: now,
            );
            await txn.insert('daily_order_entries', correction.toMap());
            await txn.insert('sync_outbox', {
              'table_name': 'daily_order_entries',
              'record_id': correction.id,
              'operation': 'INSERT',
              'payload_json': jsonEncode(correction.toMap()),
              'created_at': now,
            });
          } else {
            // Allow adding a brand-new product entry on yesterday / any past day
            // locally so edits like "add 10 pieces to yesterday" always work.
            if (qty <= 0) continue;
            final entry = DailyOrderEntry(
              id: _uuid.v4(),
              date: date,
              customerId: customerId,
              productId: product.id,
              quantity: qty,
              unitType: product.unitType,
              delivered: delivered,
              correctionOfId: null,
              deviceId: deviceId,
              createdAt: now,
              updatedAt: now,
            );
            await txn.insert('daily_order_entries', entry.toMap());
            await txn.insert('sync_outbox', {
              'table_name': 'daily_order_entries',
              'record_id': entry.id,
              'operation': 'INSERT',
              'payload_json': jsonEncode(entry.toMap()),
              'created_at': now,
            });
          }
        } else {
          if (existingOrigRows.isNotEmpty) {
            final orig = DailyOrderEntry.fromMap(existingOrigRows.first);
            if (orig.quantity == qty && orig.delivered == delivered) continue;
            final updated = DailyOrderEntry(
              id: orig.id,
              date: orig.date,
              customerId: orig.customerId,
              productId: orig.productId,
              quantity: qty,
              unitType: product.unitType,
              delivered: delivered,
              correctionOfId: null,
              deviceId: deviceId,
              createdAt: orig.createdAt,
              updatedAt: now,
            );
            await txn.update(
              'daily_order_entries',
              updated.toMap(),
              where: 'id = ?',
              whereArgs: [orig.id],
            );
            await txn.insert('sync_outbox', {
              'table_name': 'daily_order_entries',
              'record_id': updated.id,
              'operation': 'UPDATE',
              'payload_json': jsonEncode(updated.toMap()),
              'created_at': now,
            });
          } else if (qty > 0) {
            final entry = DailyOrderEntry(
              id: _uuid.v4(),
              date: date,
              customerId: customerId,
              productId: product.id,
              quantity: qty,
              unitType: product.unitType,
              delivered: delivered,
              correctionOfId: null,
              deviceId: deviceId,
              createdAt: now,
              updatedAt: now,
            );
            await txn.insert('daily_order_entries', entry.toMap());
            await txn.insert('sync_outbox', {
              'table_name': 'daily_order_entries',
              'record_id': entry.id,
              'operation': 'INSERT',
              'payload_json': jsonEncode(entry.toMap()),
              'created_at': now,
            });
          }
        }
      }
    });
    unawaited(SyncService.instance.syncNow());
  }
}
```

---
## lib/data/sync_service.dart
```dart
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
```
