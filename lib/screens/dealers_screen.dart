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
