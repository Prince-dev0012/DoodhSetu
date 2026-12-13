import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../core/date_utils.dart';
import '../models/models.dart';

enum PdfLanguage { en, gu, both }

class DashboardPdfService {
  DashboardPdfService._();

  // Exact cream paper ledger palette matching lib/core/theme.dart
  static final _paper = PdfColor.fromHex('#FAF3E3');
  static final _paperAlt = PdfColor.fromHex('#F2E6CE');
  static final _paperHeader = PdfColor.fromHex('#EAD9BA');
  static final _paperTotal = PdfColor.fromHex('#E3CEA8');
  static final _gridLine = PdfColor.fromHex('#BBA37E');
  static final _gridLineStrong = PdfColor.fromHex('#6B4E35');
  static final _ink = PdfColor.fromHex('#2B1D12');
  static final _inkMuted = PdfColor.fromHex('#5A4331');
  static final _terracotta = PdfColor.fromHex('#A84420');
  static final _terracottaDark = PdfColor.fromHex('#7D2F14');
  static final _deliveredGreen = PdfColor.fromHex('#1E6B3A');

  static String _lbl(PdfLanguage lang, String en, String gu) {
    switch (lang) {
      case PdfLanguage.en:
        return en;
      case PdfLanguage.gu:
        return gu;
      case PdfLanguage.both:
        return '$en / $gu';
    }
  }

  static String _displayName(PdfLanguage lang, String raw) {
    final sep = raw.indexOf(' / ');
    if (sep == -1) return raw;
    final en = raw.substring(0, sep).trim();
    final gu = raw.substring(sep + 3).trim();
    switch (lang) {
      case PdfLanguage.en:
        return en.isEmpty ? gu : en;
      case PdfLanguage.gu:
        return gu.isEmpty ? en : gu;
      case PdfLanguage.both:
        return raw;
    }
  }

  static Future<void> shareDashboardPdf({
    required PdfLanguage language,
    required String periodLabelEn,
    required String periodLabelGu,
    required String startDate,
    required String endDate,
    required List<Product> products,
    required List<Customer> customers,
    required List<DailyOrderEntry> orders,
    required List<Payment> payments,
    required List<ReturnEntry> returns,
    required bool includePayments,
    required bool includeReturns,
  }) async {
    final bytes = await _buildPdf(
      language: language,
      periodLabelEn: periodLabelEn,
      periodLabelGu: periodLabelGu,
      startDate: startDate,
      endDate: endDate,
      products: products,
      customers: customers,
      orders: orders,
      payments: payments,
      returns: returns,
      includePayments: includePayments,
      includeReturns: includeReturns,
    );

    final fileName = 'DoodhSetu_${startDate}_to_$endDate.pdf';
    await Printing.sharePdf(bytes: bytes, filename: fileName);
  }

