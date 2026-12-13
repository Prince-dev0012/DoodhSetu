import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/local_prefs.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/local_db.dart';
import '../models/models.dart';

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  static const _uuid = Uuid();
  List<Customer> _customers = [];
  Map<String, String> _payTypes = {};
  bool _loading = true;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await LocalDb.instance.getAllCustomers();
    final payTypes = await LocalPrefs.getCustomerPayTypes();
    if (!mounted) return;
    setState(() {
      _customers = list;
      _payTypes = payTypes;
      _loading = false;
    });
  }

  Future<void> _showEditor({Customer? customer}) async {
    final isEdit = customer != null;
    final nameCtrl = TextEditingController(text: customer?.name ?? '');
    final phoneCtrl = TextEditingController(text: customer?.phone ?? '');
    String type = customer?.type ?? 'shop';
    String payType = (customer != null ? _payTypes[customer.id] : null) ?? 'per_delivery';
    bool active = customer?.active ?? true;

    const types = ['hotel', 'dairy', 'shop', 'other'];

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LedgerColors.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              MediaQuery.of(ctx).viewInsets.bottom + 16,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isEdit ? AppStrings.editCustomer : AppStrings.addCustomer,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: LedgerColors.ink,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: nameCtrl,
                    autofocus: !isEdit,
                    style: const TextStyle(fontSize: 19, color: LedgerColors.ink),
                    decoration: InputDecoration(
                      labelText: AppStrings.name,
                      filled: true,
                      fillColor: LedgerColors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    AppStrings.type,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: LedgerColors.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: types.map((t) {
                      final selected = type == t;
                      return ChoiceChip(
                        label: Text(
                          AppStrings.customerTypeLabel(t),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: selected
                                ? LedgerColors.white
                                : LedgerColors.ink,
                          ),
                        ),
                        selected: selected,
                        selectedColor: LedgerColors.terracotta,
                        backgroundColor: LedgerColors.paperHeader,
                        onSelected: (_) => setSheetState(() => type = t),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    AppStrings.paymentType,
                    style: const TextStyle(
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
                        label: Text(
                          AppStrings.lumpSum,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: payType == 'lump_sum'
                                ? LedgerColors.white
                                : LedgerColors.ink,
                          ),
                        ),
                        selected: payType == 'lump_sum',
                        selectedColor: LedgerColors.terracotta,
                        backgroundColor: LedgerColors.paperHeader,
                        onSelected: (_) =>
                            setSheetState(() => payType = 'lump_sum'),
                      ),
                      ChoiceChip(
                        label: Text(
                          AppStrings.perDelivery,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: payType == 'per_delivery'
                                ? LedgerColors.white
                                : LedgerColors.ink,
                          ),
                        ),
                        selected: payType == 'per_delivery',
                        selectedColor: LedgerColors.terracotta,
                        backgroundColor: LedgerColors.paperHeader,
                        onSelected: (_) =>
                            setSheetState(() => payType = 'per_delivery'),
                      ),
                    ],
                  ),
                  if (isEdit) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      style: const TextStyle(fontSize: 18, color: LedgerColors.ink),
                      decoration: InputDecoration(
                        labelText: AppStrings.phoneOptional,
                        filled: true,
                        fillColor: LedgerColors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        AppStrings.active,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: LedgerColors.ink,
                        ),
                      ),
                      value: active,
                      activeTrackColor: LedgerColors.deliveredGreen,
                      onChanged: (v) => setSheetState(() => active = v),
                    ),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 56,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        if (nameCtrl.text.trim().isEmpty) return;
                        final targetId = customer?.id ?? _uuid.v4();
                        await LocalDb.instance.saveCustomer(
                          id: targetId,
                          name: nameCtrl.text,
                          phone: isEdit ? phoneCtrl.text : null,
                          type: type,
                          active: active,
                        );
                        await LocalPrefs.setCustomerPayType(targetId, payType);
                        if (!ctx.mounted) return;
                        Navigator.of(ctx).pop(true);
                      },
                      icon: const Icon(Icons.check, size: 24),
                      label: Text(AppStrings.save),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    Future<void>.delayed(const Duration(milliseconds: 400), () {
      nameCtrl.dispose();
      phoneCtrl.dispose();
    });

    if (saved == true) {
      _changed = true;
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        appBar: AppBar(title: Text(AppStrings.customers)),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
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
                            separatorBuilder: (_, _) => const Divider(
                              height: 1,
                              color: LedgerColors.gridLine,
                            ),
                            itemBuilder: (context, index) {
                              final c = _customers[index];
                              return InkWell(
                                onTap: () => _showEditor(customer: c),
                                child: Container(
                                  constraints: const BoxConstraints(minHeight: 68),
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
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              AppStrings.displayName(c.name),
                                              style: TextStyle(
                                                fontSize: 19,
                                                fontWeight: FontWeight.w700,
                                                color: c.active
                                                    ? LedgerColors.ink
                                                    : LedgerColors.inkMuted,
                                                decoration: c.active
                                                    ? null
                                                    : TextDecoration.lineThrough,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              [
                                                AppStrings.customerTypeLabel(c.type),
                                                if (!c.active)
                                                  AppStrings.inactive,
                                              ].join('  •  '),
                                              style: const TextStyle(
                                                fontSize: 15,
                                                color: LedgerColors.inkMuted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Icon(
                                        Icons.edit,
                                        color: LedgerColors.inkMuted,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
              ),
              Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: LedgerColors.paperHeader,
                  border: Border(
                    top: BorderSide(
                      color: LedgerColors.gridLineStrong,
                      width: 2,
                    ),
                  ),
                ),
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  height: 58,
                  child: ElevatedButton.icon(
                    onPressed: () => _showEditor(),
                    icon: const Icon(Icons.person_add, size: 24),
                    label: Text(AppStrings.addCustomer),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
