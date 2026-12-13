import 'package:flutter/material.dart';

import '../core/date_utils.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/local_db.dart';
import '../models/models.dart';

class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  List<Customer> _customers = [];
  Map<String, double> _totalsByCustomer = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final customers = await LocalDb.instance.getActiveCustomers();
    final totals = await LocalDb.instance.getPaymentTotalsByCustomer();
    if (!mounted) return;
    setState(() {
      _customers = customers;
      _totalsByCustomer = totals;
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
                      style: const TextStyle(fontSize: 18, color: LedgerColors.inkMuted),
                    ),
                  )
                : ListView.separated(
                    itemCount: _customers.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 1, color: LedgerColors.gridLine),
                    itemBuilder: (context, index) {
                      final c = _customers[index];
                      final total = _totalsByCustomer[c.id] ?? 0;
                      return InkWell(
                        onTap: () => _openCustomerPayments(c),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 70),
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
                                      AppStrings.customerTypeLabel(c.type),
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
                                    AppStrings.received,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: LedgerColors.inkMuted,
                                    ),
                                  ),
                                  Text(
                                    formatTotalQty(total),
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

class CustomerPaymentsScreen extends StatefulWidget {
  final Customer customer;

  const CustomerPaymentsScreen({super.key, required this.customer});

  @override
  State<CustomerPaymentsScreen> createState() => _CustomerPaymentsScreenState();
}

class _CustomerPaymentsScreenState extends State<CustomerPaymentsScreen> {
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  String _paymentType = 'lump_sum';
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
    if (!mounted) return;
    setState(() {
      _payments = list;
      _loading = false;
    });
  }

  Future<void> _savePayment() async {
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (amount <= 0) return;

    setState(() => _saving = true);
    await LocalDb.instance.addPayment(
      customerId: widget.customer.id,
      date: IstDate.today(),
      amount: amount,
      paymentType: _paymentType,
      note: _noteCtrl.text,
    );
    _amountCtrl.clear();
    _noteCtrl.clear();
    setState(() => _saving = false);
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
    final totalReceived = _payments.fold<double>(0, (sum, p) => sum + p.amount);

    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.displayName(widget.customer.name))),
      body: SafeArea(
        child: Column(
          children: [
            // Running total received header
            Container(
              width: double.infinity,
              color: LedgerColors.paperTotal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      AppStrings.runningTotal,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: LedgerColors.ink,
                      ),
                    ),
                  ),
                  Text(
                    formatTotalQty(totalReceived),
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      color: LedgerColors.deliveredGreen,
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
                    children: [
                      ChoiceChip(
                        label: Text(
                          AppStrings.lumpSum,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: _paymentType == 'lump_sum'
                                ? LedgerColors.white
                                : LedgerColors.ink,
                          ),
                        ),
                        selected: _paymentType == 'lump_sum',
                        selectedColor: LedgerColors.terracotta,
                        backgroundColor: LedgerColors.paper,
                        onSelected: (_) =>
                            setState(() => _paymentType = 'lump_sum'),
                      ),
                      ChoiceChip(
                        label: Text(
                          AppStrings.perDelivery,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: _paymentType == 'per_delivery'
                                ? LedgerColors.white
                                : LedgerColors.ink,
                          ),
                        ),
                        selected: _paymentType == 'per_delivery',
                        selectedColor: LedgerColors.terracotta,
                        backgroundColor: LedgerColors.paper,
                        onSelected: (_) =>
                            setState(() => _paymentType = 'per_delivery'),
                      ),
                    ],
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
                            final typeLabel = p.paymentType == 'per_delivery'
                                ? AppStrings.perDelivery
                                : AppStrings.lumpSum;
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
                                            if (p.note != null &&
                                                p.note!.isNotEmpty)
                                              p.note!,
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
                                    formatTotalQty(p.amount),
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      color: LedgerColors.deliveredGreen,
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
