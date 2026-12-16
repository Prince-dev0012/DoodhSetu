---
title: Customers, Products, Payments & Returns
tags:
  - doodhsetu
  - codebase
  - screens
  - customers
  - products
  - payments
  - returns
---

# Customers, Products, Payments & Returns

Back to [[00 - Codebase Index|Codebase Index]] | [[00 - Index|Knowledge Base Home]]

> [!abstract] Overview
> CRUD screens for customers, multi-brand products & per-customer pricing, pending payments, and returns/breakage.

## Files
- `lib/screens/customers_screen.dart`
- `lib/screens/products_screen.dart`
- `lib/screens/payments_screen.dart`
- `lib/screens/returns_screen.dart`

---
## lib/screens/customers_screen.dart
```dart
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/local_prefs.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/local_db.dart';
import '../models/models.dart';

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  static const _uuid = Uuid();
  List<Customer> _customers = [];
  Map<String, String> _payTypes = {};
  bool _loading = true;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await LocalDb.instance.getAllCustomers();
    final payTypes = await LocalPrefs.getCustomerPayTypes();
    if (!mounted) return;
    setState(() {
      _customers = list;
      _payTypes = payTypes;
      _loading = false;
    });
  }

  Future<void> _showEditor({Customer? customer}) async {
    final isEdit = customer != null;
    final nameCtrl = TextEditingController(text: customer?.name ?? '');
    final phoneCtrl = TextEditingController(text: customer?.phone ?? '');
    String type = customer?.type ?? 'shop';
    String payType = (customer != null ? _payTypes[customer.id] : null) ?? 'per_delivery';
    bool active = customer?.active ?? true;

    const types = ['hotel', 'dairy', 'shop', 'other'];

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LedgerColors.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              MediaQuery.of(ctx).viewInsets.bottom + 16,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isEdit ? AppStrings.editCustomer : AppStrings.addCustomer,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: LedgerColors.ink,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: nameCtrl,
                    autofocus: !isEdit,
                    style: const TextStyle(fontSize: 19, color: LedgerColors.ink),
                    decoration: InputDecoration(
                      labelText: AppStrings.name,
                      filled: true,
                      fillColor: LedgerColors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    AppStrings.type,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: LedgerColors.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: types.map((t) {
                      final selected = type == t;
                      return ChoiceChip(
                        label: Text(
                          AppStrings.customerTypeLabel(t),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: selected
                                ? LedgerColors.white
                                : LedgerColors.ink,
                          ),
                        ),
                        selected: selected,
                        selectedColor: LedgerColors.terracotta,
                        backgroundColor: LedgerColors.paperHeader,
                        onSelected: (_) => setSheetState(() => type = t),
                      );
                    }).toList(),
                  ),
                  if (isEdit) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      style: const TextStyle(fontSize: 18, color: LedgerColors.ink),
                      decoration: InputDecoration(
                        labelText: AppStrings.phoneOptional,
                        filled: true,
                        fillColor: LedgerColors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        AppStrings.active,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: LedgerColors.ink,
                        ),
                      ),
                      value: active,
                      activeTrackColor: LedgerColors.deliveredGreen,
                      onChanged: (v) => setSheetState(() => active = v),
                    ),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 56,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        if (nameCtrl.text.trim().isEmpty) return;
                        final targetId = customer?.id ?? _uuid.v4();
                        await LocalDb.instance.saveCustomer(
                          id: targetId,
                          name: nameCtrl.text,
                          phone: isEdit ? phoneCtrl.text : null,
                          type: type,
                          active: active,
                        );
                        await LocalPrefs.setCustomerPayType(targetId, payType);
                        if (!ctx.mounted) return;
                        Navigator.of(ctx).pop(true);
                      },
                      icon: const Icon(Icons.check, size: 24),
                      label: Text(AppStrings.save),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    Future<void>.delayed(const Duration(milliseconds: 400), () {
      nameCtrl.dispose();
      phoneCtrl.dispose();
    });

    if (saved == true) {
      _changed = true;
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        appBar: AppBar(title: Text(AppStrings.customers)),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _customers.isEmpty
                        ? Center(
                            child: Text(
                              AppStrings.noCustomers,
                              style: const TextStyle(
                                fontSize: 18,
                                color: LedgerColors.inkMuted,
                              ),
                            ),
                          )
                        : ListView.separated(
                            itemCount: _customers.length,
                            separatorBuilder: (_, _) => const Divider(
                              height: 1,
                              color: LedgerColors.gridLine,
                            ),
                            itemBuilder: (context, index) {
                              final c = _customers[index];
                              return InkWell(
                                onTap: () => _showEditor(customer: c),
                                child: Container(
                                  constraints: const BoxConstraints(minHeight: 68),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 12,
                                  ),
                                  color: index.isEven
                                      ? LedgerColors.paper
                                      : LedgerColors.paperAlt,
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              AppStrings.displayName(c.name),
                                              style: TextStyle(
                                                fontSize: 19,
                                                fontWeight: FontWeight.w700,
                                                color: c.active
                                                    ? LedgerColors.ink
                                                    : LedgerColors.inkMuted,
                                                decoration: c.active
                                                    ? null
                                                    : TextDecoration.lineThrough,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              [
                                                AppStrings.customerTypeLabel(c.type),
                                                if (!c.active)
                                                  AppStrings.inactive,
                                              ].join('  •  '),
                                              style: const TextStyle(
                                                fontSize: 15,
                                                color: LedgerColors.inkMuted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Icon(
                                        Icons.edit,
                                        color: LedgerColors.inkMuted,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
              ),
              Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: LedgerColors.paperHeader,
                  border: Border(
                    top: BorderSide(
                      color: LedgerColors.gridLineStrong,
                      width: 2,
                    ),
                  ),
                ),
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  height: 58,
                  child: ElevatedButton.icon(
                    onPressed: () => _showEditor(),
                    icon: const Icon(Icons.person_add, size: 24),
                    label: Text(AppStrings.addCustomer),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
```

