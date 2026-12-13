import 'package:flutter/material.dart';

import '../core/date_utils.dart';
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
                          constraints: const BoxConstraints(minHeight: 74),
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
                                          : '${AppStrings.lastPayment}: ${IstDate.formatDisplay(last.date)} — ${formatTotalQty(last.amount)}${_isPending(last) ? ' (${AppStrings.pendingPayment})' : ''}',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: last != null && _isPending(last)
                                            ? LedgerColors.terracottaDark
                                            : LedgerColors.inkMuted,
                                        fontWeight:
                                            last != null && _isPending(last)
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
                                  if (stats.pending > 0)
                                    Text(
                                      '${AppStrings.pendingPayment}: ${formatTotalQty(stats.pending)}',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: LedgerColors.terracottaDark,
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

class CustomerPaymentsScreen extends StatefulWidget {
  final Customer customer;

  const CustomerPaymentsScreen({super.key, required this.customer});

  @override
  State<CustomerPaymentsScreen> createState() => _CustomerPaymentsScreenState();
}

class _CustomerPaymentsScreenState extends State<CustomerPaymentsScreen> {
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  // 'lump_sum' | 'per_delivery' | 'pending'
  String _paymentMode = 'lump_sum';
  String? _selectedProductId;
  List<Product> _products = [];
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
    if (!mounted) return;
    setState(() {
      _payments = list;
      _products = products;
      _loading = false;
    });
  }

  Future<void> _savePayment() async {
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (amount <= 0) return;

    setState(() => _saving = true);
    final rawNote = _noteCtrl.text.trim();
    final isPending = _paymentMode == 'pending';
    String? prodTag;
    if (_selectedProductId != null) {
      final matches = _products.where((p) => p.id == _selectedProductId);
      if (matches.isNotEmpty) {
        final p = matches.first;
        prodTag = p.brand.isEmpty
            ? AppStrings.displayName(p.name)
            : '${AppStrings.displayName(p.name)} (${p.brand})';
      }
    }
    final parts = <String>[
      if (prodTag != null) prodTag,
      if (rawNote.isNotEmpty) rawNote,
    ];
    final combined = parts.join(' • ');
    final note = isPending
        ? (combined.isEmpty ? _pendingTag : '$_pendingTag $combined')
        : combined;
    final dbType =
        _paymentMode == 'per_delivery' ? 'per_delivery' : 'lump_sum';

    await LocalDb.instance.addPayment(
      customerId: widget.customer.id,
      date: IstDate.today(),
      amount: amount,
      paymentType: dbType,
      note: note,
    );
    _amountCtrl.clear();
    _noteCtrl.clear();
    setState(() {
      _saving = false;
      _selectedProductId = null;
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
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppStrings.runningTotal,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: LedgerColors.ink,
                          ),
                        ),
                        Text(
                          formatTotalQty(totalReceived),
                          style: const TextStyle(
                            fontSize: 24,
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
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: LedgerColors.terracottaDark,
                          ),
                        ),
                        Text(
                          formatTotalQty(totalPending),
                          style: const TextStyle(
                            fontSize: 24,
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

            // One-tap add payment form
            Container(
              color: LedgerColors.paperHeader,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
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
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: Text(
                          AppStrings.lumpSum,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: _paymentMode == 'lump_sum'
                                ? LedgerColors.white
                                : LedgerColors.ink,
                          ),
                        ),
                        selected: _paymentMode == 'lump_sum',
                        selectedColor: LedgerColors.terracotta,
                        backgroundColor: LedgerColors.paper,
                        onSelected: (_) =>
                            setState(() => _paymentMode = 'lump_sum'),
                      ),
                      ChoiceChip(
                        label: Text(
                          AppStrings.perDelivery,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: _paymentMode == 'per_delivery'
                                ? LedgerColors.white
                                : LedgerColors.ink,
                          ),
                        ),
                        selected: _paymentMode == 'per_delivery',
                        selectedColor: LedgerColors.terracotta,
                        backgroundColor: LedgerColors.paper,
                        onSelected: (_) =>
                            setState(() => _paymentMode = 'per_delivery'),
                      ),
                      ChoiceChip(
                        label: Text(
                          AppStrings.pendingPayment,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: _paymentMode == 'pending'
                                ? LedgerColors.white
                                : LedgerColors.ink,
                          ),
                        ),
                        selected: _paymentMode == 'pending',
                        selectedColor: LedgerColors.terracottaDark,
                        backgroundColor: LedgerColors.paper,
                        onSelected: (_) =>
                            setState(() => _paymentMode = 'pending'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String?>(
                    initialValue: _selectedProductId,
                    isExpanded: true,
                    style: const TextStyle(
                      fontFamily: 'NotoSansGujarati',
                      fontSize: 17,
                      color: LedgerColors.ink,
                    ),
                    decoration: InputDecoration(
                      labelText: AppStrings.productOptional,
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
                      ..._products.map(
                        (p) => DropdownMenuItem<String?>(
                          value: p.id,
                          child: Text(
                            p.brand.isEmpty
                                ? AppStrings.displayName(p.name)
                                : '${AppStrings.displayName(p.name)} (${p.brand})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (v) =>
                        setState(() => _selectedProductId = v),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _noteCtrl,
                    style: const TextStyle(fontSize: 18, color: LedgerColors.ink),
                    decoration: InputDecoration(
                      labelText: AppStrings.noteOptional,
                      filled: true,
                      fillColor: LedgerColors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 56,
                    child: ElevatedButton.icon(
                      onPressed: _saving ? null : _savePayment,
                      icon: const Icon(Icons.check, size: 24),
                      label: Text(AppStrings.save),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(
              height: 1,
              thickness: 1.5,
              color: LedgerColors.gridLineStrong,
            ),

            // History list
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _payments.isEmpty
                      ? Center(
                          child: Text(
                            AppStrings.noPayments,
                            style: const TextStyle(
                              fontSize: 18,
                              color: LedgerColors.inkMuted,
                            ),
                          ),
                        )
                      : ListView.separated(
                          itemCount: _payments.length,
                          separatorBuilder: (_, _) => const Divider(
                            height: 1,
                            color: LedgerColors.gridLine,
                          ),
                          itemBuilder: (context, index) {
                            final p = _payments[index];
                            final pending = _isPending(p);
                            final typeLabel = pending
                                ? AppStrings.pendingPayment
                                : (p.paymentType == 'per_delivery'
                                    ? AppStrings.perDelivery
                                    : AppStrings.lumpSum);
                            final noteText = _cleanNote(p.note);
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
                                          IstDate.formatDisplay(p.date),
                                          style: const TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.w700,
                                            color: LedgerColors.ink,
                                          ),
                                        ),
                                        Text(
                                          [
                                            typeLabel,
                                            if (noteText.isNotEmpty) noteText,
                                          ].join('  •  '),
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