  static Future<Uint8List> _buildPdf({
    required PdfLanguage language,
    required String periodLabelEn,
    required String periodLabelGu,
    required String startDate,
    required String endDate,
    required List<Product> products,
    required List<Customer> customers,
    required List<DailyOrderEntry> orders,
    required List<Payment> payments,
    required List<ReturnEntry> returns,
    required bool includePayments,
    required bool includeReturns,
  }) async {
    final fontData = await rootBundle.load('assets/fonts/NotoSansGujarati.ttf');
    final gujaratiFont = pw.Font.ttf(fontData);

    final doc = pw.Document(
      title: 'DoodhSetu Report $startDate to $endDate',
      author: 'DoodhSetu',
    );

    final pageTheme = pw.PageTheme(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.all(20),
      theme: pw.ThemeData.withFont(
        base: gujaratiFont,
        bold: gujaratiFont,
      ),
      buildBackground: (_) => pw.FullPage(
        ignoreMargins: true,
        child: pw.Container(color: _paper),
      ),
    );

    final totalOrderQty = orders.fold<double>(0, (s, e) => s + e.quantity);
    final uniqueCustomers = orders.map((e) => e.customerId).toSet().length;
    final totalPayments = payments.fold<double>(0, (s, p) => s + p.amount);
    final totalReturns = returns.fold<double>(0, (s, r) => s + r.quantity);

    // Group orders strictly per day -> customer -> product
    final byDate = <String, Map<String, Map<String, double>>>{};
    for (final e in orders) {
      if (e.quantity <= 0) continue;
      final dMap = byDate.putIfAbsent(e.date, () => {});
      final cMap = dMap.putIfAbsent(e.customerId, () => {});
      cMap[e.productId] = (cMap[e.productId] ?? 0) + e.quantity;
    }
    final sortedDates = byDate.keys.toList()..sort();

    final dateRangeText = startDate == endDate
        ? IstDate.formatDisplay(startDate)
        : '${IstDate.formatDisplay(startDate)} – ${IstDate.formatDisplay(endDate)}';

    final customerNameById = {
      for (final c in customers) c.id: _displayName(language, c.name),
    };
    final productNameById = {
      for (final p in products)
        p.id: p.brand.isEmpty
            ? _displayName(language, p.name)
            : '${_displayName(language, p.name)} (${p.brand})',
    };

    doc.addPage(
      pw.MultiPage(
        pageTheme: pageTheme,
        header: (_) => pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 12),
          padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: pw.BoxDecoration(
            color: _ink,
            borderRadius: pw.BorderRadius.circular(6),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    _lbl(language, 'DoodhSetu — Reports Dashboard', 'દૂધસેતુ — રિપોર્ટ ડેશબોર્ડ'),
                    style: pw.TextStyle(
                      fontSize: 16,
                      fontWeight: pw.FontWeight.bold,
                      color: _paper,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    '${_lbl(language, periodLabelEn, periodLabelGu)}  •  $dateRangeText',
                    style: pw.TextStyle(fontSize: 10, color: _paperHeader),
                  ),
                ],
              ),
              pw.Text(
                _lbl(language, 'Unit: Piece', 'એકમ: નંગ'),
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                  color: _paperHeader,
                ),
              ),
            ],
          ),
        ),
        footer: (ctx) => pw.Container(
          margin: const pw.EdgeInsets.only(top: 8),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'DoodhSetu',
                style: pw.TextStyle(fontSize: 9, color: _inkMuted),
              ),
              pw.Text(
                '${ctx.pageNumber} / ${ctx.pagesCount}',
                style: pw.TextStyle(fontSize: 9, color: _inkMuted),
              ),
            ],
          ),
        ),
        build: (_) {
          final widgets = <pw.Widget>[];

          // 1) KPI Summary Strip
          widgets.add(
            pw.Row(
              children: [
                _kpiBox(
                  _lbl(language, 'Total Qty', 'કુલ જથ્થો'),
                  formatTotalQty(totalOrderQty),
                  _terracotta,
                ),
                pw.SizedBox(width: 8),
                _kpiBox(
                  _lbl(language, 'Customers', 'ગ્રાહકો'),
                  '$uniqueCustomers',
                  _ink,
                ),
                if (includePayments) ...[
                  pw.SizedBox(width: 8),
                  _kpiBox(
                    _lbl(language, 'Payments Received', 'મળેલ ચુકવણી'),
                    formatTotalQty(totalPayments),
                    _deliveredGreen,
                  ),
                ],
                if (includeReturns) ...[
                  pw.SizedBox(width: 8),
                  _kpiBox(
                    _lbl(language, 'Returns Qty', 'પરત જથ્થો'),
                    formatTotalQty(totalReturns),
                    _terracottaDark,
                  ),
                ],
              ],
            ),
          );
          widgets.add(pw.SizedBox(height: 14));

          // 2) Per-Day, Per-Person Full Ledger Tables
          if (sortedDates.isEmpty) {
            widgets.add(
              pw.Container(
                padding: const pw.EdgeInsets.all(14),
                decoration: pw.BoxDecoration(
                  color: _paperAlt,
                  border: pw.Border.all(color: _gridLine),
                ),
                child: pw.Text(
                  _lbl(language, 'No orders for this period.', 'આ સમયગાળામાં કોઈ ઓર્ડર નથી.'),
                  style: pw.TextStyle(fontSize: 11, color: _inkMuted),
                ),
              ),
            );
          } else {
            for (final date in sortedDates) {
              final dMap = byDate[date]!;
              final dayCustomers = customers
                  .where((c) => dMap.containsKey(c.id))
                  .toList();
              final dayProducts = products
                  .where((p) => dMap.values.any((m) => (m[p.id] ?? 0) > 0))
                  .toList();

              if (dayCustomers.isEmpty || dayProducts.isEmpty) continue;

              widgets.add(
                pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 4, top: 6),
                  child: pw.Text(
                    IstDate.formatDisplay(date),
                    style: pw.TextStyle(
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                      color: _terracottaDark,
                    ),
                  ),
                ),
              );

              final colTotals = <String, double>{
                for (final p in dayProducts) p.id: 0,
              };
              double dayGrandTotal = 0;

              final rows = <pw.TableRow>[];

              // Header row
              rows.add(
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: _paperHeader),
                  children: [
                    _cell(
                      _lbl(language, 'Customer', 'ગ્રાહક'),
                      bold: true,
                      align: pw.TextAlign.left,
                    ),
                    ...dayProducts.map(
                      (p) => _cell(
                        p.brand.isEmpty
                            ? _displayName(language, p.name)
                            : '${_displayName(language, p.name)}\n${p.brand}',
                        bold: true,
                        fontSize: 8.5,
                      ),
                    ),
                    _cell(
                      _lbl(language, 'Total', 'કુલ'),
                      bold: true,
                      color: _terracottaDark,
                    ),
                  ],
                ),
              );

              // Customer rows
              for (var i = 0; i < dayCustomers.length; i++) {
                final c = dayCustomers[i];
                final cMap = dMap[c.id] ?? {};
                double rowTotal = 0;
                for (final p in dayProducts) {
                  final q = cMap[p.id] ?? 0;
                  rowTotal += q;
                  colTotals[p.id] = (colTotals[p.id] ?? 0) + q;
                }
                dayGrandTotal += rowTotal;

                rows.add(
                  pw.TableRow(
                    decoration: pw.BoxDecoration(
                      color: i.isEven ? _paper : _paperAlt,
                    ),
                    children: [
                      _cell(
                        _displayName(language, c.name),
                        bold: true,
                        align: pw.TextAlign.left,
                      ),
                      ...dayProducts.map((p) {
                        final q = cMap[p.id] ?? 0;
                        return _cell(q <= 0 ? '' : formatTotalQty(q));
                      }),
                      _cell(
                        formatTotalQty(rowTotal),
                        bold: true,
                        color: _terracottaDark,
                      ),
                    ],
                  ),
                );
              }

              // Total row
              rows.add(
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: _paperTotal),
                  children: [
                    _cell(
                      _lbl(language, 'Total', 'કુલ'),
                      bold: true,
                      color: _terracottaDark,
                      align: pw.TextAlign.left,
                    ),
                    ...dayProducts.map(
                      (p) => _cell(
                        formatTotalQty(colTotals[p.id] ?? 0),
                        bold: true,
                        color: _terracottaDark,
                      ),
                    ),
                    _cell(
                      formatTotalQty(dayGrandTotal),
                      bold: true,
                      color: _terracottaDark,
                    ),
                  ],
                ),
              );

              widgets.add(
                pw.Table(
                  border: pw.TableBorder.all(color: _gridLineStrong, width: 0.8),
                  children: rows,
                ),
              );
              widgets.add(pw.SizedBox(height: 10));
            }
          }

          // 3) Optional Payments Table
          if (includePayments) {
            widgets.add(pw.SizedBox(height: 8));
            widgets.add(
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 4),
                child: pw.Text(
                  _lbl(language, 'Payments Received', 'મળેલ ચુકવણી'),
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                    color: _deliveredGreen,
                  ),
                ),
              ),
            );
            if (payments.isEmpty) {
              widgets.add(
                pw.Text(
                  _lbl(language, 'No payments in this period.', 'આ સમયગાળામાં કોઈ ચુકવણી નથી.'),
                  style: pw.TextStyle(fontSize: 10, color: _inkMuted),
                ),
              );
            } else {
              widgets.add(
                pw.Table(
                  border: pw.TableBorder.all(color: _gridLine, width: 0.7),
                  children: [
                    pw.TableRow(
                      decoration: pw.BoxDecoration(color: _paperHeader),
                      children: [
                        _cell(_lbl(language, 'Date', 'તારીખ'), bold: true, align: pw.TextAlign.left),
                        _cell(_lbl(language, 'Customer', 'ગ્રાહક'), bold: true, align: pw.TextAlign.left),
                        _cell(_lbl(language, 'Type', 'પ્રકાર'), bold: true),
                        _cell(_lbl(language, 'Note', 'નોંધ'), bold: true, align: pw.TextAlign.left),
                        _cell(_lbl(language, 'Amount', 'રકમ'), bold: true, color: _deliveredGreen),
                      ],
                    ),
                    ...List.generate(payments.length, (i) {
                      final pay = payments[i];
                      final typeLbl = pay.paymentType == 'per_delivery'
                          ? _lbl(language, 'Per Delivery', 'ડિલિવરી વખતે')
                          : _lbl(language, 'Lump Sum', 'એકસાથે');
                      return pw.TableRow(
                        decoration: pw.BoxDecoration(color: i.isEven ? _paper : _paperAlt),
                        children: [
                          _cell(IstDate.formatDisplay(pay.date), align: pw.TextAlign.left),
                          _cell(customerNameById[pay.customerId] ?? '-', align: pw.TextAlign.left),
                          _cell(typeLbl),
                          _cell(pay.note ?? '', align: pw.TextAlign.left),
                          _cell(formatTotalQty(pay.amount), bold: true, color: _deliveredGreen),
                        ],
                      );
                    }),
                    pw.TableRow(
                      decoration: pw.BoxDecoration(color: _paperTotal),
                      children: [
                        _cell(_lbl(language, 'Total', 'કુલ'), bold: true, align: pw.TextAlign.left),
                        _cell(''),
                        _cell(''),
                        _cell(''),
                        _cell(formatTotalQty(totalPayments), bold: true, color: _deliveredGreen),
                      ],
                    ),
                  ],
                ),
              );
            }
          }

          // 4) Optional Returns Table
          if (includeReturns) {
            widgets.add(pw.SizedBox(height: 12));
            widgets.add(
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 4),
                child: pw.Text(
                  _lbl(language, 'Returns', 'પરત'),
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                    color: _terracottaDark,
                  ),
                ),
              ),
            );
            if (returns.isEmpty) {
              widgets.add(
                pw.Text(
                  _lbl(language, 'No returns in this period.', 'આ સમયગાળામાં કોઈ પરત નથી.'),
                  style: pw.TextStyle(fontSize: 10, color: _inkMuted),
                ),
              );
            } else {
              widgets.add(
                pw.Table(
                  border: pw.TableBorder.all(color: _gridLine, width: 0.7),
                  children: [
                    pw.TableRow(
                      decoration: pw.BoxDecoration(color: _paperHeader),
                      children: [
                        _cell(_lbl(language, 'Date', 'તારીખ'), bold: true, align: pw.TextAlign.left),
                        _cell(_lbl(language, 'Product', 'વસ્તુ'), bold: true, align: pw.TextAlign.left),
                        _cell(_lbl(language, 'Customer', 'ગ્રાહક'), bold: true, align: pw.TextAlign.left),
                        _cell(_lbl(language, 'Reason', 'કારણ'), bold: true, align: pw.TextAlign.left),
                        _cell(_lbl(language, 'Qty', 'જથ્થો'), bold: true, color: _terracottaDark),
                      ],
                    ),
                    ...List.generate(returns.length, (i) {
                      final r = returns[i];
                      return pw.TableRow(
                        decoration: pw.BoxDecoration(color: i.isEven ? _paper : _paperAlt),
                        children: [
                          _cell(IstDate.formatDisplay(r.date), align: pw.TextAlign.left),
                          _cell(productNameById[r.productId] ?? '-', align: pw.TextAlign.left),
                          _cell(
                            r.customerId == null
                                ? _lbl(language, 'General', 'સામાન્ય')
                                : (customerNameById[r.customerId] ?? '-'),
                            align: pw.TextAlign.left,
                          ),
                          _cell(r.reason, align: pw.TextAlign.left),
                          _cell(formatTotalQty(r.quantity), bold: true, color: _terracottaDark),
                        ],
                      );
                    }),
                    pw.TableRow(
                      decoration: pw.BoxDecoration(color: _paperTotal),
                      children: [
                        _cell(_lbl(language, 'Total', 'કુલ'), bold: true, align: pw.TextAlign.left),
                        _cell(''),
                        _cell(''),
                        _cell(''),
                        _cell(formatTotalQty(totalReturns), bold: true, color: _terracottaDark),
                      ],
                    ),
                  ],
                ),
              );
            }
          }

          return widgets;
        },
      ),
    );

    return doc.save();
  }

  static pw.Widget _kpiBox(String label, String value, PdfColor accent) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: pw.BoxDecoration(
          color: PdfColors.white,
          border: pw.Border.all(color: _gridLineStrong, width: 0.8),
          borderRadius: pw.BorderRadius.circular(5),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label,
              style: pw.TextStyle(fontSize: 8.5, color: _inkMuted),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
                color: accent,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static pw.Widget _cell(
    String text, {
    bool bold = false,
    double fontSize = 9,
    PdfColor? color,
    pw.TextAlign align = pw.TextAlign.center,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: fontSize,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: color ?? _ink,
        ),
      ),
    );
  }
}
