import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../core/date_utils.dart';
import '../core/local_prefs.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/local_db.dart';
import '../models/models.dart';
import 'order_entry_screen.dart';

/// Customer Order & Daily Jama/Baki screen.
/// Shown when tapping any customer row on the Register View.
/// - Shows the customer's order items, line prices, and total.
/// - Single input box for `Jama` (paid today); `Baki` (pending) auto-calculates.
/// - Synced live with the `payments` table.
/// - `Edit` edits the order quantities; `Share` shares in BOTH EN & GU.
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
  final _jamaCtrl = TextEditingController();
  final _bakiCtrl = TextEditingController();
  Map<String, DailyOrderEntry> _orders = {};
  Map<String, double> _prices = {};
  double _jama = 0;
  double _baki = 0;
  double _extraPending = 0;
  bool _loading = true;
  bool _savingJama = false;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _jamaCtrl.dispose();
    _bakiCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final orders = await LocalDb.instance.getEffectiveOrdersForCustomerDate(
      widget.customer.id,
      widget.date,
    );
    final prices =
        await LocalPrefs.getCustomerProductPrices(widget.customer.id);
    final jama = await LocalDb.instance.getDailyJamaForCustomer(
      widget.customer.id,
      widget.date,
    );
    final breakdown = await LocalDb.instance.getPaymentBreakdownByCustomer();
    final extraPending = breakdown[widget.customer.id]?.pending ?? 0;
    final orderTotal = widget.products.fold<double>(
      0,
      (sum, p) => sum + ((orders[p.id]?.quantity ?? 0) * (prices[p.id] ?? 0.0)),
    );
    final dailyBaki = orderTotal - jama;
    final baki = (dailyBaki > 0 ? dailyBaki : 0) + extraPending;

    if (!mounted) return;
    setState(() {
      _orders = orders;
      _prices = prices;
      _jama = jama;
      _baki = baki < 0 ? 0 : baki;
      _extraPending = extraPending;
      _jamaCtrl.text = jama <= 0 ? '' : formatTotalQty(jama);
      _bakiCtrl.text = _baki <= 0 ? '' : formatTotalQty(_baki);
      _loading = false;
    });
  }

  double _unitPrice(String productId) => _prices[productId] ?? 0.0;

  Future<void> _editCustomerProductPrice(Product product) async {
    final current = _unitPrice(product.id);
    final val = await showDialog<double>(
      context: context,
      builder: (_) => _ProductPriceDialog(
        title:
            '${AppStrings.displayName(product.name)} (${AppStrings.displayName(widget.customer.name)})',
        initialPrice: current,
      ),
    );
    if (val == null) return;
    await LocalPrefs.setCustomerProductPrice(
      widget.customer.id,
      product.id,
      val,
    );
    _changed = true;
    await _load();
  }

  double _calcOrderTotal() {
    return widget.products.fold<double>(
      0,
      (sum, p) => sum + ((_orders[p.id]?.quantity ?? 0) * _unitPrice(p.id)),
    );
  }

  Future<void> _saveJama() async {
    final val = double.tryParse(_jamaCtrl.text.trim()) ?? 0;
    final bakiVal = double.tryParse(_bakiCtrl.text.trim()) ?? 0;
    if (val < 0 || bakiVal < 0) return;

    setState(() => _savingJama = true);
    await LocalDb.instance.setDailyJama(
      customerId: widget.customer.id,
      date: widget.date,
      amount: val,
    );
    // If the user explicitly changed Baki from auto-calc, store the override
    // as a daily note in LocalPrefs via the customer's date key.
    await LocalDb.instance.setMeta(
      'baki_override_${widget.date}_${widget.customer.id}',
      formatTotalQty(bakiVal),
    );
    _changed = true;
    if (!mounted) return;
    setState(() {
      _jama = val;
      _baki = bakiVal;
      _savingJama = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppStrings.saved, style: const TextStyle(fontSize: 18)),
        backgroundColor: LedgerColors.deliveredGreen,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  double _calcBaki(double orderTotal, double jamaVal) {
    final dailyBaki = orderTotal - jamaVal;
    final total = (dailyBaki > 0 ? dailyBaki : 0) + _extraPending;
    return total < 0 ? 0 : total;
  }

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
    final baki = _calcBaki(totalPrice, _jama);
    buf.writeln('Jama / જમા: ₹${formatTotalQty(_jama)}');
    buf.writeln('Baki / બાકી: ₹${formatTotalQty(baki)}');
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
    final totalPrice = _calcOrderTotal();
    final baki = _baki;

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
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    // Date + Total header
                    Container(
                      width: double.infinity,
                      color: LedgerColors.paperHeader,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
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
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: LedgerColors.ink,
                                ),
                              ),
                              Text(
                                '₹${formatTotalQty(totalPrice)}',
                                style: const TextStyle(
                                  fontSize: 22,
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

                    // Order items + Jama/Baki panel
                    Expanded(
                      child: ListView(
                        children: [
                          if (orderedProducts.isEmpty)
                            Padding(
                              padding: const EdgeInsets.all(24),
                              child: Center(
                                child: Text(
                                  AppStrings.noOrders,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    color: LedgerColors.inkMuted,
                                  ),
                                ),
                              ),
                            )
                          else
                            ...List.generate(orderedProducts.length, (index) {
                              final p = orderedProducts[index];
                              final qty = _orders[p.id]?.quantity ?? 0;
                              final linePrice = qty * _unitPrice(p.id);
                              return InkWell(
                                onTap: () => _editCustomerProductPrice(p),
                                child: Container(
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
                                              AppStrings.displayName(p.name),
                                              style: const TextStyle(
                                                fontSize: 19,
                                                fontWeight: FontWeight.w700,
                                                color: LedgerColors.ink,
                                              ),
                                            ),
                                            Text(
                                              [
                                                if (p.brand.isNotEmpty) p.brand,
                                                '₹${formatTotalQty(_unitPrice(p.id))}/${AppStrings.unitLabel('piece')}',
                                              ].join(' • '),
                                              style: const TextStyle(
                                                fontSize: 14,
                                                color: LedgerColors.inkMuted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: [
                                          Text(
                                            '${formatTotalQty(qty)} ${AppStrings.unitLabel('piece')}',
                                            style: const TextStyle(
                                              fontSize: 18,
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
                                ),
                              );
                            }),

                          // Jama / Baki live payment panel (single input: Jama)
                          Container(
                            margin: const EdgeInsets.all(14),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: LedgerColors.paperTotal,
                              border: Border.all(
                                color: LedgerColors.gridLineStrong,
                                width: 1.8,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: _StatPill(
                                        label: AppStrings.jama,
                                        value: '₹${formatTotalQty(_jama)}',
                                        color: LedgerColors.deliveredGreen,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _StatPill(
                                        label: AppStrings.baki,
                                        value: '₹${formatTotalQty(baki)}',
                                        color: LedgerColors.terracottaDark,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: _jamaCtrl,
                                        keyboardType: const TextInputType
                                            .numberWithOptions(decimal: true),
                                        style: const TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.w800,
                                          color: LedgerColors.deliveredGreen,
                                        ),
                                        decoration: InputDecoration(
                                          labelText: '${AppStrings.jama} (₹)',
                                          filled: true,
                                          fillColor: LedgerColors.white,
                                          border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                        ),
                                        onChanged: (raw) {
                                          final j = double.tryParse(raw.trim()) ?? 0;
                                          final b = _calcBaki(totalPrice, j);
                                          setState(() {
                                            _jama = j;
                                            _baki = b;
                                            _bakiCtrl.text = b <= 0
                                                ? ''
                                                : formatTotalQty(b);
                                          });
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: TextField(
                                        controller: _bakiCtrl,
                                        keyboardType: const TextInputType
                                            .numberWithOptions(decimal: true),
                                        style: const TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.w800,
                                          color: LedgerColors.terracottaDark,
                                        ),
                                        decoration: InputDecoration(
                                          labelText: '${AppStrings.baki} (₹)',
                                          filled: true,
                                          fillColor: LedgerColors.white,
                                          border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                        ),
                                        onChanged: (raw) {
                                          setState(() {
                                            _baki =
                                                double.tryParse(raw.trim()) ??
                                                    0;
                                          });
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                SizedBox(
                                  height: 54,
                                  child: ElevatedButton.icon(
                                    onPressed: _savingJama ? null : _saveJama,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor:
                                          LedgerColors.deliveredGreen,
                                    ),
                                    icon: const Icon(Icons.check, size: 22),
                                    label: Text(AppStrings.save),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Bottom bar: Share (bilingual) + Edit (order)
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

class _ProductPriceDialog extends StatefulWidget {
  final String title;
  final double initialPrice;

  const _ProductPriceDialog({
    required this.title,
    required this.initialPrice,
  });

  @override
  State<_ProductPriceDialog> createState() => _ProductPriceDialogState();
}

class _ProductPriceDialogState extends State<_ProductPriceDialog> {
  late final TextEditingController _ctrl = TextEditingController(
    text: widget.initialPrice <= 0 ? '' : formatTotalQty(widget.initialPrice),
  );

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: LedgerColors.paper,
      title: Text(
        widget.title,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: LedgerColors.ink,
        ),
      ),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        decoration: InputDecoration(
          labelText: AppStrings.pricePerPiece,
          prefixText: '₹',
          filled: true,
          fillColor: LedgerColors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(AppStrings.close),
        ),
        ElevatedButton(
          onPressed: () {
            final p = double.tryParse(_ctrl.text.trim()) ?? 0;
            Navigator.of(context).pop(p < 0 ? 0.0 : p);
          },
          child: Text(AppStrings.save),
        ),
      ],
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatPill({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: LedgerColors.white,
        border: Border.all(color: LedgerColors.gridLineStrong, width: 1.5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: LedgerColors.inkMuted,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