---
## lib/screens/products_screen.dart
```dart
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/local_prefs.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/local_db.dart';
import '../models/models.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  static const _uuid = Uuid();
  List<Product> _products = [];
  bool _loading = true;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await LocalDb.instance.getAllProducts();
    if (!mounted) return;
    setState(() {
      _products = list;
      _loading = false;
    });
  }

  Future<void> _showEditor({Product? product}) async {
    final isEdit = product != null;
    final nameCtrl = TextEditingController(text: product?.name ?? '');
    final brandCtrl = TextEditingController(text: product?.brand ?? '');
    String unitType = 'piece';
    bool active = product?.active ?? true;

    const units = ['piece'];

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LedgerColors.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              MediaQuery.of(ctx).viewInsets.bottom + 16,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isEdit ? AppStrings.editProduct : AppStrings.addProduct,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: LedgerColors.ink,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: nameCtrl,
                    autofocus: !isEdit,
                    style: const TextStyle(fontSize: 19, color: LedgerColors.ink),
                    decoration: InputDecoration(
                      labelText: AppStrings.productName,
                      filled: true,
                      fillColor: LedgerColors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: brandCtrl,
                    style: const TextStyle(fontSize: 19, color: LedgerColors.ink),
                    decoration: InputDecoration(
                      labelText: AppStrings.brand,
                      filled: true,
                      fillColor: LedgerColors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    AppStrings.unit,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: LedgerColors.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: units.map((u) {
                      final selected = unitType == u;
                      return ChoiceChip(
                        label: Text(
                          AppStrings.unitLabel(u),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: selected
                                ? LedgerColors.white
                                : LedgerColors.ink,
                          ),
                        ),
                        selected: selected,
                        selectedColor: LedgerColors.terracotta,
                        backgroundColor: LedgerColors.paperHeader,
                        onSelected: (_) => setSheetState(() => unitType = u),
                      );
                    }).toList(),
                  ),
                  if (isEdit) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 50,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop(false);
                          _openCustomerPrices(product);
                        },
                        icon: const Icon(Icons.price_change, size: 22),
                        label: const Text('Customer Prices / ગ્રાહક ભાવ'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        AppStrings.active,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: LedgerColors.ink,
                        ),
                      ),
                      value: active,
                      activeTrackColor: LedgerColors.deliveredGreen,
                      onChanged: (v) => setSheetState(() => active = v),
                    ),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 56,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        if (nameCtrl.text.trim().isEmpty) return;
                        final targetId = product?.id ?? _uuid.v4();
                        await LocalDb.instance.saveProduct(
                          id: targetId,
                          name: nameCtrl.text,
                          brand: brandCtrl.text,
                          unitType: unitType,
                          active: active,
                          sortOrder: product?.sortOrder,
                        );
                        if (!ctx.mounted) return;
                        Navigator.of(ctx).pop(true);
                      },
                      icon: const Icon(Icons.check, size: 24),
                      label: Text(AppStrings.save),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    Future<void>.delayed(const Duration(milliseconds: 400), () {
      nameCtrl.dispose();
      brandCtrl.dispose();
    });

    if (saved == true) {
      _changed = true;
      await _load();
    }
  }

  Future<void> _openCustomerPrices(Product product) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _ProductCustomerPricesScreen(product: product),
      ),
    );
    _changed = true;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        appBar: AppBar(title: Text(AppStrings.products)),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _products.isEmpty
                        ? Center(
                            child: Text(
                              AppStrings.noProducts,
                              style: const TextStyle(
                                fontSize: 18,
                                color: LedgerColors.inkMuted,
                              ),
                            ),
                          )
                        : ListView.separated(
                            itemCount: _products.length,
                            separatorBuilder: (_, _) => const Divider(
                              height: 1,
                              color: LedgerColors.gridLine,
                            ),
                            itemBuilder: (context, index) {
                              final p = _products[index];
                              return InkWell(
                                onTap: () => _showEditor(product: p),
                                child: Container(
                                  constraints: const BoxConstraints(minHeight: 68),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 12,
                                  ),
                                  color: index.isEven
                                      ? LedgerColors.paper
                                      : LedgerColors.paperAlt,
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              AppStrings.displayName(p.name),
                                              style: TextStyle(
                                                fontSize: 19,
                                                fontWeight: FontWeight.w700,
                                                color: p.active
                                                    ? LedgerColors.ink
                                                    : LedgerColors.inkMuted,
                                                decoration: p.active
                                                    ? null
                                                    : TextDecoration.lineThrough,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              [
                                                if (p.brand.isNotEmpty) p.brand,
                                                AppStrings.unitLabel(p.unitType),
                                                if (!p.active)
                                                  AppStrings.inactive,
                                              ].join('  •  '),
                                              style: const TextStyle(
                                                fontSize: 15,
                                                color: LedgerColors.inkMuted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Icon(
                                        Icons.edit,
                                        color: LedgerColors.inkMuted,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
              ),
              Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: LedgerColors.paperHeader,
                  border: Border(
                    top: BorderSide(
                      color: LedgerColors.gridLineStrong,
                      width: 2,
                    ),
                  ),
                ),
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  height: 58,
                  child: ElevatedButton.icon(
                    onPressed: () => _showEditor(),
                    icon: const Icon(Icons.add_box, size: 24),
                    label: Text(AppStrings.addProduct),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lets the user set per-customer, per-piece price for one product.
class _ProductCustomerPricesScreen extends StatefulWidget {
  final Product product;

  const _ProductCustomerPricesScreen({required this.product});

  @override
  State<_ProductCustomerPricesScreen> createState() =>
      _ProductCustomerPricesScreenState();
}

class _ProductCustomerPricesScreenState
    extends State<_ProductCustomerPricesScreen> {
  List<Customer> _customers = [];
  final Map<String, TextEditingController> _ctrls = {};
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final customers = await LocalDb.instance.getActiveCustomers();
    for (final c in customers) {
      final map = await LocalPrefs.getCustomerProductPrices(c.id);
      final price = map[widget.product.id] ?? 0;
      _ctrls[c.id] = TextEditingController(
        text: price <= 0 ? '' : formatTotalQty(price),
      );
    }
    if (!mounted) return;
    setState(() {
      _customers = customers;
      _loading = false;
    });
  }

  Future<void> _saveAll() async {
    setState(() => _saving = true);
    for (final c in _customers) {
      final p = double.tryParse(_ctrls[c.id]?.text.trim() ?? '') ?? 0;
      await LocalPrefs.setCustomerProductPrice(c.id, widget.product.id, p);
    }
    if (!mounted) return;
    setState(() => _saving = false);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.displayName(widget.product.name)),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Expanded(
                    child: ListView.separated(
                      itemCount: _customers.length,
                      separatorBuilder: (_, _) => const Divider(
                        height: 1,
                        color: LedgerColors.gridLine,
                      ),
                      itemBuilder: (context, i) {
                        final c = _customers[i];
                        return Container(
                          color: i.isEven
                              ? LedgerColors.paper
                              : LedgerColors.paperAlt,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  AppStrings.displayName(c.name),
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: LedgerColors.ink,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 100,
                                child: TextField(
                                  controller: _ctrls[c.id],
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                  ),
                                  decoration: InputDecoration(
                                    isDense: true,
                                    prefixText: '₹',
                                    hintText: '0',
                                    filled: true,
                                    fillColor: LedgerColors.white,
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  Container(
                    width: double.infinity,
                    decoration: const BoxDecoration(
                      color: LedgerColors.paperHeader,
                      border: Border(
                        top: BorderSide(
                          color: LedgerColors.gridLineStrong,
                          width: 2,
                        ),
                      ),
                    ),
                    padding: const EdgeInsets.all(12),
                    child: SizedBox(
                      height: 56,
                      child: ElevatedButton.icon(
                        onPressed: _saving ? null : _saveAll,
                        icon: const Icon(Icons.check, size: 24),
                        label: Text(AppStrings.save),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
```

