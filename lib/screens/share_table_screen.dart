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
      final list = (decoded['daily_order_entries'] as List<dynamic>? ?? [])
          .cast<Map<String, dynamic>>();

      final outcome = await LocalDb.instance.importOrderRows(list);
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
