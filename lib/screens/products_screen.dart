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
