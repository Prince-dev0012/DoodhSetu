---
title: Reports, Share/Export & Settings
tags:
  - doodhsetu
  - codebase
  - screens
  - dashboard
  - pdf
  - settings
  - backup
---

# Reports, Share/Export & Settings

Back to [[00 - Codebase Index|Codebase Index]] | [[00 - Index|Knowledge Base Home]]

> [!abstract] Overview
> Day/Week/Month/Year dashboard & PDF export, table sharing & JSON import/export, and app settings.

## Files
- `lib/screens/dashboard_screen.dart`
- `lib/screens/share_table_screen.dart`
- `lib/screens/settings_screen.dart`

---
## lib/screens/dashboard_screen.dart
```dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/date_utils.dart';
import '../core/local_prefs.dart';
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

  bool _showExtra = false;
  bool _showOrderRow = false;
  bool _showDealerNotes = false;
  Map<String, String> _extraData = {};
  Map<String, String> _orderRowData = {};
  List<Map<String, String>> _dealers = [];
  Map<String, dynamic> _dealerDay = {};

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
    final extraData = await LocalPrefs.getManualRowValues(end, 'extra');
    final orderRowData = await LocalPrefs.getManualRowValues(end, 'order');
    final dealers = await LocalPrefs.getDealers();
    final dealerDay = await LocalPrefs.getDealerDay(end);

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
      _extraData = extraData;
      _orderRowData = orderRowData;
      _dealers = dealers;
      _dealerDay = dealerDay;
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

  Widget _buildManualRowSection(Map<String, String> values) {
    final entries =
        _products.where((p) => (values[p.id] ?? '').isNotEmpty).toList();
    if (entries.isEmpty) return _EmptyCard(message: AppStrings.noDataPeriod);
    return Container(
      decoration: BoxDecoration(
        color: LedgerColors.paperAlt,
        border: Border.all(color: LedgerColors.gridLineStrong, width: 1.5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: List.generate(entries.length, (i) {
          final p = entries[i];
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: i.isEven ? LedgerColors.paper : LedgerColors.paperAlt,
              border: i == entries.length - 1
                  ? null
                  : const Border(bottom: BorderSide(color: LedgerColors.gridLine)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    AppStrings.displayName(p.name),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: LedgerColors.ink,
                    ),
                  ),
                ),
                Text(
                  values[p.id] ?? '',
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: LedgerColors.terracottaDark,
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _buildDealerNotesSection() {
    final amounts = (_dealerDay['amounts'] as Map<String, double>?) ?? {};
    final notes = (_dealerDay['notes'] as Map<String, String>?) ?? {};
    final dluJama = (_dealerDay['dlu_jama'] as double?) ?? 0;
    final dluBaki = (_dealerDay['dlu_baki'] as double?) ?? 0;
    final dluTotal = dluJama - dluBaki;
    final vijayJama = (_dealerDay['vijay_jama'] as double?) ?? 0;
    final vijayBaki = (_dealerDay['vijay_baki'] as double?) ?? 0;
    final dealersTotal = amounts.values.fold<double>(0, (s, v) => s + v);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: LedgerColors.paperTotal,
        border: Border.all(color: LedgerColors.gridLineStrong, width: 1.5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ..._dealers.where((d) => (amounts[d['id']!] ?? 0) > 0).map((d) {
            final id = d['id']!;
            final a = amounts[id] ?? 0;
            final n = notes[id] ?? '';
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${AppStrings.displayName(d['name']!)}${n.isEmpty ? '' : ' ($n)'}',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: LedgerColors.ink,
                      ),
                    ),
                  ),
                  Text(
                    '₹${formatTotalQty(a)}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: LedgerColors.ink,
                    ),
                  ),
                ],
              ),
            );
          }),
          const Divider(color: LedgerColors.gridLineStrong),
          Text(
            '${AppStrings.dealersTotal}: ₹${formatTotalQty(dealersTotal)}',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          Text(
            'Vijay ${AppStrings.jama}: ₹${formatTotalQty(vijayJama)}',
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: LedgerColors.terracottaDark,
            ),
          ),
          Text(
            'DNU ${AppStrings.total} (${AppStrings.jama} − ${AppStrings.baki}): ₹${formatTotalQty(dluTotal)}',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: LedgerColors.deliveredGreen,
            ),
          ),
          if (vijayBaki > 0)
            Text(
              'Vijay ${AppStrings.baki}: ₹${formatTotalQty(vijayBaki)}',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: LedgerColors.deliveredGreen,
              ),
            ),
        ],
      ),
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
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      FilterChip(
                        label: Text(AppStrings.extraRow),
                        selected: _showExtra,
                        selectedColor: LedgerColors.terracotta,
                        labelStyle: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color:
                              _showExtra ? LedgerColors.white : LedgerColors.ink,
                        ),
                        onSelected: (v) => setState(() => _showExtra = v),
                      ),
                      FilterChip(
                        label: Text(AppStrings.orderRow),
                        selected: _showOrderRow,
                        selectedColor: LedgerColors.terracotta,
                        labelStyle: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: _showOrderRow
                              ? LedgerColors.white
                              : LedgerColors.ink,
                        ),
                        onSelected: (v) => setState(() => _showOrderRow = v),
                      ),
                      FilterChip(
                        label: Text(AppStrings.dealerNote),
                        selected: _showDealerNotes,
                        selectedColor: LedgerColors.terracotta,
                        labelStyle: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: _showDealerNotes
                              ? LedgerColors.white
                              : LedgerColors.ink,
                        ),
                        onSelected: (v) => setState(() => _showDealerNotes = v),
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
                        if (_showExtra) ...[
                          _SectionHeader(title: AppStrings.extraRow),
                          _buildManualRowSection(_extraData),
                          const SizedBox(height: 16),
                        ],
                        if (_showOrderRow) ...[
                          _SectionHeader(title: AppStrings.orderRow),
                          _buildManualRowSection(_orderRowData),
                          const SizedBox(height: 16),
                        ],
                        if (_showDealerNotes) ...[
                          _SectionHeader(title: AppStrings.dealerNote),
                          _buildDealerNotesSection(),
                          const SizedBox(height: 16),
                        ],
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
```

