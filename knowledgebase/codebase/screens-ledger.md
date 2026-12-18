---
title: Ledger, Orders & Dealers Screens
tags:
  - doodhsetu
  - codebase
  - screens
  - ledger
  - orders
  - dealers
  - dnu
---

# Ledger, Orders & Dealers Screens

Back to [[00 - Codebase Index|Codebase Index]] | [[00 - Index|Knowledge Base Home]]

> [!abstract] Overview
> Main zoomable register grid, customer order view (with Kal nu Jama/Baki), order entry, and dealers screen (DNU & Vijay Bill).

## Files
- `lib/screens/register_screen.dart`
- `lib/screens/customer_order_view_screen.dart`
- `lib/screens/order_entry_screen.dart`
- `lib/screens/dealers_screen.dart`

---
## lib/screens/register_screen.dart
```dart
import 'package:flutter/material.dart';

import '../core/date_utils.dart';
import '../core/local_prefs.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/local_db.dart';
import '../data/sync_service.dart';
import '../models/models.dart';
import 'customer_order_view_screen.dart';
import 'customers_screen.dart';
import 'dashboard_screen.dart';
import 'dealers_screen.dart';
import 'order_entry_screen.dart';
import 'payments_screen.dart';
import 'products_screen.dart';
import 'returns_screen.dart';
import 'settings_screen.dart';
import 'share_table_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen>
    with WidgetsBindingObserver {
  String _selectedDate = IstDate.today();
  bool _loading = true;

  List<Product> _products = [];
  List<Customer> _customers = [];
  // customerId -> (productId -> DailyOrderEntry)
  Map<String, Map<String, DailyOrderEntry>> _orderMap = {};
  // productId -> live column total
  Map<String, double> _totals = {};
  // customerId -> order Total ₹, daily Jama, and Baki (including extra pending)
  Map<String, double> _rowOrderTotals = {};
  Map<String, double> _rowJama = {};
  Map<String, double> _rowBaki = {};
  double _grandOrderTotal = 0;
  double _grandJamaTotal = 0;
  double _grandBakiTotal = 0;
  // Manual bottom rows: "Extra" and "Order" (no auto-fill)
  Map<String, String> _extraRow = {};
  Map<String, String> _orderRow = {};

  // Synchronized scroll controllers for pinned header, pinned name column,
  // scrollable body, and pinned TOTAL row.
  final ScrollController _headerHScroll = ScrollController();
  final ScrollController _bodyHScroll = ScrollController();
  final ScrollController _totalHScroll = ScrollController();
  final ScrollController _namesVScroll = ScrollController();
  final ScrollController _bodyVScroll = ScrollController();

  bool _syncingH = false;
  bool _syncingV = false;

  // Pinch-to-zoom scale factor applied cleanly to cell dimensions.
  double _zoom = 1.0;
  double _baseZoom = 1.0;
  static const double _minZoom = 0.72;
  static const double _maxZoom = 1.80;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _headerHScroll.addListener(() => _syncHorizontal(_headerHScroll));
    _bodyHScroll.addListener(() => _syncHorizontal(_bodyHScroll));
    _totalHScroll.addListener(() => _syncHorizontal(_totalHScroll));
    _namesVScroll.addListener(() => _syncVertical(_namesVScroll));
    _bodyVScroll.addListener(() => _syncVertical(_bodyVScroll));
    _loadData();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      SyncService.instance.syncNow().then((res) {
        if (res.pulled > 0 && mounted) _loadData();
      });
    }
  }

  void _syncHorizontal(ScrollController source) {
    if (_syncingH || !source.hasClients) return;
    _syncingH = true;
    final offset = source.offset;
    for (final ctrl in [_headerHScroll, _bodyHScroll, _totalHScroll]) {
      if (ctrl != source && ctrl.hasClients && ctrl.offset != offset) {
        final max = ctrl.position.maxScrollExtent;
        ctrl.jumpTo(offset.clamp(0.0, max));
      }
    }
    _syncingH = false;
  }

  void _syncVertical(ScrollController source) {
    if (_syncingV || !source.hasClients) return;
    _syncingV = true;
    final offset = source.offset;
    for (final ctrl in [_namesVScroll, _bodyVScroll]) {
      if (ctrl != source && ctrl.hasClients && ctrl.offset != offset) {
        final max = ctrl.position.maxScrollExtent;
        ctrl.jumpTo(offset.clamp(0.0, max));
      }
    }
    _syncingV = false;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _headerHScroll.dispose();
    _bodyHScroll.dispose();
    _totalHScroll.dispose();
    _namesVScroll.dispose();
    _bodyVScroll.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final allProducts = await LocalDb.instance.getAllProducts();
    final allCustomers = await LocalDb.instance.getAllCustomers();
    final orders = await LocalDb.instance.getEffectiveOrdersForDate(_selectedDate);
    final extraRow = await LocalPrefs.getManualRowValues(_selectedDate, 'extra');
    final orderRow = await LocalPrefs.getManualRowValues(_selectedDate, 'order');

    final orderedProductIds =
        orders.where((e) => e.quantity > 0).map((e) => e.productId).toSet();
    final orderedCustomerIds =
        orders.where((e) => e.quantity > 0).map((e) => e.customerId).toSet();

    // Always show active items, PLUS any deactivated/removed customer or
    // product that has a stored order on this date so history is safe.
    final products = allProducts
        .where((p) => p.active || orderedProductIds.contains(p.id))
        .toList();
    final customers = allCustomers
        .where((c) => c.active || orderedCustomerIds.contains(c.id))
        .toList();

    final orderMap = <String, Map<String, DailyOrderEntry>>{};
    final totals = <String, double>{for (final p in products) p.id: 0};
    final rowOrderTotals = <String, double>{};
    final rowJama = <String, double>{};
    final rowBaki = <String, double>{};
    double grandOrderTotal = 0;
    double grandJamaTotal = 0;
    double grandBakiTotal = 0;

    for (final entry in orders) {
      orderMap.putIfAbsent(entry.customerId, () => {})[entry.productId] = entry;
      if (totals.containsKey(entry.productId)) {
        totals[entry.productId] = (totals[entry.productId] ?? 0) + entry.quantity;
      }
    }

    final prevDate = IstDate.previousDay(_selectedDate);
    for (final c in customers) {
      final custPrices = await LocalPrefs.getCustomerProductPrices(c.id);
      double orderTotal = 0;
      final cOrders = orderMap[c.id] ?? {};
      for (final e in cOrders.values) {
        orderTotal += e.quantity * (custPrices[e.productId] ?? 0.0);
      }
      // Total ₹ = today's SUM(qty × customer_product_price).
      // Jama is strictly manual (no prefill); Baki prefills from yesterday.
      final jamaRaw =
          await LocalDb.instance.getMeta('table_jama_${_selectedDate}_${c.id}');
      final jama = jamaRaw == null ? 0.0 : (double.tryParse(jamaRaw) ?? 0.0);

      var bakiRaw = await LocalDb.instance
          .getMeta('baki_override_${_selectedDate}_${c.id}');
      bakiRaw ??=
          await LocalDb.instance.getMeta('baki_override_${prevDate}_${c.id}');
      final baki = bakiRaw == null ? 0.0 : (double.tryParse(bakiRaw) ?? 0.0);

      rowOrderTotals[c.id] = orderTotal;
      rowJama[c.id] = jama;
      rowBaki[c.id] = baki;
      grandOrderTotal += orderTotal;
      grandJamaTotal += jama;
      grandBakiTotal += baki;
    }

    if (!mounted) return;
    setState(() {
      _products = products;
      _customers = customers;
      _orderMap = orderMap;
      _totals = totals;
      _rowOrderTotals = rowOrderTotals;
      _rowJama = rowJama;
      _rowBaki = rowBaki;
      _grandOrderTotal = grandOrderTotal;
      _grandJamaTotal = grandJamaTotal;
      _grandBakiTotal = grandBakiTotal;
      _extraRow = extraRow;
      _orderRow = orderRow;
      _loading = false;
    });
  }

  Future<void> _switchDate(String date) async {
    if (_selectedDate == date) return;
    setState(() {
      _selectedDate = date;
      _loading = true;
    });
    await _loadData();
  }

  Future<void> _openOrderEntry({Customer? customer}) async {
    final result = await Navigator.of(context).push<Object?>(
      MaterialPageRoute(
        builder: (_) => OrderEntryScreen(
          date: _selectedDate,
          customers: _customers,
          products: _products,
          initialCustomer: customer,
        ),
      ),
    );
    if (result is Customer) {
      await _loadData();
      if (!mounted) return;
      await _openCustomerView(result);
    } else if (result == true) {
      await _loadData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.saved,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          backgroundColor: LedgerColors.deliveredGreen,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _openCustomerView(Customer customer) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CustomerOrderViewScreen(
          date: _selectedDate,
          customer: customer,
          allCustomers: _customers,
          products: _products,
        ),
      ),
    );
    // Always refresh immediately when returning so edits appear right away.
    await _loadData();
  }

  Future<void> _pickAnyDate() async {
    final now = IstDate.nowIst();
    final parts = _selectedDate.split('-').map(int.parse).toList();
    final initial = DateTime(parts[0], parts[1], parts[2]);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2024),
      lastDate: DateTime(now.year + 1),
    );
    if (picked == null) return;
    final iso =
        '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    await _switchDate(iso);
  }

  Future<void> _openScreen(Widget screen) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => screen),
    );
    // Always refresh immediately when returning from any screen.
    await _loadData();
  }

  void _showQuickMenu() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LedgerColors.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                AppStrings.menu,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: LedgerColors.ink,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 58,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _openScreen(const CustomersScreen());
                  },
                  icon: const Icon(Icons.people, size: 26),
                  label: Text(AppStrings.customers),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 58,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _openScreen(const ProductsScreen());
                  },
                  icon: const Icon(Icons.inventory_2, size: 26),
                  label: Text(AppStrings.products),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 58,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _openScreen(const PaymentsScreen());
                  },
                  icon: const Icon(Icons.payments, size: 26),
                  label: Text(AppStrings.payments),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 58,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _openScreen(const ReturnsScreen());
                  },
                  icon: const Icon(Icons.assignment_return, size: 26),
                  label: Text(AppStrings.returnsLabel),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 58,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _openScreen(const ShareTableScreen());
                  },
                  icon: const Icon(Icons.share, size: 26),
                  label: Text(AppStrings.shareTable),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 58,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _openScreen(const DashboardScreen());
                  },
                  icon: const Icon(Icons.bar_chart, size: 26),
                  label: Text(AppStrings.dashboard),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 58,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _openScreen(const SettingsScreen());
                  },
                  icon: const Icon(Icons.settings, size: 26),
                  label: Text(AppStrings.settings),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _editJamaCell(Customer customer) async {
    final cur = _rowJama[customer.id] ?? 0;
    final prevDate = IstDate.previousDay(_selectedDate);
    final prevRaw =
        await LocalDb.instance.getMeta('table_jama_${prevDate}_${customer.id}');
    final prevVal = prevRaw == null ? 0.0 : (double.tryParse(prevRaw) ?? 0.0);
    if (!mounted) return;
    final val = await showDialog<String>(
      context: context,
      builder: (_) => _ManualCellDialog(
        title: '${AppStrings.jama} — ${AppStrings.displayName(customer.name)}',
        subtitle: '${AppStrings.kalNuJama}: ₹${formatTotalQty(prevVal < 0 ? 0 : prevVal)}',
        initialValue: cur <= 0 ? '' : formatTotalQty(cur),
      ),
    );
    if (val == null) return;
    final amount = double.tryParse(val.trim()) ?? 0;
    await LocalDb.instance.setMeta(
      'table_jama_${_selectedDate}_${customer.id}',
      formatTotalQty(amount),
    );
    await _loadData();
  }

  Future<void> _editBakiCell(Customer customer) async {
    final cur = _rowBaki[customer.id] ?? 0;
    final prevDate = IstDate.previousDay(_selectedDate);
    final prevRaw = await LocalDb.instance
        .getMeta('baki_override_${prevDate}_${customer.id}');
    final prevVal = prevRaw == null ? 0.0 : (double.tryParse(prevRaw) ?? 0.0);
    if (!mounted) return;
    final val = await showDialog<String>(
      context: context,
      builder: (_) => _ManualCellDialog(
        title: '${AppStrings.baki} — ${AppStrings.displayName(customer.name)}',
        subtitle: '${AppStrings.kalNuBaki}: ₹${formatTotalQty(prevVal < 0 ? 0 : prevVal)}',
        initialValue: cur <= 0 ? '' : formatTotalQty(cur),
      ),
    );
    if (val == null) return;
    final amount = double.tryParse(val.trim()) ?? 0;
    await LocalDb.instance.setMeta(
      'baki_override_${_selectedDate}_${customer.id}',
      formatTotalQty(amount),
    );
    await _loadData();
  }

  void _openDealersScreen() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => DealersScreen(initialDate: _selectedDate),
      ),
    );
  }

  Future<void> _editManualCell(String rowKey, Product product) async {
    final currentMap = rowKey == 'extra' ? _extraRow : _orderRow;
    final rowTitle = rowKey == 'extra' ? AppStrings.extraRow : AppStrings.orderRow;
    final val = await showDialog<String>(
      context: context,
      builder: (_) => _ManualCellDialog(
        title: '$rowTitle — ${AppStrings.displayName(product.name)}',
        initialValue: currentMap[product.id] ?? '',
      ),
    );
    if (val == null) return;
    await LocalPrefs.setManualRowValue(_selectedDate, rowKey, product.id, val);
    final updated = await LocalPrefs.getManualRowValues(_selectedDate, rowKey);
    if (!mounted) return;
    setState(() {
      if (rowKey == 'extra') {
        _extraRow = updated;
      } else {
        _orderRow = updated;
      }
    });
  }

  void _showDealerNoteSheet() {
    _openDealersScreen();
  }

  @override
  Widget build(BuildContext context) {
    final today = IstDate.today();
    final yesterday = IstDate.yesterday();
    final isToday = _selectedDate == today;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppStrings.appTitle,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              IstDate.formatDisplay(_selectedDate),
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: LedgerColors.paperHeader,
              ),
            ),
          ],
        ),
        actions: [
          if ((_zoom - 1.0).abs() > 0.05)
            TextButton.icon(
              onPressed: () => setState(() => _zoom = 1.0),
              icon: const Icon(Icons.zoom_out_map, color: LedgerColors.paper, size: 20),
              label: Text(
                '${(_zoom * 100).round()}%',
                style: const TextStyle(
                  color: LedgerColors.paper,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          IconButton(
            tooltip: AppStrings.menu,
            icon: const Icon(Icons.menu, size: 30, color: LedgerColors.paper),
            onPressed: _showQuickMenu,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // One-tap Today / Yesterday / Any Date toggle
            Container(
              color: LedgerColors.paperHeader,
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
              child: Row(
                children: [
                  Expanded(
                    child: _DateTab(
                      label: AppStrings.today,
                      selected: isToday,
                      onTap: () => _switchDate(today),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _DateTab(
                      label: AppStrings.yesterday,
                      selected: _selectedDate == yesterday,
                      onTap: () => _switchDate(yesterday),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _DateTab(
                      label: _selectedDate != today && _selectedDate != yesterday
                          ? IstDate.formatDisplay(_selectedDate).substring(0, 6)
                          : AppStrings.pickDate,
                      selected:
                          _selectedDate != today && _selectedDate != yesterday,
                      onTap: _pickAnyDate,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, thickness: 2, color: LedgerColors.gridLineStrong),

            // Zoomable two-way scrolling ledger register table
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _buildRegisterTable(),
            ),

            // Bottom action bar: + New Order + Dealer Note (1 tap each, >= 56dp)
            Container(
              decoration: const BoxDecoration(
                color: LedgerColors.paperHeader,
                border: Border(
                  top: BorderSide(color: LedgerColors.gridLineStrong, width: 2),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: SizedBox(
                      height: 58,
                      child: ElevatedButton(
                        onPressed: () => _openOrderEntry(),
                        child: Text(
                          AppStrings.newOrder,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 58,
                      child: OutlinedButton(
                        onPressed: _showDealerNoteSheet,
                        child: Text(
                          AppStrings.dealerNote,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 15, height: 1.15),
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
    );
  }

  Widget _buildRegisterTable() {
    final nameColW = 166.0 * _zoom;
    final prodColW = 114.0 * _zoom;
    final totalColW = 110.0 * _zoom;
    final headerH = 74.0 * _zoom;
    final rowH = 60.0 * _zoom;
    final totalH = 64.0 * _zoom;
    final qtyFont = (22.0 * _zoom).clamp(15.0, 34.0);
    final totalFont = (23.0 * _zoom).clamp(16.0, 36.0);
    final nameFont = (17.0 * _zoom).clamp(13.0, 26.0);
    final headerFont = (15.0 * _zoom).clamp(11.0, 22.0);
    // Product columns + Total ₹ + Jama + Baki
    final totalGridW = (prodColW * _products.length) + (totalColW * 3);

    return GestureDetector(
      onScaleStart: (_) => _baseZoom = _zoom,
      onScaleUpdate: (details) {
        if ((details.scale - 1.0).abs() < 0.01) return;
        final next = (_baseZoom * details.scale).clamp(_minZoom, _maxZoom);
        if (next != _zoom) {
          setState(() => _zoom = next);
        }
      },
      child: Column(
        children: [
          // 1) Pinned Header Row (Corner + horizontally scrollable product headers)
          SizedBox(
            height: headerH,
            child: Row(
              children: [
                Container(
                  width: nameColW,
                  height: headerH,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  alignment: Alignment.centerLeft,
                  decoration: const BoxDecoration(
                    color: LedgerColors.paperHeader,
                    border: Border(
                      right: BorderSide(color: LedgerColors.gridLineStrong, width: 2),
                      bottom: BorderSide(color: LedgerColors.gridLineStrong, width: 2),
                    ),
                  ),
                  child: Text(
                    AppStrings.customer,
                    style: TextStyle(
                      fontSize: headerFont + 1,
                      fontWeight: FontWeight.w800,
                      color: LedgerColors.ink,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    controller: _headerHScroll,
                    scrollDirection: Axis.horizontal,
                    physics: const ClampingScrollPhysics(),
                    child: SizedBox(
                      width: totalGridW,
                      height: headerH,
                      child: Row(
                        children: [
                          ..._products.map((product) {
                            return Container(
                              width: prodColW,
                              height: headerH,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 6,
                              ),
                              decoration: const BoxDecoration(
                                color: LedgerColors.paperHeader,
                                border: Border(
                                  right: BorderSide(color: LedgerColors.gridLine, width: 1.2),
                                  bottom: BorderSide(color: LedgerColors.gridLineStrong, width: 2),
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    AppStrings.displayName(product.name),
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: headerFont,
                                      fontWeight: FontWeight.w800,
                                      color: LedgerColors.ink,
                                      height: 1.1,
                                    ),
                                  ),
                                  if (product.brand.isNotEmpty)
                                    Text(
                                      product.brand,
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: (headerFont - 2).clamp(10.0, 18.0),
                                        fontWeight: FontWeight.w600,
                                        color: LedgerColors.terracottaDark,
                                      ),
                                    ),
                                ],
                              ),
                            );
                          }),
                          // End Total ₹ + Jama + Baki column headers
                          Container(
                            width: totalColW,
                            height: headerH,
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(
                              color: LedgerColors.paperTotal,
                              border: Border(
                                left: BorderSide(color: LedgerColors.gridLineStrong, width: 1.8),
                                right: BorderSide(color: LedgerColors.gridLine, width: 1.2),
                                bottom: BorderSide(color: LedgerColors.gridLineStrong, width: 2),
                              ),
                            ),
                            child: Text(
                              AppStrings.totalPriceCol,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: headerFont + 1,
                                fontWeight: FontWeight.w900,
                                color: LedgerColors.ink,
                              ),
                            ),
                          ),
                          Container(
                            width: totalColW,
                            height: headerH,
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(
                              color: LedgerColors.paperTotal,
                              border: Border(
                                right: BorderSide(color: LedgerColors.gridLine, width: 1.2),
                                bottom: BorderSide(color: LedgerColors.gridLineStrong, width: 2),
                              ),
                            ),
                            child: Text(
                              AppStrings.jama,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: headerFont + 1,
                                fontWeight: FontWeight.w900,
                                color: LedgerColors.deliveredGreen,
                              ),
                            ),
                          ),
                          Container(
                            width: totalColW,
                            height: headerH,
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(
                              color: LedgerColors.paperTotal,
                              border: Border(
                                bottom: BorderSide(color: LedgerColors.gridLineStrong, width: 2),
                              ),
                            ),
                            child: Text(
                              AppStrings.baki,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: headerFont + 1,
                                fontWeight: FontWeight.w900,
                                color: LedgerColors.terracottaDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 2) Vertically Scrollable Body (Pinned Left Names + 2D Scrollable Cells)
          Expanded(
            child: Row(
              children: [
                // Pinned Customer Names Column
                SizedBox(
                  width: nameColW,
                  child: ListView.builder(
                    controller: _namesVScroll,
                    physics: const ClampingScrollPhysics(),
                    itemCount: _customers.length + 2,
                    itemExtent: rowH,
                    itemBuilder: (context, r) {
                      if (r >= _customers.length) {
                        final isExtra = r == _customers.length;
                        final label = isExtra
                            ? AppStrings.extraRow
                            : AppStrings.orderRow;
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          alignment: Alignment.centerLeft,
                          decoration: const BoxDecoration(
                            color: LedgerColors.paperHeader,
                            border: Border(
                              right: BorderSide(
                                color: LedgerColors.gridLineStrong,
                                width: 2,
                              ),
                              bottom: BorderSide(
                                color: LedgerColors.gridLineStrong,
                                width: 1.5,
                              ),
                            ),
                          ),
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: nameFont,
                              fontWeight: FontWeight.w900,
                              color: LedgerColors.terracottaDark,
                            ),
                          ),
                        );
                      }
                      final customer = _customers[r];
                      return InkWell(
                        onTap: () => _openCustomerView(customer),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          alignment: Alignment.centerLeft,
                          decoration: BoxDecoration(
                            color: r.isEven
                                ? LedgerColors.paper
                                : LedgerColors.paperAlt,
                            border: const Border(
                              right: BorderSide(
                                color: LedgerColors.gridLineStrong,
                                width: 2,
                              ),
                              bottom: BorderSide(
                                color: LedgerColors.gridLine,
                                width: 1.2,
                              ),
                            ),
                          ),
                          child: Text(
                            AppStrings.displayName(customer.name),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: nameFont,
                              fontWeight: FontWeight.w700,
                              color: LedgerColors.ink,
                              height: 1.15,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // Scrollable Quantity Grid
                Expanded(
                  child: SingleChildScrollView(
                    controller: _bodyHScroll,
                    scrollDirection: Axis.horizontal,
                    physics: const ClampingScrollPhysics(),
                    child: SizedBox(
                      width: totalGridW,
                      child: ListView.builder(
                        controller: _bodyVScroll,
                        physics: const ClampingScrollPhysics(),
                        itemCount: _customers.length + 2,
                        itemExtent: rowH,
                        itemBuilder: (context, r) {
                          if (r >= _customers.length) {
                            final rowKey =
                                r == _customers.length ? 'extra' : 'order';
                            final values =
                                rowKey == 'extra' ? _extraRow : _orderRow;
                            return Row(
                              children: [
                                ..._products.map((product) {
                                  final val = values[product.id] ?? '';
                                  return InkWell(
                                    onTap: () =>
                                        _editManualCell(rowKey, product),
                                    child: Container(
                                      width: prodColW,
                                      height: rowH,
                                      alignment: Alignment.center,
                                      decoration: const BoxDecoration(
                                        color: LedgerColors.paperHeader,
                                        border: Border(
                                          right: BorderSide(
                                            color: LedgerColors.gridLine,
                                            width: 1.2,
                                          ),
                                          bottom: BorderSide(
                                            color: LedgerColors.gridLineStrong,
                                            width: 1.5,
                                          ),
                                        ),
                                      ),
                                      child: Text(
                                        val,
                                        style: TextStyle(
                                          fontSize: qtyFont - 1,
                                          fontWeight: FontWeight.w800,
                                          color: LedgerColors.terracottaDark,
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                                Container(
                                  width: totalColW * 3,
                                  height: rowH,
                                  decoration: const BoxDecoration(
                                    color: LedgerColors.paperHeader,
                                    border: Border(
                                      left: BorderSide(
                                        color: LedgerColors.gridLineStrong,
                                        width: 1.8,
                                      ),
                                      bottom: BorderSide(
                                        color: LedgerColors.gridLineStrong,
                                        width: 1.5,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }
                          final customer = _customers[r];
                          final custOrders = _orderMap[customer.id] ?? {};
                          final rowBg = r.isEven
                              ? LedgerColors.paper
                              : LedgerColors.paperAlt;
                          return Row(
                            children: [
                              ..._products.map((product) {
                                final entry = custOrders[product.id];
                                final qtyText =
                                    entry == null ? '' : formatQty(entry.quantity);
                                return InkWell(
                                  onTap: () => _openCustomerView(customer),
                                  child: Container(
                                    width: prodColW,
                                    height: rowH,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: rowBg,
                                      border: const Border(
                                        right: BorderSide(
                                          color: LedgerColors.gridLine,
                                          width: 1.2,
                                        ),
                                        bottom: BorderSide(
                                          color: LedgerColors.gridLine,
                                          width: 1.2,
                                        ),
                                      ),
                                    ),
                                    child: Text(
                                      qtyText,
                                      style: TextStyle(
                                        fontSize: qtyFont,
                                        fontWeight: FontWeight.w800,
                                        color: LedgerColors.ink,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }),
                              // End Total ₹ + Jama + Baki cells
                              InkWell(
                                onTap: () => _openCustomerView(customer),
                                child: Container(
                                  width: totalColW,
                                  height: rowH,
                                  alignment: Alignment.center,
                                  decoration: const BoxDecoration(
                                    color: LedgerColors.paperTotal,
                                    border: Border(
                                      left: BorderSide(
                                        color: LedgerColors.gridLineStrong,
                                        width: 1.8,
                                      ),
                                      right: BorderSide(
                                        color: LedgerColors.gridLine,
                                        width: 1.2,
                                      ),
                                      bottom: BorderSide(
                                        color: LedgerColors.gridLine,
                                        width: 1.2,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    (_rowOrderTotals[customer.id] ?? 0) <= 0
                                        ? ''
                                        : '₹${formatTotalQty(_rowOrderTotals[customer.id]!)}',
                                    style: TextStyle(
                                      fontSize: (qtyFont - 2).clamp(13.0, 26.0),
                                      fontWeight: FontWeight.w800,
                                      color: LedgerColors.ink,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              InkWell(
                                onTap: () => _editJamaCell(customer),
                                child: Container(
                                  width: totalColW,
                                  height: rowH,
                                  alignment: Alignment.center,
                                  decoration: const BoxDecoration(
                                    color: LedgerColors.paperTotal,
                                    border: Border(
                                      right: BorderSide(
                                        color: LedgerColors.gridLine,
                                        width: 1.2,
                                      ),
                                      bottom: BorderSide(
                                        color: LedgerColors.gridLine,
                                        width: 1.2,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    (_rowJama[customer.id] ?? 0) <= 0
                                        ? ''
                                        : '₹${formatTotalQty(_rowJama[customer.id]!)}',
                                    style: TextStyle(
                                      fontSize: (qtyFont - 2).clamp(13.0, 26.0),
                                      fontWeight: FontWeight.w800,
                                      color: LedgerColors.deliveredGreen,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              InkWell(
                                onTap: () => _editBakiCell(customer),
                                child: Container(
                                  width: totalColW,
                                  height: rowH,
                                  alignment: Alignment.center,
                                  decoration: const BoxDecoration(
                                    color: LedgerColors.paperTotal,
                                    border: Border(
                                      bottom: BorderSide(
                                        color: LedgerColors.gridLine,
                                        width: 1.2,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    (_rowBaki[customer.id] ?? 0) <= 0
                                        ? ''
                                        : '₹${formatTotalQty(_rowBaki[customer.id]!)}',
                                    style: TextStyle(
                                      fontSize: (qtyFont - 2).clamp(13.0, 26.0),
                                      fontWeight: FontWeight.w900,
                                      color: LedgerColors.terracottaDark,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 3) Pinned TOTAL Row at the Bottom
          SizedBox(
            height: totalH,
            child: Row(
              children: [
                Container(
                  width: nameColW,
                  height: totalH,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  alignment: Alignment.centerLeft,
                  decoration: const BoxDecoration(
                    color: LedgerColors.paperTotal,
                    border: Border(
                      top: BorderSide(color: LedgerColors.gridLineStrong, width: 2.2),
                      right: BorderSide(color: LedgerColors.gridLineStrong, width: 2),
                    ),
                  ),
                  child: Text(
                    AppStrings.total,
                    style: TextStyle(
                      fontSize: (19 * _zoom).clamp(14.0, 28.0),
                      fontWeight: FontWeight.w900,
                      color: LedgerColors.terracottaDark,
                    ),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    controller: _totalHScroll,
                    scrollDirection: Axis.horizontal,
                    physics: const ClampingScrollPhysics(),
                    child: SizedBox(
                      width: totalGridW,
                      height: totalH,
                      child: Row(
                        children: [
                          ..._products.map((product) {
                            final total = _totals[product.id] ?? 0;
                            return Container(
                              width: prodColW,
                              height: totalH,
                              alignment: Alignment.center,
                              decoration: const BoxDecoration(
                                color: LedgerColors.paperTotal,
                                border: Border(
                                  top: BorderSide(
                                    color: LedgerColors.gridLineStrong,
                                    width: 2.2,
                                  ),
                                  right: BorderSide(
                                    color: LedgerColors.gridLine,
                                    width: 1.2,
                                  ),
                                ),
                              ),
                              child: Text(
                                formatTotalQty(total),
                                style: TextStyle(
                                  fontSize: totalFont,
                                  fontWeight: FontWeight.w900,
                                  color: LedgerColors.terracottaDark,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            );
                          }),
                          // Grand Total ₹ + Grand Jama + Grand Baki cells
                          Container(
                            width: totalColW,
                            height: totalH,
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(
                              color: LedgerColors.paperTotal,
                              border: Border(
                                top: BorderSide(
                                  color: LedgerColors.gridLineStrong,
                                  width: 2.2,
                                ),
                                left: BorderSide(
                                  color: LedgerColors.gridLineStrong,
                                  width: 1.8,
                                ),
                                right: BorderSide(
                                  color: LedgerColors.gridLine,
                                  width: 1.2,
                                ),
                              ),
                            ),
                            child: Text(
                              '₹${formatTotalQty(_grandOrderTotal)}',
                              style: TextStyle(
                                fontSize: (totalFont - 3).clamp(13.0, 28.0),
                                fontWeight: FontWeight.w900,
                                color: LedgerColors.ink,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          Container(
                            width: totalColW,
                            height: totalH,
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(
                              color: LedgerColors.paperTotal,
                              border: Border(
                                top: BorderSide(
                                  color: LedgerColors.gridLineStrong,
                                  width: 2.2,
                                ),
                                right: BorderSide(
                                  color: LedgerColors.gridLine,
                                  width: 1.2,
                                ),
                              ),
                            ),
                            child: Text(
                              '₹${formatTotalQty(_grandJamaTotal)}',
                              style: TextStyle(
                                fontSize: (totalFont - 3).clamp(13.0, 28.0),
                                fontWeight: FontWeight.w900,
                                color: LedgerColors.deliveredGreen,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          Container(
                            width: totalColW,
                            height: totalH,
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(
                              color: LedgerColors.paperTotal,
                              border: Border(
                                top: BorderSide(
                                  color: LedgerColors.gridLineStrong,
                                  width: 2.2,
                                ),
                              ),
                            ),
                            child: Text(
                              '₹${formatTotalQty(_grandBakiTotal)}',
                              style: TextStyle(
                                fontSize: (totalFont - 3).clamp(13.0, 28.0),
                                fontWeight: FontWeight.w900,
                                color: LedgerColors.terracottaDark,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ManualCellDialog extends StatefulWidget {
  final String title;
  final String? subtitle;
  final String initialValue;

  const _ManualCellDialog({
    required this.title,
    this.subtitle,
    required this.initialValue,
  });

  @override
  State<_ManualCellDialog> createState() => _ManualCellDialogState();
}

class _ManualCellDialogState extends State<_ManualCellDialog> {
  late final TextEditingController _ctrl =
      TextEditingController(text: widget.initialValue);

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
          fontSize: 19,
          fontWeight: FontWeight.w800,
          color: LedgerColors.ink,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.subtitle != null) ...[
            Text(
              widget.subtitle!,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: LedgerColors.inkMuted,
              ),
            ),
            const SizedBox(height: 8),
          ],
          TextField(
            controller: _ctrl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            decoration: InputDecoration(
              hintText: '0',
              filled: true,
              fillColor: LedgerColors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(AppStrings.close),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text.trim()),
          child: Text(AppStrings.save),
        ),
      ],
    );
  }
}

class _DateTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _DateTab({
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
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? LedgerColors.ink : LedgerColors.gridLineStrong,
              width: 2,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 17,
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
```