---
## lib/screens/payments_screen.dart
```dart
import 'package:flutter/material.dart';

import '../core/date_utils.dart';
import '../core/local_prefs.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/local_db.dart';
import '../models/models.dart';

const String _pendingTag = '[PENDING]';

bool _isPending(Payment p) => (p.note ?? '').startsWith(_pendingTag);

String _cleanNote(String? note) {
  if (note == null) return '';
  if (note.startsWith(_pendingTag)) {
    return note.substring(_pendingTag.length).trim();
  }
  return note.trim();
}

class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  List<Customer> _customers = [];
  Map<String, ({double received, double pending})> _breakdownByCustomer = {};
  Map<String, Payment> _lastPaymentByCustomer = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final customers = await LocalDb.instance.getActiveCustomers();
    final breakdown = await LocalDb.instance.getPaymentBreakdownByCustomer();
    final last = await LocalDb.instance.getLastPaymentsByCustomer();
    if (!mounted) return;
    setState(() {
      _customers = customers;
      _breakdownByCustomer = breakdown;
      _lastPaymentByCustomer = last;
      _loading = false;
    });
  }

  Future<void> _openCustomerPayments(Customer customer) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CustomerPaymentsScreen(customer: customer),
      ),
    );
    await _load();
  }

  Future<void> _showAllPendingDialog(Customer customer) async {
    final all = await LocalDb.instance.getPaymentsForCustomer(customer.id);
    final pendingList = all.where(_isPending).toList();
    final totalPending = pendingList.fold<double>(0, (s, p) => s + p.amount);
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LedgerColors.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${AppStrings.allPending} — ${AppStrings.displayName(customer.name)}',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: LedgerColors.terracottaDark,
                      ),
                    ),
                  ),
                  Text(
                    formatTotalQty(totalPending),
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: LedgerColors.terracottaDark,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.55,
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: pendingList.length,
                  separatorBuilder: (_, _) =>
                      const Divider(height: 1, color: LedgerColors.gridLine),
                  itemBuilder: (ctx, i) {
                    final p = pendingList[i];
                    final details = _cleanNote(p.note);
                    return Container(
                      color: i.isEven
                          ? LedgerColors.paper
                          : LedgerColors.paperAlt,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  IstDate.formatDisplay(p.date),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: LedgerColors.ink,
                                  ),
                                ),
                                if (details.isNotEmpty)
                                  Text(
                                    details,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      color: LedgerColors.terracottaDark,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Text(
                            formatTotalQty(p.amount),
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: LedgerColors.terracottaDark,
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: LedgerColors.deliveredGreen,
                              minimumSize: const Size(0, 38),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                            ),
                            onPressed: () async {
                              await LocalDb.instance.markPaymentPaid(p.id);
                              if (ctx.mounted) Navigator.of(ctx).pop();
                              await _load();
                            },
                            child: const Text(
                              'Paid',
                              style: TextStyle(fontSize: 14),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 52,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: Text(AppStrings.close),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.payments)),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _customers.isEmpty
                ? Center(
                    child: Text(
                      AppStrings.noCustomers,
                      style: const TextStyle(
                        fontSize: 18,
                        color: LedgerColors.inkMuted,
                      ),
                    ),
                  )
                : ListView.separated(
                    itemCount: _customers.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 1, color: LedgerColors.gridLine),
                    itemBuilder: (context, index) {
                      final c = _customers[index];
                      final stats = _breakdownByCustomer[c.id] ??
                          (received: 0.0, pending: 0.0);
                      final last = _lastPaymentByCustomer[c.id];
                      return InkWell(
                        onTap: () => _openCustomerPayments(c),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 78),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          color: index.isEven
                              ? LedgerColors.paper
                              : LedgerColors.paperAlt,
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppStrings.displayName(c.name),
                                      style: const TextStyle(
                                        fontSize: 19,
                                        fontWeight: FontWeight.w700,
                                        color: LedgerColors.ink,
                                      ),
                                    ),
                                    Text(
                                      last == null
                                          ? AppStrings.customerTypeLabel(c.type)
                                          : '${AppStrings.lastPayment}: ${IstDate.formatDisplay(last.date)} — ${formatTotalQty(last.amount)}',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        color: LedgerColors.inkMuted,
                                      ),
                                    ),
                                    if (stats.pending > 0) ...[
                                      const SizedBox(height: 6),
                                      GestureDetector(
                                        onTap: () => _showAllPendingDialog(c),
                                        child: _GlowingPendingBadge(
                                          text:
                                              '${AppStrings.pendingPayment}: ${formatTotalQty(stats.pending)}',
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    AppStrings.received,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: LedgerColors.inkMuted,
                                    ),
                                  ),
                                  Text(
                                    formatTotalQty(stats.received),
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      color: LedgerColors.deliveredGreen,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.chevron_right,
                                size: 28,
                                color: LedgerColors.inkMuted,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}

/// Smoothly glowing pulsing badge for customers who have pending entries.
class _GlowingPendingBadge extends StatefulWidget {
  final String text;

  const _GlowingPendingBadge({required this.text});

  @override
  State<_GlowingPendingBadge> createState() => _GlowingPendingBadgeState();
}

class _GlowingPendingBadgeState extends State<_GlowingPendingBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        final glow = 0.25 + (_ctrl.value * 0.55);
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: LedgerColors.terracotta,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: LedgerColors.terracotta.withValues(alpha: glow),
                blurRadius: 4 + (_ctrl.value * 10),
                spreadRadius: _ctrl.value * 2,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.priority_high, size: 15, color: LedgerColors.white),
              const SizedBox(width: 2),
              Text(
                widget.text,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: LedgerColors.white,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AddProductQtyDialog extends StatefulWidget {
  final Product product;
  final double defaultPrice;

  const _AddProductQtyDialog({
    required this.product,
    required this.defaultPrice,
  });

  @override
  State<_AddProductQtyDialog> createState() => _AddProductQtyDialogState();
}

class _AddProductQtyDialogState extends State<_AddProductQtyDialog> {
  late final TextEditingController _qtyCtrl = TextEditingController(text: '1');
  late final TextEditingController _priceCtrl = TextEditingController(
    text: widget.defaultPrice > 0 ? formatTotalQty(widget.defaultPrice) : '',
  );

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    return AlertDialog(
      backgroundColor: LedgerColors.paper,
      title: Text(
        p.brand.isEmpty
            ? AppStrings.displayName(p.name)
            : '${AppStrings.displayName(p.name)} (${p.brand})',
        style: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: LedgerColors.ink,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _qtyCtrl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            decoration: InputDecoration(
              labelText: AppStrings.qty,
              filled: true,
              fillColor: LedgerColors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _priceCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            decoration: InputDecoration(
              labelText: AppStrings.pricePerPiece,
              filled: true,
              fillColor: LedgerColors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(AppStrings.close),
        ),
        ElevatedButton(
          onPressed: () {
            final q = double.tryParse(_qtyCtrl.text.trim()) ?? 0;
            final pr = double.tryParse(_priceCtrl.text.trim()) ?? 0;
            if (q <= 0) return;
            Navigator.of(context).pop(
              _LineItem(product: p, qty: q, unitPrice: pr),
            );
          },
          child: Text(AppStrings.save),
        ),
      ],
    );
  }
}

class _LineItem {
  final Product product;
  final double qty;
  final double unitPrice;

  const _LineItem({
    required this.product,
    required this.qty,
    required this.unitPrice,
  });

  double get subtotal => qty * unitPrice;

  String label() {
    final name = product.brand.isEmpty
        ? AppStrings.displayName(product.name)
        : '${AppStrings.displayName(product.name)} (${product.brand})';
    return '$name × ${formatTotalQty(qty)}';
  }
}

class CustomerPaymentsScreen extends StatefulWidget {
  final Customer customer;

  const CustomerPaymentsScreen({super.key, required this.customer});

  @override
  State<CustomerPaymentsScreen> createState() => _CustomerPaymentsScreenState();
}

class _CustomerPaymentsScreenState extends State<CustomerPaymentsScreen> {
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  String _selectedDate = IstDate.today();
  String _defaultPayType = 'per_delivery';
  List<Product> _products = [];
  Map<String, double> _productPrices = {};
  final List<_LineItem> _items = [];
  List<Payment> _payments = [];
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final list = await LocalDb.instance.getPaymentsForCustomer(widget.customer.id);
    final products = await LocalDb.instance.getActiveProducts();
    final prices = await LocalPrefs.getProductPrices();
    final payTypes = await LocalPrefs.getCustomerPayTypes();
    if (!mounted) return;
    setState(() {
      _payments = list;
      _products = products;
      _productPrices = prices;
      _defaultPayType = payTypes[widget.customer.id] ?? 'per_delivery';
      _loading = false;
    });
  }

  void _recalcAmountFromItems() {
    if (_items.isEmpty) return;
    final sum = _items.fold<double>(0, (s, item) => s + item.subtotal);
    _amountCtrl.text = sum <= 0 ? '' : formatTotalQty(sum);
  }

  Future<void> _pickDate() async {
    final now = IstDate.nowIst();
    final parts = _selectedDate.split('-').map(int.parse).toList();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(parts[0], parts[1], parts[2]),
      firstDate: DateTime(2024),
      lastDate: DateTime(now.year + 1),
    );
    if (picked == null) return;
    setState(() {
      _selectedDate =
          '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    });
  }

  Future<void> _addProductDialog() async {
    if (_products.isEmpty) return;
    Product? pickedProduct;

    pickedProduct = await showModalBottomSheet<Product>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LedgerColors.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                AppStrings.products,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: LedgerColors.ink,
                ),
              ),
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.55,
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _products.length,
                  separatorBuilder: (_, _) =>
                      const Divider(height: 1, color: LedgerColors.gridLine),
                  itemBuilder: (ctx, i) {
                    final p = _products[i];
                    final price = _productPrices[p.id] ?? 0;
                    return ListTile(
                      title: Text(
                        p.brand.isEmpty
                            ? AppStrings.displayName(p.name)
                            : '${AppStrings.displayName(p.name)} (${p.brand})',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: LedgerColors.ink,
                        ),
                      ),
                      subtitle: price > 0
                          ? Text(
                              '${formatTotalQty(price)} / ${AppStrings.unitLabel('piece')}',
                              style: const TextStyle(
                                color: LedgerColors.inkMuted,
                              ),
                            )
                          : null,
                      onTap: () => Navigator.of(ctx).pop(p),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (pickedProduct == null || !mounted) return;

    final defaultPrice = _productPrices[pickedProduct.id] ?? 0;

    final added = await showDialog<_LineItem>(
      context: context,
      builder: (_) => _AddProductQtyDialog(
        product: pickedProduct!,
        defaultPrice: defaultPrice,
      ),
    );

    if (added == null || !mounted) return;
    setState(() {
      _items.add(added);
      _recalcAmountFromItems();
    });
  }

  Future<void> _save({required bool asPending}) async {
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (amount <= 0) return;

    setState(() => _saving = true);
    final rawNote = _noteCtrl.text.trim();
    final itemsText = _items.map((e) => e.label()).join(', ');
    final parts = <String>[
      if (itemsText.isNotEmpty) itemsText,
      if (rawNote.isNotEmpty) rawNote,
    ];
    final combined = parts.join(' • ');
    final note = asPending
        ? (combined.isEmpty ? _pendingTag : '$_pendingTag $combined')
        : combined;

    await LocalDb.instance.addPayment(
      customerId: widget.customer.id,
      date: _selectedDate,
      amount: amount,
      paymentType: _defaultPayType,
      note: note,
    );
    _amountCtrl.clear();
    _noteCtrl.clear();
    setState(() {
      _items.clear();
      _saving = false;
    });
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppStrings.saved, style: const TextStyle(fontSize: 18)),
        backgroundColor: asPending
            ? LedgerColors.terracottaDark
            : LedgerColors.deliveredGreen,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalReceived = _payments
        .where((p) => !_isPending(p))
        .fold<double>(0, (sum, p) => sum + p.amount);
    final totalPending = _payments
        .where(_isPending)
        .fold<double>(0, (sum, p) => sum + p.amount);

    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.displayName(widget.customer.name))),
      body: SafeArea(
        child: Column(
          children: [
            // Running total received + pending header
            Container(
              width: double.infinity,
              color: LedgerColors.paperTotal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppStrings.runningTotal,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: LedgerColors.ink,
                          ),
                        ),
                        Text(
                          formatTotalQty(totalReceived),
                          style: const TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w900,
                            color: LedgerColors.deliveredGreen,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (totalPending > 0)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          AppStrings.pendingPayment,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: LedgerColors.terracottaDark,
                          ),
                        ),
                        Text(
                          formatTotalQty(totalPending),
                          style: const TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w900,
                            color: LedgerColors.terracottaDark,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            const Divider(
              height: 1,
              thickness: 2,
              color: LedgerColors.gridLineStrong,
            ),

            // Scrollable form + history
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      children: [
                        Container(
                          color: LedgerColors.paperHeader,
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: _pickDate,
                                      icon: const Icon(Icons.calendar_today, size: 20),
                                      label: Text(
                                        IstDate.formatDisplay(_selectedDate),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: _addProductDialog,
                                      icon: const Icon(Icons.add_box, size: 20),
                                      label: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(AppStrings.addProductBtn),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (_items.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: List.generate(_items.length, (i) {
                                    final item = _items[i];
                                    return Chip(
                                      backgroundColor: LedgerColors.white,
                                      label: Text(
                                        '${item.label()}${item.subtotal > 0 ? ' = ${formatTotalQty(item.subtotal)}' : ''}',
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: LedgerColors.ink,
                                        ),
                                      ),
                                      onDeleted: () {
                                        setState(() {
                                          _items.removeAt(i);
                                          _recalcAmountFromItems();
                                        });
                                      },
                                    );
                                  }),
                                ),
                              ],
                              const SizedBox(height: 10),
                              TextField(
                                controller: _amountCtrl,
                                keyboardType: const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: LedgerColors.ink,
                                ),
                                decoration: InputDecoration(
                                  labelText: AppStrings.amount,
                                  filled: true,
                                  fillColor: LedgerColors.white,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _noteCtrl,
                                style: const TextStyle(
                                  fontSize: 17,
                                  color: LedgerColors.ink,
                                ),
                                decoration: InputDecoration(
                                  labelText: AppStrings.noteOptional,
                                  filled: true,
                                  fillColor: LedgerColors.white,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: SizedBox(
                                      height: 56,
                                      child: OutlinedButton(
                                        onPressed: _saving
                                            ? null
                                            : () => _save(asPending: true),
                                        style: OutlinedButton.styleFrom(
                                          side: const BorderSide(
                                            color: LedgerColors.terracottaDark,
                                            width: 2,
                                          ),
                                          foregroundColor:
                                              LedgerColors.terracottaDark,
                                        ),
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(AppStrings.addToPending),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: SizedBox(
                                      height: 56,
                                      child: ElevatedButton.icon(
                                        onPressed: _saving
                                            ? null
                                            : () => _save(asPending: false),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor:
                                              LedgerColors.deliveredGreen,
                                        ),
                                        icon: const Icon(Icons.check, size: 22),
                                        label: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(AppStrings.savePaid),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const Divider(
                          height: 1,
                          thickness: 2,
                          color: LedgerColors.gridLineStrong,
                        ),
                        if (_payments.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(24),
                            child: Center(
                              child: Text(
                                AppStrings.noPayments,
                                style: const TextStyle(
                                  fontSize: 18,
                                  color: LedgerColors.inkMuted,
                                ),
                              ),
                            ),
                          )
                        else
                          ...List.generate(_payments.length, (index) {
                            final p = _payments[index];
                            final pending = _isPending(p);
                            final noteText = _cleanNote(p.note);
                            return Container(
                              decoration: BoxDecoration(
                                color: index.isEven
                                    ? LedgerColors.paper
                                    : LedgerColors.paperAlt,
                                border: const Border(
                                  bottom: BorderSide(
                                    color: LedgerColors.gridLine,
                                  ),
                                ),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          IstDate.formatDisplay(p.date),
                                          style: const TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.w700,
                                            color: LedgerColors.ink,
                                          ),
                                        ),
                                        Text(
                                          [
                                            if (pending)
                                              AppStrings.pendingPayment,
                                            if (noteText.isNotEmpty) noteText,
                                          ].join(' • '),
                                          style: TextStyle(
                                            fontSize: 15,
                                            color: pending
                                                ? LedgerColors.terracottaDark
                                                : LedgerColors.inkMuted,
                                            fontWeight: pending
                                                ? FontWeight.w700
                                                : FontWeight.w400,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        formatTotalQty(p.amount),
                                        style: TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.w800,
                                          color: pending
                                              ? LedgerColors.terracottaDark
                                              : LedgerColors.deliveredGreen,
                                        ),
                                      ),
                                      if (pending) ...[
                                        const SizedBox(height: 4),
                                        ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor:
                                                LedgerColors.deliveredGreen,
                                            minimumSize: const Size(0, 34),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                            ),
                                          ),
                                          onPressed: () async {
                                            await LocalDb.instance
                                                .markPaymentPaid(p.id);
                                            await _load();
                                          },
                                          child: const Text(
                                            'Paid',
                                            style: TextStyle(fontSize: 14),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            );
                          }),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
```

