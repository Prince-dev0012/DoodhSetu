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