---
## lib/screens/customer_order_view_screen.dart
```dart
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
  double _yesterdayJama = 0;
  double _yesterdayBaki = 0;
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
    final prevDate = IstDate.previousDay(widget.date);
    final prevJamaRaw = await LocalDb.instance
        .getMeta('table_jama_${prevDate}_${widget.customer.id}');
    final prevJama =
        prevJamaRaw == null ? 0.0 : (double.tryParse(prevJamaRaw) ?? 0.0);
    final prevBakiRaw = await LocalDb.instance
        .getMeta('baki_override_${prevDate}_${widget.customer.id}');
    final prevBaki =
        prevBakiRaw == null ? 0.0 : (double.tryParse(prevBakiRaw) ?? 0.0);

    final jamaRaw = await LocalDb.instance
        .getMeta('table_jama_${widget.date}_${widget.customer.id}');
    final jama = jamaRaw == null ? 0.0 : (double.tryParse(jamaRaw) ?? 0.0);

    var bakiRaw = await LocalDb.instance
        .getMeta('baki_override_${widget.date}_${widget.customer.id}');
    bakiRaw ??= prevBakiRaw;
    final baki = bakiRaw == null ? 0.0 : (double.tryParse(bakiRaw) ?? 0.0);

    if (!mounted) return;
    setState(() {
      _orders = orders;
      _prices = prices;
      _jama = jama;
      _baki = baki < 0 ? 0 : baki;
      _yesterdayJama = prevJama < 0 ? 0 : prevJama;
      _yesterdayBaki = prevBaki < 0 ? 0 : prevBaki;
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
    // Keep strictly separate from the Payments screen.
    await LocalDb.instance.setMeta(
      'table_jama_${widget.date}_${widget.customer.id}',
      formatTotalQty(val),
    );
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
    buf.writeln('Jama / જમા: ₹${formatTotalQty(_jama)}');
    buf.writeln('Baki / બાકી: ₹${formatTotalQty(_baki)}');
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
                                            if (p.brand.isNotEmpty)
                                              Text(
                                                p.brand,
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                  color: LedgerColors.inkMuted,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        '${formatTotalQty(qty)} ${AppStrings.unitLabel('piece')}',
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800,
                                          color: LedgerColors.ink,
                                        ),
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
                                      child: Text(
                                        '${AppStrings.kalNuJama}: ₹${formatTotalQty(_yesterdayJama)}',
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: LedgerColors.deliveredGreen,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        '${AppStrings.kalNuBaki}: ₹${formatTotalQty(_yesterdayBaki)}',
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: LedgerColors.terracottaDark,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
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
                                          setState(() {
                                            _jama =
                                                double.tryParse(raw.trim()) ??
                                                    0;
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
```