---
## lib/screens/share_table_screen.dart
```dart
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../core/date_utils.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/local_db.dart';
import '../models/models.dart';

class ShareTableScreen extends StatefulWidget {
  const ShareTableScreen({super.key});

  @override
  State<ShareTableScreen> createState() => _ShareTableScreenState();
}

class _ShareTableScreenState extends State<ShareTableScreen> {
  String _rangeMode = 'today'; // today | month | custom
  String _startDate = IstDate.today();
  String _endDate = IstDate.today();
  String? _selectedCustomerId; // null = All

  List<Product> _products = [];
  List<Customer> _customers = [];
  List<DailyOrderEntry> _orders = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final allProducts = await LocalDb.instance.getAllProducts();
    final allCustomers = await LocalDb.instance.getAllCustomers();
    final orders = await LocalDb.instance.getEffectiveOrdersForRange(
      _startDate,
      _endDate,
      customerId: _selectedCustomerId,
    );
    final orderedProductIds = orders.map((e) => e.productId).toSet();
    final orderedCustomerIds = orders.map((e) => e.customerId).toSet();

    // Keep all active items PLUS any deactivated/removed item that has
    // stored orders in this date range so past records are never hidden.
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
      _loading = false;
    });
  }

  Future<void> _setRange(String mode) async {
    final now = IstDate.nowIst();
    final fmt = DateFormat('yyyy-MM-dd');
    if (mode == 'today') {
      _startDate = fmt.format(now);
      _endDate = _startDate;
    } else if (mode == 'month') {
      _startDate = fmt.format(DateTime(now.year, now.month, 1));
      _endDate = fmt.format(now);
    } else {
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2024),
        lastDate: DateTime(now.year + 1),
        initialDateRange: DateTimeRange(
          start: fmt.parse(_startDate),
          end: fmt.parse(_endDate),
        ),
      );
      if (picked == null) return;
      _startDate = fmt.format(picked.start);
      _endDate = fmt.format(picked.end);
    }
    setState(() {
      _rangeMode = mode;
      _loading = true;
    });
    await _load();
  }

  Map<String, double> _computeTotals() {
    final totals = <String, double>{for (final p in _products) p.id: 0};
    for (final e in _orders) {
      if (totals.containsKey(e.productId)) {
        totals[e.productId] = (totals[e.productId] ?? 0) + e.quantity;
      }
    }
    return totals;
  }

  String _buildPlainText() {
    final buf = StringBuffer();
    buf.writeln(AppStrings.appTitle);
    buf.writeln('${AppStrings.shareTable}: $_startDate → $_endDate');
    final custName = _selectedCustomerId == null
        ? AppStrings.all
        : AppStrings.displayName(
            _customers
                .firstWhere((c) => c.id == _selectedCustomerId,
                    orElse: () => _customers.first)
                .name,
          );
    buf.writeln('${AppStrings.customer}: $custName');

    // Group strictly PER DAY -> PER CUSTOMER -> PER PRODUCT so every day's
    // order stays visible and shareable independently.
    final byDateCustomer = <String, Map<String, Map<String, double>>>{};
    for (final e in _orders) {
      if (e.quantity <= 0) continue;
      final dateMap = byDateCustomer.putIfAbsent(e.date, () => {});
      final custMap = dateMap.putIfAbsent(e.customerId, () => {});
      custMap[e.productId] = (custMap[e.productId] ?? 0) + e.quantity;
    }

    final sortedDates = byDateCustomer.keys.toList()..sort();
    for (final date in sortedDates) {
      buf.writeln('');
      buf.writeln('=== ${IstDate.formatDisplay(date)} ===');
      final dateMap = byDateCustomer[date]!;
      for (final c in _customers) {
        final custMap = dateMap[c.id];
        if (custMap == null || custMap.isEmpty) continue;
        final parts = <String>[];
        for (final p in _products) {
          final q = custMap[p.id] ?? 0;
          if (q > 0) {
            final label = p.brand.isEmpty
                ? AppStrings.displayName(p.name)
                : '${AppStrings.displayName(p.name)}(${p.brand})';
            parts.add('$label: ${formatTotalQty(q)}');
          }
        }
        if (parts.isNotEmpty) {
          buf.writeln('${AppStrings.displayName(c.name)} — ${parts.join(', ')}');
        }
      }
    }

    buf.writeln('');
    buf.writeln('--------------------');
    final totals = _computeTotals();
    final totalParts = _products
        .where((p) => (totals[p.id] ?? 0) > 0)
        .map((p) => '${AppStrings.displayName(p.name)}(${p.brand}): ${formatTotalQty(totals[p.id]!)}')
        .join(', ');
    buf.writeln('${AppStrings.total}: $totalParts');
    return buf.toString();
  }

  Future<void> _shareText() async {
    await Share.share(_buildPlainText(), subject: AppStrings.shareTable);
  }

  Future<void> _shareJsonSnapshot() async {
    final payload = {
      'app': 'DoodhSetu',
      'format_version': 1,
      'start_date': _startDate,
      'end_date': _endDate,
      'exported_at': IstDate.nowIsoUtc(),
      'daily_order_entries': _orders
          .map((e) => {
                'id': e.id,
                'date': e.date,
                'customer_id': e.customerId,
                'product_id': e.productId,
                'quantity': e.quantity,
                'unit_type': e.unitType,
                'delivered': e.delivered,
                'created_at': e.createdAt,
              })
          .toList(),
    };
    final jsonText = const JsonEncoder.withIndent('  ').convert(payload);
    await Share.share(
      jsonText,
      subject: 'DoodhSetu_${_startDate}_to_$_endDate.json',
    );
  }

  Future<void> _importSnapshot() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json', 'txt'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.first;
      String raw;
      if (file.bytes != null) {
        raw = utf8.decode(file.bytes!);
      } else if (!kIsWeb && file.path != null) {
        raw = await File(file.path!).readAsString();
      } else {
        return;
      }

      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final outcome = await LocalDb.instance.importFullBackup(decoded);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${AppStrings.imported}: ${outcome.inserted}  •  ${AppStrings.skippedDuplicates}: ${outcome.skipped}',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          backgroundColor: LedgerColors.ink,
          duration: const Duration(seconds: 5),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${AppStrings.importError}: $e', style: const TextStyle(fontSize: 17)),
          backgroundColor: LedgerColors.terracottaDark,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final totals = _computeTotals();

    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.shareTable)),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Container(
                    color: LedgerColors.paperHeader,
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: 8,
                          children: [
                            ChoiceChip(
                              label: Text(AppStrings.today),
                              selected: _rangeMode == 'today',
                              selectedColor: LedgerColors.terracotta,
                              labelStyle: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: _rangeMode == 'today'
                                    ? LedgerColors.white
                                    : LedgerColors.ink,
                              ),
                              onSelected: (_) => _setRange('today'),
                            ),
                            ChoiceChip(
                              label: Text(AppStrings.thisMonth),
                              selected: _rangeMode == 'month',
                              selectedColor: LedgerColors.terracotta,
                              labelStyle: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: _rangeMode == 'month'
                                    ? LedgerColors.white
                                    : LedgerColors.ink,
                              ),
                              onSelected: (_) => _setRange('month'),
                            ),
                            ChoiceChip(
                              label: Text(AppStrings.custom),
                              selected: _rangeMode == 'custom',
                              selectedColor: LedgerColors.terracotta,
                              labelStyle: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: _rangeMode == 'custom'
                                    ? LedgerColors.white
                                    : LedgerColors.ink,
                              ),
                              onSelected: (_) => _setRange('custom'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String?>(
                          initialValue: _selectedCustomerId,
                          isExpanded: true,
                          style: const TextStyle(
                            fontFamily: 'NotoSansGujarati',
                            fontSize: 18,
                            color: LedgerColors.ink,
                          ),
                          decoration: InputDecoration(
                            labelText: AppStrings.customer,
                            filled: true,
                            fillColor: LedgerColors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          items: [
                            DropdownMenuItem<String?>(
                              value: null,
                              child: Text(AppStrings.all),
                            ),
                            ..._customers.map(
                              (c) => DropdownMenuItem<String?>(
                                value: c.id,
                                child: Text(AppStrings.displayName(c.name), overflow: TextOverflow.ellipsis),
                              ),
                            ),
                          ],
                          onChanged: (v) async {
                            setState(() {
                              _selectedCustomerId = v;
                              _loading = true;
                            });
                            await _load();
                          },
                        ),
                      ],
                    ),
                  ),
                  const Divider(
                    height: 1,
                    thickness: 2,
                    color: LedgerColors.gridLineStrong,
                  ),
                  // Preview Totals Table
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(12),
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: LedgerColors.white,
                            border: Border.all(
                              color: LedgerColors.gridLineStrong,
                              width: 1.5,
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: SelectableText(
                            _buildPlainText(),
                            style: const TextStyle(
                              fontSize: 17,
                              height: 1.4,
                              color: LedgerColors.ink,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          color: LedgerColors.paperTotal,
                          padding: const EdgeInsets.all(12),
                          child: Wrap(
                            spacing: 14,
                            runSpacing: 8,
                            children: _products
                                .where((p) => (totals[p.id] ?? 0) > 0)
                                .map(
                                  (p) => Text(
                                    '${AppStrings.displayName(p.name)} (${p.brand}): ${formatTotalQty(totals[p.id]!)}',
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color: LedgerColors.terracottaDark,
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Share + Export JSON + Import buttons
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
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: ElevatedButton.icon(
                            onPressed: _shareText,
                            icon: const Icon(Icons.share, size: 24),
                            label: Text(AppStrings.shareText),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: SizedBox(
                                height: 54,
                                child: OutlinedButton.icon(
                                  onPressed: _shareJsonSnapshot,
                                  icon: const Icon(Icons.download, size: 22),
                                  label: Text(AppStrings.exportBackup),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: SizedBox(
                                height: 54,
                                child: OutlinedButton.icon(
                                  onPressed: _importSnapshot,
                                  icon: const Icon(Icons.upload_file, size: 22),
                                  label: Text(AppStrings.importLabel),
                                ),
                              ),
                            ),
                          ],
                        ),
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
## lib/screens/settings_screen.dart
```dart
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/date_utils.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../core/ui_scale.dart';
import '../data/local_db.dart';
import '../data/sync_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String? _lastSync;
  int _pendingCount = 0;
  bool _syncing = false;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  Future<void> _loadStatus() async {
    final lastSync = await LocalDb.instance.getMeta('last_sync_at');
    final pending = await LocalDb.instance.getPendingOutboxCount();
    if (!mounted) return;
    setState(() {
      _lastSync = lastSync;
      _pendingCount = pending;
    });
  }

  Future<void> _runSync() async {
    setState(() {
      _syncing = true;
      _statusMessage = null;
    });
    final res = await SyncService.instance.syncNow();
    await _loadStatus();
    if (!mounted) return;
    setState(() {
      _syncing = false;
      if (!res.configured) {
        _statusMessage = AppStrings.syncOfflineNote;
      } else if (res.error != null) {
        _statusMessage = '${AppStrings.syncFailed}: ${res.error}';
      } else {
        _statusMessage = '${AppStrings.synced} (↑${res.pushed} ↓${res.pulled})';
      }
    });
  }

  Future<void> _importBackup() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json', 'txt'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.first;
      String raw;
      if (file.bytes != null) {
        raw = utf8.decode(file.bytes!);
      } else if (!kIsWeb && file.path != null) {
        raw = await File(file.path!).readAsString();
      } else {
        return;
      }

      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final outcome = await LocalDb.instance.importFullBackup(decoded);
      await _loadStatus();
      if (!mounted) return;
      setState(() {
        _statusMessage =
            '${AppStrings.imported}: ${outcome.inserted}  •  ${AppStrings.skippedDuplicates}: ${outcome.skipped}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = '${AppStrings.importError}: $e';
      });
    }
  }

  Future<void> _exportDatabase() async {
    try {
      final jsonText = await LocalDb.instance.exportFullDatabaseJson();
      final fileName = 'doodhsetu-backup-${IstDate.today()}.json';
      if (kIsWeb) {
        final bytes = Uint8List.fromList(utf8.encode(jsonText));
        await Share.shareXFiles(
          [XFile.fromData(bytes, name: fileName, mimeType: 'application/json')],
          subject: fileName,
        );
      } else {
        final dir = await getTemporaryDirectory();
        final file = File(p.join(dir.path, fileName));
        await file.writeAsString(jsonText);
        await Share.shareXFiles(
          [XFile(file.path, mimeType: 'application/json')],
          subject: fileName,
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = '${AppStrings.importError}: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final configured = SyncService.instance.isConfigured;

    return ValueListenableBuilder<AppLang>(
      valueListenable: AppStrings.language,
      builder: (context, lang, _) {
        return Scaffold(
          appBar: AppBar(title: Text(AppStrings.settings)),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // 1) Language selector (Default English, switchable to Gujarati)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: LedgerColors.paperAlt,
                    border: Border.all(
                      color: LedgerColors.gridLineStrong,
                      width: 1.8,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        AppStrings.languageTitle,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: LedgerColors.ink,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _LangButton(
                              label: 'English',
                              selected: lang == AppLang.en,
                              onTap: () => AppStrings.setLanguage(AppLang.en),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _LangButton(
                              label: 'ગુજરાતી',
                              selected: lang == AppLang.gu,
                              onTap: () => AppStrings.setLanguage(AppLang.gu),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // 2) Text & Button Size Slider
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: LedgerColors.paperAlt,
                    border: Border.all(
                      color: LedgerColors.gridLineStrong,
                      width: 1.8,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ValueListenableBuilder<double>(
                    valueListenable: UiScaleController.instance.scale,
                    builder: (context, scale, _) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            AppStrings.textButtonSize,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: LedgerColors.ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${(scale * 100).round()}%',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              color: LedgerColors.terracotta,
                            ),
                          ),
                          Slider(
                            value: scale,
                            min: UiScaleController.minScale,
                            max: UiScaleController.maxScale,
                            divisions: 11,
                            activeColor: LedgerColors.terracotta,
                            inactiveColor: LedgerColors.gridLine,
                            label: '${(scale * 100).round()}%',
                            onChanged: (v) =>
                                UiScaleController.instance.setScale(v),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                AppStrings.smaller,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: LedgerColors.inkMuted,
                                ),
                              ),
                              Text(
                                AppStrings.bigger,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: LedgerColors.inkMuted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 52 * scale,
                            child: OutlinedButton(
                              onPressed: () => UiScaleController.instance
                                  .setScale(UiScaleController.defaultScale),
                              child: Text(AppStrings.zoomReset),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),

                const SizedBox(height: 16),

                // 3) Backup & Sync Status
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: LedgerColors.paperAlt,
                    border: Border.all(
                      color: LedgerColors.gridLineStrong,
                      width: 1.8,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        AppStrings.backupStatus,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: LedgerColors.ink,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _StatusRow(
                        label: AppStrings.cloudSync,
                        value: configured
                            ? AppStrings.connected
                            : AppStrings.offlineOnly,
                        valueColor: configured
                            ? LedgerColors.deliveredGreen
                            : LedgerColors.terracottaDark,
                      ),
                      const SizedBox(height: 8),
                      _StatusRow(
                        label: AppStrings.pending,
                        value: '$_pendingCount',
                        valueColor: _pendingCount == 0
                            ? LedgerColors.deliveredGreen
                            : LedgerColors.terracottaDark,
                      ),
                      const SizedBox(height: 8),
                      _StatusRow(
                        label: AppStrings.lastSync,
                        value: _lastSync == null
                            ? AppStrings.never
                            : _lastSync!.replaceFirst('T', ' ').substring(0, 16),
                        valueColor: LedgerColors.ink,
                      ),
                      const SizedBox(height: 8),
                      _StatusRow(
                        label: AppStrings.nightlyBackup,
                        value: 'Google Drive',
                        valueColor: LedgerColors.inkMuted,
                      ),
                      if (_statusMessage != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          _statusMessage!,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: LedgerColors.ink,
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      SizedBox(
                        height: 56,
                        child: ElevatedButton.icon(
                          onPressed: _syncing ? null : _runSync,
                          icon: _syncing
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: LedgerColors.white,
                                  ),
                                )
                              : const Icon(Icons.sync, size: 26),
                          label: Text(AppStrings.syncNow),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 56,
                        child: OutlinedButton.icon(
                          onPressed: _importBackup,
                          icon: const Icon(Icons.upload_file, size: 24),
                          label: Text(AppStrings.importBackup),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 56,
                        child: OutlinedButton.icon(
                          onPressed: _exportDatabase,
                          icon: const Icon(Icons.download, size: 24),
                          label: Text(AppStrings.exportDatabase),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _LangButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _LangButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? LedgerColors.ink : LedgerColors.paper,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? LedgerColors.ink : LedgerColors.gridLineStrong,
              width: 2,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: selected ? LedgerColors.paper : LedgerColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;

  const _StatusRow({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 16, color: LedgerColors.inkMuted),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}
```
