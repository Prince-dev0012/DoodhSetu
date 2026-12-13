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
}
