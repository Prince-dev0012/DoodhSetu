import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../core/date_utils.dart';
import '../core/local_prefs.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/local_db.dart';
import '../models/models.dart';
import 'order_entry_screen.dart';

/// Read-only view shown when tapping a customer on the Register View.
/// Provides a bilingual (English + Gujarati) Share button and an Edit button.
class CustomerOrderViewScreen extends StatefulWidget {
  final String date;
  final Customer customer;
  final List<Customer> allCustomers;
  final List<Product> products;

  const CustomerOrderViewScreen({
    super.key,
    required this.date,
    required this.customer,
    required this.allCustomers,
    required this.products,
  });

  @override
  State<CustomerOrderViewScreen> createState() =>
      _CustomerOrderViewScreenState();
}

class _CustomerOrderViewScreenState extends State<CustomerOrderViewScreen> {
  Map<String, DailyOrderEntry> _orders = {};
  Map<String, double> _prices = {};
  bool _loading = true;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final orders = await LocalDb.instance.getEffectiveOrdersForCustomerDate(
      widget.customer.id,
      widget.date,
    );
    final prices = await LocalPrefs.getProductPrices();
    if (!mounted) return;
    setState(() {
      _orders = orders;
      _prices = prices;
      _loading = false;
    });
  }

  double _unitPrice(String productId) => _prices[productId] ?? 50.0;

  String _buildBilingualShareText() {
    final buf = StringBuffer();
    buf.writeln('DoodhSetu / દૂધસેતુ');
    buf.writeln('${widget.customer.name} — ${IstDate.formatDisplay(widget.date)}');
    buf.writeln('--------------------');
    double total = 0;
    double totalPrice = 0;
    for (final p in widget.products) {
      final entry = _orders[p.id];
      if (entry == null || entry.quantity <= 0) continue;
      final linePrice = entry.quantity * _unitPrice(p.id);
      total += entry.quantity;
      totalPrice += linePrice;
      final brandPart = p.brand.isEmpty ? '' : ' (${p.brand})';
      buf.writeln(
        '${AppStrings.bilingualName(p.name)}$brandPart: ${formatTotalQty(entry.quantity)} ${AppStrings.bilingualUnitLabel()} — ₹${formatTotalQty(linePrice)}',
      );
    }
    if (total <= 0) {
      buf.writeln('No orders / કોઈ ઓર્ડર નથી');
    } else {
      buf.writeln('--------------------');
      buf.writeln(
        'Total / કુલ: ${formatTotalQty(total)} ${AppStrings.bilingualUnitLabel()} — ₹${formatTotalQty(totalPrice)}',
      );
    }
    return buf.toString();
  }

  Future<void> _shareBilingual() async {
    await Share.share(
      _buildBilingualShareText(),
      subject: '${widget.customer.name} — ${widget.date}',
    );
  }

  Future<void> _editOrder() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => OrderEntryScreen(
          date: widget.date,
          customers: widget.allCustomers,
          products: widget.products,
          initialCustomer: widget.customer,
        ),
      ),
    );
    if (saved == true) {
      _changed = true;
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final orderedProducts = widget.products
        .where((p) => (_orders[p.id]?.quantity ?? 0) > 0)
        .toList();
    final totalQty = orderedProducts.fold<double>(
      0,
      (sum, p) => sum + (_orders[p.id]?.quantity ?? 0),
    );
    final totalPrice = orderedProducts.fold<double>(
      0,
      (sum, p) => sum + ((_orders[p.id]?.quantity ?? 0) * _unitPrice(p.id)),
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            AppStrings.displayName(widget.customer.name),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Container(
                width: double.infinity,
                color: LedgerColors.paperHeader,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        IstDate.formatDisplay(widget.date),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: LedgerColors.ink,
                        ),
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${AppStrings.total}: ${formatTotalQty(totalQty)} ${AppStrings.unitLabel('piece')}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: LedgerColors.ink,
                          ),
                        ),
                        Text(
                          '₹${formatTotalQty(totalPrice)}',
                          style: const TextStyle(
                            fontSize: 21,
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
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : orderedProducts.isEmpty
                        ? Center(
                            child: Text(
                              AppStrings.noOrders,
                              style: const TextStyle(
                                fontSize: 18,
                                color: LedgerColors.inkMuted,
                              ),
                            ),
                          )
                        : ListView.separated(
                            itemCount: orderedProducts.length,
                            separatorBuilder: (_, _) => const Divider(
                              height: 1,
                              color: LedgerColors.gridLine,
                            ),
                            itemBuilder: (context, index) {
                              final p = orderedProducts[index];
                              final qty = _orders[p.id]?.quantity ?? 0;
                              final linePrice = qty * _unitPrice(p.id);
                              return Container(
                                color: index.isEven
                                    ? LedgerColors.paper
                                    : LedgerColors.paperAlt,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 14,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            AppStrings.displayName(p.name),
                                            style: const TextStyle(
                                              fontSize: 19,
                                              fontWeight: FontWeight.w700,
                                              color: LedgerColors.ink,
                                            ),
                                          ),
                                          if (p.brand.isNotEmpty)
                                            Text(
                                              p.brand,
                                              style: const TextStyle(
                                                fontSize: 15,
                                                color: LedgerColors.inkMuted,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          '${formatTotalQty(qty)} ${AppStrings.unitLabel('piece')}',
                                          style: const TextStyle(
                                            fontSize: 19,
                                            fontWeight: FontWeight.w800,
                                            color: LedgerColors.ink,
                                          ),
                                        ),
                                        Text(
                                          '₹${formatTotalQty(linePrice)}',
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                            color: LedgerColors.terracottaDark,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
              ),
              // Bottom action bar: Share (bilingual) + Edit
              Container(
                decoration: const BoxDecoration(
                  color: LedgerColors.paperHeader,
                  border: Border(
                    top: BorderSide(
                      color: LedgerColors.gridLineStrong,
                      width: 2,
                    ),
                  ),
                ),
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 56,
                        child: OutlinedButton.icon(
                          onPressed: _shareBilingual,
                          icon: const Icon(Icons.share, size: 22),
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(AppStrings.share),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 56,
                        child: ElevatedButton.icon(
                          onPressed: _editOrder,
                          icon: const Icon(Icons.edit, size: 22),
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(AppStrings.edit),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
