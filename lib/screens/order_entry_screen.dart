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
