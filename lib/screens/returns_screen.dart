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