---
## lib/screens/order_entry_screen.dart
```dart
import 'package:flutter/material.dart';

import '../core/date_utils.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/local_db.dart';
import '../models/models.dart';

class OrderEntryScreen extends StatefulWidget {
  final String date;
  final List<Customer> customers;
  final List<Product> products;
  final Customer? initialCustomer;

  const OrderEntryScreen({
    super.key,
    required this.date,
    required this.customers,
    required this.products,
    this.initialCustomer,
  });

  @override
  State<OrderEntryScreen> createState() => _OrderEntryScreenState();
}

class _OrderEntryScreenState extends State<OrderEntryScreen> {
  Customer? _selectedCustomer;
  bool _delivered = false;
  bool _prefilledFromYesterday = false;
  bool _loadingCustomer = false;
  bool _saving = false;

  final Map<String, TextEditingController> _controllers = {};

  @override
  void initState() {
    super.initState();
    for (final p in widget.products) {
      _controllers[p.id] = TextEditingController();
    }
    if (widget.initialCustomer != null) {
      _selectCustomer(widget.initialCustomer!);
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _selectCustomer(Customer customer) async {
    setState(() {
      _selectedCustomer = customer;
      _loadingCustomer = true;
      _prefilledFromYesterday = false;
    });

    final currentOrders = await LocalDb.instance.getEffectiveOrdersForCustomerDate(
      customer.id,
      widget.date,
    );

    Map<String, DailyOrderEntry> sourceOrders = currentOrders;
    bool delivered = false;
    bool fromPrevDay = false;

    if (currentOrders.isNotEmpty) {
      delivered = currentOrders.values.any((e) => e.delivered);
    } else {
      final prevDate = IstDate.previousDay(widget.date);
      final prevOrders = await LocalDb.instance.getEffectiveOrdersForCustomerDate(
        customer.id,
        prevDate,
      );
      if (prevOrders.isNotEmpty) {
        sourceOrders = prevOrders;
        fromPrevDay = true;
      }
    }

    for (final p in widget.products) {
      final entry = sourceOrders[p.id];
      final text = entry == null || entry.quantity <= 0
          ? ''
          : formatQty(entry.quantity);
      _controllers[p.id]?.text = text;
    }

    if (!mounted) return;
    setState(() {
      _delivered = delivered;
      _prefilledFromYesterday = fromPrevDay;
      _loadingCustomer = false;
    });
  }

  double _parseQty(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 0;
    return double.tryParse(trimmed) ?? 0;
  }

  void _stepQty(String productId, double delta) {
    final ctrl = _controllers[productId];
    if (ctrl == null) return;
    final next = (_parseQty(ctrl.text) + delta).clamp(0.0, 9999.0);
    ctrl.text = next <= 0 ? '' : formatQty(next);
    setState(() {});
  }

  Future<void> _save() async {
    final customer = _selectedCustomer;
    if (customer == null) return;

    setState(() => _saving = true);
    final quantities = <String, double>{
      for (final p in widget.products)
        p.id: _parseQty(_controllers[p.id]?.text ?? ''),
    };

    await LocalDb.instance.saveCustomerOrders(
      date: widget.date,
      customerId: customer.id,
      products: widget.products,
      quantities: quantities,
      delivered: _delivered,
    );

    if (!mounted) return;
    Navigator.of(context).pop(widget.initialCustomer == null ? customer : true);
  }

  @override
  Widget build(BuildContext context) {
    final isPast = IstDate.isPastDate(widget.date);
    final canGoBackToPicker =
        widget.initialCustomer == null && _selectedCustomer != null;

    return PopScope(
      canPop: !canGoBackToPicker,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && canGoBackToPicker) {
          setState(() => _selectedCustomer = null);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(
            onPressed: () {
              if (canGoBackToPicker) {
                setState(() => _selectedCustomer = null);
              } else {
                Navigator.of(context).pop();
              }
            },
          ),
          title: Text(
            '${widget.initialCustomer == null ? AppStrings.newOrder.replaceFirst('+ ', '') : AppStrings.editOrder}  •  ${IstDate.formatDisplay(widget.date)}',
            overflow: TextOverflow.ellipsis,
          ),
        ),
        body: SafeArea(
          child: _selectedCustomer == null
              ? _buildCustomerPicker()
              : _buildOrderForm(isPast),
        ),
      ),
    );
  }

  Widget _buildCustomerPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          color: LedgerColors.paperHeader,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Text(
            AppStrings.selectCustomer,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: LedgerColors.ink,
            ),
          ),
        ),
        const Divider(height: 1, thickness: 1.5, color: LedgerColors.gridLineStrong),
        Expanded(
          child: ListView.separated(
            itemCount: widget.customers.length,
            separatorBuilder: (_, _) =>
                const Divider(height: 1, color: LedgerColors.gridLine),
            itemBuilder: (context, index) {
              final customer = widget.customers[index];
              return InkWell(
                onTap: () => _selectCustomer(customer),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 68),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  color: index.isEven ? LedgerColors.paper : LedgerColors.paperAlt,
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              AppStrings.displayName(customer.name),
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                                color: LedgerColors.ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              AppStrings.customerTypeLabel(customer.type),
                              style: const TextStyle(
                                fontSize: 15,
                                color: LedgerColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right,
                        size: 30,
                        color: LedgerColors.inkMuted,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildOrderForm(bool isPast) {
    final customer = _selectedCustomer!;
    return Column(
      children: [
        Container(
          width: double.infinity,
          color: LedgerColors.paperHeader,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      AppStrings.displayName(customer.name),
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: LedgerColors.ink,
                      ),
                    ),
                  ),
                  if (widget.initialCustomer == null)
                    TextButton(
                      onPressed: () => setState(() => _selectedCustomer = null),
                      child: Text(
                        AppStrings.change,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: LedgerColors.terracotta,
                        ),
                      ),
                    ),
                ],
              ),
              if (_prefilledFromYesterday)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    AppStrings.prefilledHint,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: LedgerColors.deliveredGreen,
                    ),
                  ),
                ),
              if (isPast)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    AppStrings.pastDayCorrectionHint,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: LedgerColors.terracottaDark,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const Divider(height: 1, thickness: 1.5, color: LedgerColors.gridLineStrong),
        Expanded(
          child: _loadingCustomer
              ? const Center(child: CircularProgressIndicator())
              : ListView.separated(
                  padding: const EdgeInsets.only(bottom: 16),
                  itemCount: widget.products.length,
                  separatorBuilder: (_, _) =>
                      const Divider(height: 1, color: LedgerColors.gridLine),
                  itemBuilder: (context, index) {
                    final product = widget.products[index];
                    final ctrl = _controllers[product.id]!;
                    final stepperRow = Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _StepButton(
                          icon: Icons.remove,
                          onTap: () => _stepQty(product.id, -1),
                        ),
                        const SizedBox(width: 6),
                        SizedBox(
                          width: 72,
                          child: TextField(
                            controller: ctrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: LedgerColors.ink,
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 10,
                                horizontal: 6,
                              ),
                              hintText: '0',
                              filled: true,
                              fillColor: LedgerColors.white,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(
                                  color: LedgerColors.gridLineStrong,
                                  width: 1.5,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(
                                  color: LedgerColors.terracotta,
                                  width: 2.2,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        _StepButton(
                          icon: Icons.add,
                          onTap: () => _stepQty(product.id, 1),
                        ),
                      ],
                    );

                    final productInfo = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppStrings.displayName(product.name),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: LedgerColors.ink,
                          ),
                        ),
                        Text(
                          [
                            if (product.brand.isNotEmpty) product.brand,
                            AppStrings.unitLabel('piece'),
                          ].join('  •  '),
                          style: const TextStyle(
                            fontSize: 15,
                            color: LedgerColors.inkMuted,
                          ),
                        ),
                      ],
                    );

                    return Container(
                      color: index.isEven
                          ? LedgerColors.paper
                          : LedgerColors.paperAlt,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          if (constraints.maxWidth < 340) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                productInfo,
                                const SizedBox(height: 8),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: stepperRow,
                                ),
                              ],
                            );
                          }
                          return Row(
                            children: [
                              Expanded(child: productInfo),
                              const SizedBox(width: 8),
                              stepperRow,
                            ],
                          );
                        },
                      ),
                    );
                  },
                ),
        ),
        // Bottom Save button
        Container(
          decoration: const BoxDecoration(
            color: LedgerColors.paperTotal,
            border: Border(
              top: BorderSide(color: LedgerColors.gridLineStrong, width: 2),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child: SizedBox(
            width: double.infinity,
            height: 58,
            child: ElevatedButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: LedgerColors.white,
                      ),
                    )
                  : const Icon(Icons.check, size: 26),
              label: Text(
                AppStrings.save,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _StepButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _StepButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: LedgerColors.paperHeader,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          width: 44,
          height: 48,
          decoration: BoxDecoration(
            border: Border.all(color: LedgerColors.gridLineStrong, width: 1.5),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 26, color: LedgerColors.ink),
        ),
      ),
    );
  }
}
```

