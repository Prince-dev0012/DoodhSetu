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
  List<Customer> _customers = [];
  bool _loading = true;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await LocalDb.instance.getAllProducts();
    final customers = await LocalDb.instance.getActiveCustomers();
    if (!mounted) return;
    setState(() {
      _products = list;
      _customers = customers;
      _loading = false;
    });
  }

  Future<void> _showEditor({Product? product}) async {
    final isEdit = product != null;
    final nameCtrl = TextEditingController(text: product?.name ?? '');
    final brandCtrl = TextEditingController(text: product?.brand ?? '');
    final rateCtrls = <String, TextEditingController>{};
    for (final c in _customers) {
      double existing = 0;
      if (product != null) {
        final custPrices = await LocalPrefs.getCustomerProductPrices(c.id);
        existing = custPrices[product.id] ?? 0;
      }
      rateCtrls[c.id] = TextEditingController(
        text: existing <= 0 ? '' : formatTotalQty(existing),
      );
    }
    if (!mounted) return;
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
                  const SizedBox(height: 12),
                  const Text(
                    'Customer Rates (₹ / Piece)',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: LedgerColors.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 220),
                    child: Container(
                      decoration: BoxDecoration(
                        color: LedgerColors.paperAlt,
                        border: Border.all(color: LedgerColors.gridLineStrong),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: _customers.length,
                        separatorBuilder: (_, _) => const Divider(
                          height: 1,
                          color: LedgerColors.gridLine,
                        ),
                        itemBuilder: (ctx, i) {
                          final c = _customers[i];
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    AppStrings.displayName(c.name),
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: LedgerColors.ink,
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 88,
                                  child: TextField(
                                    controller: rateCtrls[c.id],
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                    ),
                                    decoration: InputDecoration(
                                      isDense: true,
                                      prefixText: '₹',
                                      hintText: '0',
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 8,
                                      ),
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
                  ),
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
                        for (final c in _customers) {
                          final price =
                              double.tryParse(rateCtrls[c.id]!.text.trim()) ??
                                  0;
                          await LocalPrefs.setCustomerProductPrice(
                            c.id,
                            targetId,
                            price,
                          );
                        }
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
      for (final ctrl in rateCtrls.values) {
        ctrl.dispose();
      }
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
