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