---
## lib/screens/returns_screen.dart
```dart
import 'package:flutter/material.dart';

import '../core/date_utils.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/local_db.dart';
import '../models/models.dart';

class ReturnsScreen extends StatefulWidget {
  const ReturnsScreen({super.key});

  @override
  State<ReturnsScreen> createState() => _ReturnsScreenState();
}

class _ReturnsScreenState extends State<ReturnsScreen> {
  final _qtyCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();

  List<Product> _products = [];
  List<Customer> _customers = [];
  List<ReturnEntry> _recent = [];
  String? _selectedProductId;
  String? _selectedCustomerId;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final products = await LocalDb.instance.getActiveProducts();
    final customers = await LocalDb.instance.getActiveCustomers();
    final recent = await LocalDb.instance.getRecentReturns();
    if (!mounted) return;
    setState(() {
      _products = products;
      _customers = customers;
      _recent = recent;
      _selectedProductId ??= products.isNotEmpty ? products.first.id : null;
      _loading = false;
    });
  }

  Future<void> _save() async {
    final productId = _selectedProductId;
    final qty = double.tryParse(_qtyCtrl.text.trim()) ?? 0;
    if (productId == null || qty <= 0) return;

    setState(() => _saving = true);
    await LocalDb.instance.addReturnEntry(
      date: IstDate.today(),
      productId: productId,
      customerId: _selectedCustomerId,
      quantity: qty,
      reason: _reasonCtrl.text,
    );
    _qtyCtrl.clear();
    _reasonCtrl.clear();
    setState(() {
      _saving = false;
      _selectedCustomerId = null;
    });
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppStrings.saved, style: const TextStyle(fontSize: 18)),
        backgroundColor: LedgerColors.deliveredGreen,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  String _productName(String id) {
    final match = _products.where((p) => p.id == id);
    if (match.isEmpty) return '-';
    final p = match.first;
    return p.brand.isEmpty ? AppStrings.displayName(p.name) : '${AppStrings.displayName(p.name)} (${p.brand})';
  }

  String _customerName(String? id) {
    if (id == null) return AppStrings.generalNone;
    final match = _customers.where((c) => c.id == id);
    return match.isEmpty ? '-' : AppStrings.displayName(match.first.name);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.returnsLabel)),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Container(
                    color: LedgerColors.paperHeader,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DropdownButtonFormField<String>(
                          initialValue: _selectedProductId,
                          isExpanded: true,
                          style: const TextStyle(
                            fontFamily: 'NotoSansGujarati',
                            fontSize: 18,
                            color: LedgerColors.ink,
                          ),
                          decoration: InputDecoration(
                            labelText: AppStrings.products,
                            filled: true,
                            fillColor: LedgerColors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          items: _products
                              .map(
                                (p) => DropdownMenuItem(
                                  value: p.id,
                                  child: Text(
                                    p.brand.isEmpty
                                        ? AppStrings.displayName(p.name)
                                        : '${AppStrings.displayName(p.name)} (${p.brand})',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) =>
                              setState(() => _selectedProductId = v),
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String?>(
                          initialValue: _selectedCustomerId,
                          isExpanded: true,
                          style: const TextStyle(
                            fontFamily: 'NotoSansGujarati',
                            fontSize: 18,
                            color: LedgerColors.ink,
                          ),
                          decoration: InputDecoration(
                            labelText:
                                AppStrings.customerOptional,
                            filled: true,
                            fillColor: LedgerColors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          items: [
                            DropdownMenuItem<String?>(
                              value: null,
                              child: Text(AppStrings.generalNone),
                            ),
                            ..._customers.map(
                              (c) => DropdownMenuItem<String?>(
                                value: c.id,
                                child: Text(
                                  AppStrings.displayName(c.name),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                          onChanged: (v) =>
                              setState(() => _selectedCustomerId = v),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            SizedBox(
                              width: 120,
                              child: TextField(
                                controller: _qtyCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: LedgerColors.ink,
                                ),
                                decoration: InputDecoration(
                                  labelText: AppStrings.qty,
                                  filled: true,
                                  fillColor: LedgerColors.white,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _reasonCtrl,
                                style: const TextStyle(
                                  fontSize: 18,
                                  color: LedgerColors.ink,
                                ),
                                decoration: InputDecoration(
                                  labelText: AppStrings.reason,
                                  filled: true,
                                  fillColor: LedgerColors.white,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 56,
                          child: ElevatedButton.icon(
                            onPressed: _saving ? null : _save,
                            icon: const Icon(Icons.check, size: 24),
                            label: Text(AppStrings.save),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(
                    height: 1,
                    thickness: 2,
                    color: LedgerColors.gridLineStrong,
                  ),
                  Expanded(
                    child: _recent.isEmpty
                        ? Center(
                            child: Text(
                              AppStrings.noReturns,
                              style: const TextStyle(
                                fontSize: 18,
                                color: LedgerColors.inkMuted,
                              ),
                            ),
                          )
                        : ListView.separated(
                            itemCount: _recent.length,
                            separatorBuilder: (_, _) => const Divider(
                              height: 1,
                              color: LedgerColors.gridLine,
                            ),
                            itemBuilder: (context, index) {
                              final r = _recent[index];
                              return Container(
                                color: index.isEven
                                    ? LedgerColors.paper
                                    : LedgerColors.paperAlt,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _productName(r.productId),
                                            style: const TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.w700,
                                              color: LedgerColors.ink,
                                            ),
                                          ),
                                          Text(
                                            [
                                              IstDate.formatDisplay(r.date),
                                              _customerName(r.customerId),
                                              if (r.reason.isNotEmpty) r.reason,
                                            ].join('  •  '),
                                            style: const TextStyle(
                                              fontSize: 15,
                                              color: LedgerColors.inkMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      formatTotalQty(r.quantity),
                                      style: const TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w800,
                                        color: LedgerColors.terracottaDark,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
      ),
    );
  }
}
```
