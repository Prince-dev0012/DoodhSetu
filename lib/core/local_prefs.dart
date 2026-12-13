import 'dart:convert';

import '../data/local_db.dart';

/// Stores UI-level defaults (per-product piece price and per-customer payment
/// preference) inside `sync_meta` so existing Supabase tables stay unchanged.
/// Editing a price or preference never modifies historical orders or payments.
class LocalPrefs {
  LocalPrefs._();

  static const _pricesKey = 'product_prices';
  static const _custPayTypeKey = 'customer_pay_types';

  static Future<Map<String, double>> getProductPrices() async {
    final raw = await LocalDb.instance.getMeta(_pricesKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map(
        (k, v) => MapEntry(k, (v as num).toDouble()),
      );
    } catch (_) {
      return {};
    }
  }

  static Future<void> setProductPrice(String productId, double price) async {
    final map = await getProductPrices();
    if (price <= 0) {
      map.remove(productId);
    } else {
      map[productId] = price;
    }
    await LocalDb.instance.setMeta(_pricesKey, jsonEncode(map));
  }

  // Per-customer, per-product negotiated price (not shown in main table)
  static const _custProdPricesPrefix = 'cust_prod_prices_';

  static Future<Map<String, double>> getCustomerProductPrices(
    String customerId,
  ) async {
    final raw =
        await LocalDb.instance.getMeta('$_custProdPricesPrefix$customerId');
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, (v as num).toDouble()));
    } catch (_) {
      return {};
    }
  }

  static Future<void> setCustomerProductPrice(
    String customerId,
    String productId,
    double price,
  ) async {
    final map = await getCustomerProductPrices(customerId);
    if (price <= 0) {
      map.remove(productId);
    } else {
      map[productId] = price;
    }
    await LocalDb.instance.setMeta(
      '$_custProdPricesPrefix$customerId',
      jsonEncode(map),
    );
  }

  static Future<Map<String, String>> getCustomerPayTypes() async {
    final raw = await LocalDb.instance.getMeta(_custPayTypeKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, v.toString()));
    } catch (_) {
      return {};
    }
  }

  static Future<void> setCustomerPayType(String customerId, String type) async {
    final map = await getCustomerPayTypes();
    map[customerId] = type;
    await LocalDb.instance.setMeta(_custPayTypeKey, jsonEncode(map));
  }

  // ---------------------------------------------------------------------------
  // Dealers (completely separate from customers)
  // ---------------------------------------------------------------------------
  static const _dealersKey = 'dealers_list';
  static const _dealerDayPrefix = 'dealer_day_';
  static const _manualRowsPrefix = 'ledger_manual_';

  static const List<Map<String, String>> defaultDealers = [
    {'id': 'd-rajhansh', 'name': 'Rajhansh / રાજહંશ'},
    {'id': 'd-gold', 'name': 'Gold / ગોલ્ડ'},
    {'id': 'd-tt', 'name': 'T.T.'},
    {'id': 'd-suvarna', 'name': 'Suvarna / સુવર્ણ'},
    {'id': 'd-dp', 'name': 'D.P. / ડી.પી.'},
    {'id': 'd-gira', 'name': 'Gira / ગિરા'},
  ];

  static Future<List<Map<String, String>>> getDealers() async {
    final raw = await LocalDb.instance.getMeta(_dealersKey);
    if (raw == null || raw.isEmpty) {
      return defaultDealers.map((e) => Map<String, String>.from(e)).toList();
    }
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      if (list.isEmpty) {
        return defaultDealers.map((e) => Map<String, String>.from(e)).toList();
      }
      return list
          .map((e) => Map<String, String>.from(e as Map))
          .toList();
    } catch (_) {
      return defaultDealers.map((e) => Map<String, String>.from(e)).toList();
    }
  }

  static Future<void> saveDealers(List<Map<String, String>> dealers) async {
    await LocalDb.instance.setMeta(_dealersKey, jsonEncode(dealers));
  }

  static Future<Map<String, dynamic>> getDealerDay(String isoDate) async {
    final raw = await LocalDb.instance.getMeta('$_dealerDayPrefix$isoDate');
    if (raw == null || raw.isEmpty) {
      return {
        'amounts': <String, double>{},
        'notes': <String, String>{},
        'vijay_jama': 0.0,
        'vijay_baki': 0.0,
      };
    }
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      final rawAmounts = (m['amounts'] as Map<String, dynamic>?) ?? {};
      final rawNotes = (m['notes'] as Map<String, dynamic>?) ?? {};
      return {
        'amounts': rawAmounts.map((k, v) => MapEntry(k, (v as num).toDouble())),
        'notes': rawNotes.map((k, v) => MapEntry(k, v.toString())),
        'dlu_jama': ((m['dlu_jama'] as num?) ?? 0).toDouble(),
        'dlu_baki': ((m['dlu_baki'] as num?) ?? 0).toDouble(),
        'vijay_jama': ((m['vijay_jama'] as num?) ?? 0).toDouble(),
        'vijay_baki': ((m['vijay_baki'] as num?) ?? 0).toDouble(),
      };
    } catch (_) {
      return {
        'amounts': <String, double>{},
        'notes': <String, String>{},
        'dlu_jama': 0.0,
        'dlu_baki': 0.0,
        'vijay_jama': 0.0,
        'vijay_baki': 0.0,
      };
    }
  }

  static Future<void> saveDealerDay({
    required String isoDate,
    required Map<String, double> amounts,
    required Map<String, String> notes,
    double dluJama = 0,
    double dluBaki = 0,
    required double vijayJama,
    required double vijayBaki,
  }) async {
    final payload = {
      'amounts': amounts,
      'notes': notes,
      'dlu_jama': dluJama,
      'dlu_baki': dluBaki,
      'vijay_jama': vijayJama,
      'vijay_baki': vijayBaki,
    };
    await LocalDb.instance.setMeta(
      '$_dealerDayPrefix$isoDate',
      jsonEncode(payload),
    );
  }

  // ---------------------------------------------------------------------------
  // Register View manual bottom rows: "Extra" and "Order" (no auto-fill)
  // ---------------------------------------------------------------------------
  static Future<Map<String, String>> getManualRowValues(
    String isoDate,
    String rowKey, // 'extra' | 'order'
  ) async {
    final raw =
        await LocalDb.instance.getMeta('$_manualRowsPrefix${isoDate}_$rowKey');
    if (raw == null || raw.isEmpty) return {};
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return m.map((k, v) => MapEntry(k, v.toString()));
    } catch (_) {
      return {};
    }
  }

  static Future<void> setManualRowValue(
    String isoDate,
    String rowKey,
    String productId,
    String value,
  ) async {
    final map = await getManualRowValues(isoDate, rowKey);
    if (value.trim().isEmpty) {
      map.remove(productId);
    } else {
      map[productId] = value.trim();
    }
    await LocalDb.instance.setMeta(
      '$_manualRowsPrefix${isoDate}_$rowKey',
      jsonEncode(map),
    );
  }
}