---
## lib/screens/dealers_screen.dart
```dart
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../core/date_utils.dart';
import '../core/local_prefs.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../models/models.dart';

/// Separate daily Dealers calculation screen (opened from `Dealer Note`).
/// Does NOT mix in any customer values.
///
/// Math:
///   - Total of all Dealers = DLU's Jama
///   - Vijay Jama is subtracted from DLU's Jama -> DLU Net (for Father)
///   - Vijay Bill shows Vijay Jama (deducted from DLU) and Vijay Baki (for Father)
class DealersScreen extends StatefulWidget {
  final String? initialDate;

  const DealersScreen({super.key, this.initialDate});

  @override
  State<DealersScreen> createState() => _DealersScreenState();
}

class _DealersScreenState extends State<DealersScreen> {
  static const _uuid = Uuid();

  late String _selectedDate;
  List<Map<String, String>> _dealers = [];
  final Map<String, TextEditingController> _amountCtrls = {};
  final Map<String, TextEditingController> _noteCtrls = {};
  final TextEditingController _vijayJamaCtrl = TextEditingController();
  final TextEditingController _vijayBakiCtrl = TextEditingController();
  final TextEditingController _dluJamaCtrl = TextEditingController();
  final TextEditingController _dluBakiCtrl = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  bool _removeMode = false;
  double _prevDnuJama = 0;
  double _prevDnuBaki = 0;
  double _prevVijayJama = 0;
  double _prevVijayBaki = 0;

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.initialDate ?? IstDate.today();
    _load();
  }

  @override
  void dispose() {
    for (final c in _amountCtrls.values) {
      c.dispose();
    }
    for (final c in _noteCtrls.values) {
      c.dispose();
    }
    _vijayJamaCtrl.dispose();
    _vijayBakiCtrl.dispose();
    _dluJamaCtrl.dispose();
    _dluBakiCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final dealers = await LocalPrefs.getDealers();
    final day = await LocalPrefs.getDealerDay(_selectedDate);
    final prevDay =
        await LocalPrefs.getDealerDay(IstDate.previousDay(_selectedDate));
    final amounts = (day['amounts'] as Map<String, double>?) ?? {};
    final notes = (day['notes'] as Map<String, String>?) ?? {};
    final vijayJama = (day['vijay_jama'] as double?) ?? 0;
    final vijayBaki = (day['vijay_baki'] as double?) ?? 0;

    for (final d in dealers) {
      final id = d['id']!;
      _amountCtrls.putIfAbsent(id, () => TextEditingController());
      _noteCtrls.putIfAbsent(id, () => TextEditingController());
      final a = amounts[id] ?? 0;
      _amountCtrls[id]!.text = a <= 0 ? '' : formatTotalQty(a);
      _noteCtrls[id]!.text = notes[id] ?? '';
    }
    _vijayJamaCtrl.text = vijayJama <= 0 ? '' : formatTotalQty(vijayJama);
    _vijayBakiCtrl.text = vijayBaki <= 0 ? '' : formatTotalQty(vijayBaki);
    final savedDluJama = (day['dlu_jama'] as double?) ?? 0;
    final savedDluBaki = (day['dlu_baki'] as double?) ?? 0;
    _dluJamaCtrl.text = savedDluJama <= 0 ? '' : formatTotalQty(savedDluJama);
    _dluBakiCtrl.text = savedDluBaki <= 0 ? '' : formatTotalQty(savedDluBaki);

    if (!mounted) return;
    setState(() {
      _dealers = dealers;
      _prevDnuJama = (prevDay['dlu_jama'] as double?) ?? 0;
      _prevDnuBaki = (prevDay['dlu_baki'] as double?) ?? 0;
      _prevVijayJama = (prevDay['vijay_jama'] as double?) ?? 0;
      _prevVijayBaki = (prevDay['vijay_baki'] as double?) ?? 0;
      _loading = false;
    });
  }

  double _parse(TextEditingController c) =>
      double.tryParse(c.text.trim()) ?? 0;

  double _calcDealersTotal() {
    double sum = 0;
    for (final d in _dealers) {
      final ctrl = _amountCtrls[d['id']!];
      if (ctrl != null) sum += _parse(ctrl);
    }
    return sum;
  }

  Future<void> _switchDate(String date) async {
    if (_selectedDate == date) return;
    _selectedDate = date;
    await _load();
  }

  Future<void> _pickAnyDate() async {
    final now = IstDate.nowIst();
    final parts = _selectedDate.split('-').map(int.parse).toList();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(parts[0], parts[1], parts[2]),
      firstDate: DateTime(2024),
      lastDate: DateTime(now.year + 1),
    );
    if (picked == null) return;
    final iso =
        '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    await _switchDate(iso);
  }

  Future<void> _addDealerDialog() async {
    final added = await showDialog<String>(
      context: context,
      builder: (_) => const _AddDealerDialog(),
    );
    if (added == null || added.trim().isEmpty) return;
    final id = 'd-${_uuid.v4().substring(0, 8)}';
    final next = List<Map<String, String>>.from(_dealers)
      ..add({'id': id, 'name': added.trim()});
    await LocalPrefs.saveDealers(next);
    _amountCtrls[id] = TextEditingController();
    _noteCtrls[id] = TextEditingController();
    if (!mounted) return;
    setState(() => _dealers = next);
  }

  Future<void> _removeDealer(Map<String, String> dealer) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: LedgerColors.paper,
        title: Text(
          AppStrings.removeDealer,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: LedgerColors.terracottaDark,
          ),
        ),
        content: Text(
          '${AppStrings.displayName(dealer['name']!)}?',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: LedgerColors.ink,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(AppStrings.close),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: LedgerColors.terracottaDark,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(AppStrings.removeDealer),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final next = List<Map<String, String>>.from(_dealers)
      ..removeWhere((d) => d['id'] == dealer['id']);
    await LocalPrefs.saveDealers(next);
    if (!mounted) return;
    setState(() {
      _dealers = next;
      if (_dealers.isEmpty) _removeMode = false;
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final amounts = <String, double>{};
    final notes = <String, String>{};
    for (final d in _dealers) {
      final id = d['id']!;
      final a = _parse(_amountCtrls[id]!);
      if (a > 0) amounts[id] = a;
      final n = _noteCtrls[id]!.text.trim();
      if (n.isNotEmpty) notes[id] = n;
    }
    await LocalPrefs.saveDealerDay(
      isoDate: _selectedDate,
      amounts: amounts,
      notes: notes,
      dluJama: _parse(_dluJamaCtrl),
      dluBaki: _parse(_dluBakiCtrl),
      vijayJama: _parse(_vijayJamaCtrl),
      vijayBaki: _parse(_vijayBakiCtrl),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppStrings.saved, style: const TextStyle(fontSize: 18)),
        backgroundColor: LedgerColors.deliveredGreen,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  String _buildShareText() {
    final buf = StringBuffer();
    buf.writeln('DoodhSetu / દૂધસેતુ — ${AppStrings.dealers}');
    buf.writeln(IstDate.formatDisplay(_selectedDate));
    buf.writeln('--------------------');
    for (final d in _dealers) {
      final id = d['id']!;
      final a = _parse(_amountCtrls[id]!);
      final n = _noteCtrls[id]!.text.trim();
      if (a <= 0 && n.isEmpty) continue;
      buf.writeln(
        '${d['name']}: ₹${formatTotalQty(a)}${n.isEmpty ? '' : ' ($n)'}',
      );
    }
    final dealersTotal = _calcDealersTotal();
    final dluJama = _parse(_dluJamaCtrl);
    final dluBaki = _parse(_dluBakiCtrl);
    final dluTotal = dluJama - dluBaki;
    final vijayJama = _parse(_vijayJamaCtrl);
    final vijayBaki = _parse(_vijayBakiCtrl);
    buf.writeln('--------------------');
    buf.writeln('${AppStrings.dealersTotal}: ₹${formatTotalQty(dealersTotal)}');
    buf.writeln('DNU ${AppStrings.jama}: ₹${formatTotalQty(dluJama)}');
    buf.writeln('DNU ${AppStrings.baki}: ₹${formatTotalQty(dluBaki)}');
    buf.writeln('DNU Total (Jama - Baki): ₹${formatTotalQty(dluTotal)}');
    buf.writeln('--------------------');
    buf.writeln('Vijay ${AppStrings.jama}: ₹${formatTotalQty(vijayJama)}');
    buf.writeln('Vijay ${AppStrings.baki}: ₹${formatTotalQty(vijayBaki)}');
    return buf.toString();
  }

  @override
  Widget build(BuildContext context) {
    final today = IstDate.today();
    final yesterday = IstDate.yesterday();
    final dealersTotal = _calcDealersTotal();
    final dluTotal = _parse(_dluJamaCtrl) - _parse(_dluBakiCtrl);
    final vijayBaki = _parse(_vijayBakiCtrl);

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.dealers),
        actions: [
          IconButton(
            tooltip: AppStrings.share,
            icon: const Icon(Icons.share, size: 26, color: LedgerColors.paper),
            onPressed: () => Share.share(
              _buildShareText(),
              subject: '${AppStrings.dealers} — $_selectedDate',
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Date tabs: Today | Yesterday | Date
            Container(
              color: LedgerColors.paperHeader,
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Expanded(
                    child: _DealerDateTab(
                      label: AppStrings.today,
                      selected: _selectedDate == today,
                      onTap: () => _switchDate(today),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _DealerDateTab(
                      label: AppStrings.yesterday,
                      selected: _selectedDate == yesterday,
                      onTap: () => _switchDate(yesterday),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _DealerDateTab(
                      label: _selectedDate != today && _selectedDate != yesterday
                          ? IstDate.formatDisplay(_selectedDate).substring(0, 6)
                          : AppStrings.pickDate,
                      selected:
                          _selectedDate != today && _selectedDate != yesterday,
                      onTap: _pickAnyDate,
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

            // Body
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.all(12),
                      children: [
                        // Dealers list (1 value per dealer, no Jama/Baki)
                        ...List.generate(_dealers.length, (i) {
                          final d = _dealers[i];
                          final id = d['id']!;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: i.isEven
                                  ? LedgerColors.paper
                                  : LedgerColors.paperAlt,
                              border: Border.all(
                                color: LedgerColors.gridLineStrong,
                                width: 1.2,
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              AppStrings.displayName(d['name']!),
                                              style: const TextStyle(
                                                fontSize: 18,
                                                fontWeight: FontWeight.w800,
                                                color: LedgerColors.ink,
                                              ),
                                            ),
                                          ),
                                          if (_removeMode)
                                            IconButton(
                                              tooltip: AppStrings.removeDealer,
                                              padding: EdgeInsets.zero,
                                              constraints: const BoxConstraints(),
                                              icon: const Icon(
                                                Icons.close,
                                                size: 22,
                                                color: LedgerColors.terracottaDark,
                                              ),
                                              onPressed: () => _removeDealer(d),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      TextField(
                                        controller: _noteCtrls[id],
                                        style: const TextStyle(fontSize: 14),
                                        decoration: InputDecoration(
                                          isDense: true,
                                          hintText: 'Qty / Note',
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 6,
                                          ),
                                          filled: true,
                                          fillColor: LedgerColors.white,
                                          border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  flex: 2,
                                  child: TextField(
                                    controller: _amountCtrls[id],
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(
                                      fontSize: 21,
                                      fontWeight: FontWeight.w800,
                                      color: LedgerColors.ink,
                                    ),
                                    decoration: InputDecoration(
                                      prefixText: '₹',
                                      hintText: '0',
                                      filled: true,
                                      fillColor: LedgerColors.white,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    onChanged: (_) => setState(() {}),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),

                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: SizedBox(
                                height: 50,
                                child: OutlinedButton.icon(
                                  onPressed: _addDealerDialog,
                                  icon: const Icon(Icons.add, size: 22),
                                  label: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(AppStrings.addDealer),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: SizedBox(
                                height: 50,
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: _removeMode
                                        ? LedgerColors.white
                                        : LedgerColors.terracottaDark,
                                    backgroundColor: _removeMode
                                        ? LedgerColors.terracottaDark
                                        : null,
                                    side: const BorderSide(
                                      color: LedgerColors.terracottaDark,
                                      width: 2,
                                    ),
                                  ),
                                  onPressed: () => setState(
                                    () => _removeMode = !_removeMode,
                                  ),
                                  icon: Icon(
                                    _removeMode ? Icons.check : Icons.delete_outline,
                                    size: 20,
                                  ),
                                  label: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      _removeMode
                                          ? 'Done'
                                          : 'Remove Dealer',
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),

                        // Dealers Total Box
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: LedgerColors.paperTotal,
                            border: Border.all(
                              color: LedgerColors.gridLineStrong,
                              width: 1.8,
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: _CalcRow(
                            label: AppStrings.dealersTotal,
                            value: '₹${formatTotalQty(dealersTotal)}',
                            color: LedgerColors.ink,
                          ),
                        ),

                        const SizedBox(height: 12),

                        // DNU Box (separate manual Jama & Baki -> Total = Jama - Baki)
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: LedgerColors.paperTotal,
                            border: Border.all(
                              color: LedgerColors.gridLineStrong,
                              width: 2,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'DNU',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  color: LedgerColors.ink,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${AppStrings.kalNuJama}: ₹${formatTotalQty(_prevDnuJama)}',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: LedgerColors.deliveredGreen,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      '${AppStrings.kalNuBaki}: ₹${formatTotalQty(_prevDnuBaki)}',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: LedgerColors.terracottaDark,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _dluJamaCtrl,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w800,
                                        color: LedgerColors.deliveredGreen,
                                      ),
                                      decoration: InputDecoration(
                                        labelText: 'DNU ${AppStrings.jama}',
                                        prefixText: '₹',
                                        filled: true,
                                        fillColor: LedgerColors.white,
                                        border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                      ),
                                      onChanged: (_) => setState(() {}),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: TextField(
                                      controller: _dluBakiCtrl,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w800,
                                        color: LedgerColors.terracottaDark,
                                      ),
                                      decoration: InputDecoration(
                                        labelText: 'DNU ${AppStrings.baki}',
                                        prefixText: '₹',
                                        filled: true,
                                        fillColor: LedgerColors.white,
                                        border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                      ),
                                      onChanged: (_) => setState(() {}),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              _CalcRow(
                                label: 'DNU ${AppStrings.total} (${AppStrings.jama} − ${AppStrings.baki})',
                                value: '₹${formatTotalQty(dluTotal)}',
                                color: LedgerColors.ink,
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 12),

                        // Vijay Bill Box
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: LedgerColors.paperHeader,
                            border: Border.all(
                              color: LedgerColors.gridLineStrong,
                              width: 2,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                AppStrings.vijayBill,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  color: LedgerColors.ink,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${AppStrings.kalNuJama}: ₹${formatTotalQty(_prevVijayJama)}',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: LedgerColors.terracottaDark,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      '${AppStrings.kalNuBaki}: ₹${formatTotalQty(_prevVijayBaki)}',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: LedgerColors.deliveredGreen,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _vijayJamaCtrl,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w800,
                                        color: LedgerColors.terracottaDark,
                                      ),
                                      decoration: InputDecoration(
                                        labelText: 'Vijay ${AppStrings.jama}',
                                        prefixText: '₹',
                                        filled: true,
                                        fillColor: LedgerColors.white,
                                        border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                      ),
                                      onChanged: (_) => setState(() {}),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: TextField(
                                      controller: _vijayBakiCtrl,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w800,
                                        color: LedgerColors.deliveredGreen,
                                      ),
                                      decoration: InputDecoration(
                                        labelText: 'Vijay ${AppStrings.baki}',
                                        prefixText: '₹',
                                        filled: true,
                                        fillColor: LedgerColors.white,
                                        border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                      ),
                                      onChanged: (_) => setState(() {}),
                                    ),
                                  ),
                                ],
                              ),
                              if (vijayBaki > 0) ...[
                                const SizedBox(height: 8),
                                Text(
                                  'Vijay ${AppStrings.baki}: ₹${formatTotalQty(vijayBaki)}',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: LedgerColors.deliveredGreen,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
            ),

            // Bottom Save button
            Container(
              decoration: const BoxDecoration(
                color: LedgerColors.paperHeader,
                border: Border(
                  top: BorderSide(color: LedgerColors.gridLineStrong, width: 2),
                ),
              ),
              padding: const EdgeInsets.all(10),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton.icon(
                  onPressed: _saving ? null : _save,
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

class _DealerDateTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _DealerDateTab({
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
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? LedgerColors.ink : LedgerColors.gridLineStrong,
              width: 2,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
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

class _CalcRow extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _CalcRow({
    required this.label,
    required this.value,
    required this.color,
  });

  final bool bold = false;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: bold ? 18 : 16,
              fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
              color: LedgerColors.ink,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: bold ? 22 : 19,
            fontWeight: FontWeight.w900,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _AddDealerDialog extends StatefulWidget {
  const _AddDealerDialog();

  @override
  State<_AddDealerDialog> createState() => _AddDealerDialogState();
}

class _AddDealerDialogState extends State<_AddDealerDialog> {
  final _ctrl = TextEditingController();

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
        AppStrings.addDealer,
        style: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: LedgerColors.ink,
        ),
      ),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        style: const TextStyle(fontSize: 19, color: LedgerColors.ink),
        decoration: InputDecoration(
          labelText: AppStrings.dealerName,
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
            if (_ctrl.text.trim().isEmpty) return;
            Navigator.of(context).pop(_ctrl.text.trim());
          },
          child: Text(AppStrings.save),
        ),
      ],
    );
  }
}
```
