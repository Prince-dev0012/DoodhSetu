import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/date_utils.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/local_db.dart';
import '../models/models.dart';
import '../services/dashboard_pdf_service.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String _period = 'day'; // day | week | month | year
  String _startDate = IstDate.today();
  String _endDate = IstDate.today();

  List<Product> _products = [];
  List<Customer> _customers = [];
  List<DailyOrderEntry> _orders = [];
  List<Payment> _payments = [];
  List<ReturnEntry> _returns = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _applyPeriod('day');
  }

  Future<void> _applyPeriod(String period) async {
    final now = IstDate.nowIst();
    final fmt = DateFormat('yyyy-MM-dd');
    late String start;
    final end = fmt.format(now);

    switch (period) {
      case 'week':
        start = fmt.format(now.subtract(const Duration(days: 6)));
        break;
      case 'month':
        start = fmt.format(DateTime(now.year, now.month, 1));
        break;
      case 'year':
        start = fmt.format(DateTime(now.year, 1, 1));
        break;
      case 'day':
      default:
        start = end;
        break;
    }

    setState(() {
      _period = period;
      _startDate = start;
      _endDate = end;
      _loading = true;
    });

    final allProducts = await LocalDb.instance.getAllProducts();
    final allCustomers = await LocalDb.instance.getAllCustomers();
    final orders = await LocalDb.instance.getEffectiveOrdersForRange(start, end);
    final payments = await LocalDb.instance.getPaymentsForRange(start, end);
    final returns = await LocalDb.instance.getReturnsForRange(start, end);

    final orderedProductIds = orders.map((e) => e.productId).toSet();
    final orderedCustomerIds = orders.map((e) => e.customerId).toSet();
    final products = allProducts
        .where((p) => p.active || orderedProductIds.contains(p.id))
        .toList();
    final customers = allCustomers
        .where((c) => c.active || orderedCustomerIds.contains(c.id))
        .toList();

    if (!mounted) return;
    setState(() {
      _products = products;
      _customers = customers;
      _orders = orders;
      _payments = payments;
      _returns = returns;
      _loading = false;
    });
  }

  Future<void> _showSharePdfDialog() async {
    PdfLanguage selectedLang = AppStrings.isGu ? PdfLanguage.gu : PdfLanguage.en;
    bool includePayments = true;
    bool includeReturns = true;

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LedgerColors.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  AppStrings.share,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: LedgerColors.ink,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Language / ભાષા',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: LedgerColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('English'),
                      selected: selectedLang == PdfLanguage.en,
                      selectedColor: LedgerColors.terracotta,
                      labelStyle: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: selectedLang == PdfLanguage.en
                            ? LedgerColors.white
                            : LedgerColors.ink,
                      ),
                      onSelected: (_) =>
                          setSheetState(() => selectedLang = PdfLanguage.en),
                    ),
                    ChoiceChip(
                      label: const Text('ગુજરાતી'),
                      selected: selectedLang == PdfLanguage.gu,
                      selectedColor: LedgerColors.terracotta,
                      labelStyle: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: selectedLang == PdfLanguage.gu
                            ? LedgerColors.white
                            : LedgerColors.ink,
                      ),
                      onSelected: (_) =>
                          setSheetState(() => selectedLang = PdfLanguage.gu),
                    ),
                    ChoiceChip(
                      label: const Text('Both / બંને'),
                      selected: selectedLang == PdfLanguage.both,
                      selectedColor: LedgerColors.terracotta,
                      labelStyle: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: selectedLang == PdfLanguage.both
                            ? LedgerColors.white
                            : LedgerColors.ink,
                      ),
                      onSelected: (_) =>
                          setSheetState(() => selectedLang = PdfLanguage.both),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  activeColor: LedgerColors.deliveredGreen,
                  title: const Text(
                    'Include Payments / ચુકવણી ઉમેરો',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: LedgerColors.ink,
                    ),
                  ),
                  value: includePayments,
                  onChanged: (v) =>
                      setSheetState(() => includePayments = v ?? false),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  activeColor: LedgerColors.terracotta,
                  title: const Text(
                    'Include Returns / પરત ઉમેરો',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: LedgerColors.ink,
                    ),
                  ),
                  value: includeReturns,
                  onChanged: (v) =>
                      setSheetState(() => includeReturns = v ?? false),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 56,
                  child: ElevatedButton.icon(
                    onPressed: () => Navigator.of(ctx).pop(true),
                    icon: const Icon(Icons.picture_as_pdf, size: 24),
                    label: const Text('Share PDF / PDF શેર'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (confirmed != true) return;

    final (enPeriod, guPeriod) = switch (_period) {
      'week' => ('Week', 'અઠવાડિયું'),
      'month' => ('Month', 'મહિનો'),
      'year' => ('Year', 'વર્ષ'),
      _ => ('Day', 'દિવસ'),
    };

    await DashboardPdfService.shareDashboardPdf(
      language: selectedLang,
      periodLabelEn: enPeriod,
      periodLabelGu: guPeriod,
      startDate: _startDate,
      endDate: _endDate,
      products: _products,
      customers: _customers,
      orders: _orders,
      payments: _payments,
      returns: _returns,
      includePayments: includePayments,
      includeReturns: includeReturns,
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalOrderQty = _orders.fold<double>(0, (s, e) => s + e.quantity);
    final uniqueCustomers = _orders.map((e) => e.customerId).toSet().length;
    final totalPayments = _payments.fold<double>(0, (s, p) => s + p.amount);
    final totalReturns = _returns.fold<double>(0, (s, r) => s + r.quantity);

    final byProduct = <String, double>{};
    final byCustomer = <String, double>{};
    for (final e in _orders) {
      byProduct[e.productId] = (byProduct[e.productId] ?? 0) + e.quantity;
      byCustomer[e.customerId] = (byCustomer[e.customerId] ?? 0) + e.quantity;
    }

    final productRows = _products
        .where((p) => (byProduct[p.id] ?? 0) > 0)
        .toList()
      ..sort((a, b) => (byProduct[b.id] ?? 0).compareTo(byProduct[a.id] ?? 0));

    final customerRows = _customers
        .where((c) => (byCustomer[c.id] ?? 0) > 0)
        .toList()
      ..sort((a, b) => (byCustomer[b.id] ?? 0).compareTo(byCustomer[a.id] ?? 0));

    final dateLabel = _startDate == _endDate
        ? IstDate.formatDisplay(_startDate)
        : '${IstDate.formatDisplay(_startDate)} – ${IstDate.formatDisplay(_endDate)}';

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.dashboard),
        actions: [
          IconButton(
            tooltip: AppStrings.share,
            icon: const Icon(
              Icons.picture_as_pdf,
              size: 28,
              color: LedgerColors.paper,
            ),
            onPressed: _loading ? null : _showSharePdfDialog,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Period selector: Day / Week / Month / Year
            Container(
              color: LedgerColors.paperHeader,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Column(
                children: [
                  Row(
                    children: [
                      _PeriodChip(
                        label: AppStrings.periodDay,
                        selected: _period == 'day',
                        onTap: () => _applyPeriod('day'),
                      ),
                      const SizedBox(width: 6),
                      _PeriodChip(
                        label: AppStrings.periodWeek,
                        selected: _period == 'week',
                        onTap: () => _applyPeriod('week'),
                      ),
                      const SizedBox(width: 6),
                      _PeriodChip(
                        label: AppStrings.periodMonth,
                        selected: _period == 'month',
                        onTap: () => _applyPeriod('month'),
                      ),
                      const SizedBox(width: 6),
                      _PeriodChip(
                        label: AppStrings.periodYear,
                        selected: _period == 'year',
                        onTap: () => _applyPeriod('year'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    dateLabel,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: LedgerColors.inkMuted,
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
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.all(12),
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _SummaryCard(
                                label: AppStrings.totalOrdersQty,
                                value: formatTotalQty(totalOrderQty),
                                accent: LedgerColors.terracotta,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _SummaryCard(
                                label: AppStrings.activeCustomersCount,
                                value: '$uniqueCustomers',
                                accent: LedgerColors.ink,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _SummaryCard(
                                label: AppStrings.totalPaymentsReceived,
                                value: formatTotalQty(totalPayments),
                                accent: LedgerColors.deliveredGreen,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _SummaryCard(
                                label: AppStrings.totalReturnsQty,
                                value: formatTotalQty(totalReturns),
                                accent: LedgerColors.terracottaDark,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _SectionHeader(title: AppStrings.byProduct),
                        if (productRows.isEmpty)
                          _EmptyCard(message: AppStrings.noDataPeriod)
                        else
                          Container(
                            decoration: BoxDecoration(
                              color: LedgerColors.paperAlt,
                              border: Border.all(
                                color: LedgerColors.gridLineStrong,
                                width: 1.5,
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Column(
                              children: List.generate(productRows.length, (i) {
                                final p = productRows[i];
                                final q = byProduct[p.id] ?? 0;
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: i.isEven
                                        ? LedgerColors.paper
                                        : LedgerColors.paperAlt,
                                    border: i == productRows.length - 1
                                        ? null
                                        : const Border(
                                            bottom: BorderSide(
                                              color: LedgerColors.gridLine,
                                            ),
                                          ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          p.brand.isEmpty
                                              ? AppStrings.displayName(p.name)
                                              : '${AppStrings.displayName(p.name)} (${p.brand})',
                                          style: const TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w700,
                                            color: LedgerColors.ink,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        '${formatTotalQty(q)} ${AppStrings.unitLabel(p.unitType)}',
                                        style: const TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.w800,
                                          color: LedgerColors.terracottaDark,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ),
                          ),
                        const SizedBox(height: 16),
                        _SectionHeader(title: AppStrings.byCustomer),
                        if (customerRows.isEmpty)
                          _EmptyCard(message: AppStrings.noDataPeriod)
                        else
                          Container(
                            decoration: BoxDecoration(
                              color: LedgerColors.paperAlt,
                              border: Border.all(
                                color: LedgerColors.gridLineStrong,
                                width: 1.5,
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Column(
                              children: List.generate(customerRows.length, (i) {
                                final c = customerRows[i];
                                final q = byCustomer[c.id] ?? 0;
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: i.isEven
                                        ? LedgerColors.paper
                                        : LedgerColors.paperAlt,
                                    border: i == customerRows.length - 1
                                        ? null
                                        : const Border(
                                            bottom: BorderSide(
                                              color: LedgerColors.gridLine,
                                            ),
                                          ),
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
                                      Text(
                                        formatTotalQty(q),
                                        style: const TextStyle(
                                          fontSize: 21,
                                          fontWeight: FontWeight.w800,
                                          color: LedgerColors.ink,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ),
                          ),
                        const SizedBox(height: 16),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PeriodChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _PeriodChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: selected ? LedgerColors.ink : LedgerColors.paper,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Container(
            height: 46,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected ? LedgerColors.ink : LedgerColors.gridLineStrong,
                width: 1.8,
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: selected ? LedgerColors.paper : LedgerColors.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String label;
  final String value;
  final Color accent;

  const _SummaryCard({
    required this.label,
    required this.value,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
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
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: LedgerColors.inkMuted,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              color: accent,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w800,
          color: LedgerColors.ink,
        ),
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  final String message;

  const _EmptyCard({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: LedgerColors.paperAlt,
        border: Border.all(color: LedgerColors.gridLine),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 16, color: LedgerColors.inkMuted),
      ),
    );
  }
}
