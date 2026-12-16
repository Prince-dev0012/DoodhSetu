---
title: Core & App Entrypoint
tags:
  - doodhsetu
  - codebase
  - core
  - entrypoint
  - theme
  - localization
---

# Core & App Entrypoint

Back to [[00 - Codebase Index|Codebase Index]] | [[00 - Index|Knowledge Base Home]]

> [!abstract] Overview
> App entrypoint, IST date helpers, English/Gujarati strings, paper-ledger theme, UI scaling, and local preferences.

## Files
- `lib/main.dart`
- `lib/core/date_utils.dart`
- `lib/core/strings.dart`
- `lib/core/theme.dart`
- `lib/core/ui_scale.dart`
- `lib/core/local_prefs.dart`

---
## lib/main.dart
```dart
import 'package:flutter/material.dart';

import 'core/strings.dart';
import 'core/theme.dart';
import 'core/ui_scale.dart';
import 'data/local_db.dart';
import 'data/sync_service.dart';
import 'screens/register_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocalDb.instance.init();
  await UiScaleController.instance.load();
  await AppStrings.load();
  // Fire-and-forget initial sync (never blocks instant offline launch).
  SyncService.instance.syncNow();
  runApp(const DoodhSetuApp());
}

class DoodhSetuApp extends StatelessWidget {
  const DoodhSetuApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: UiScaleController.instance.scale,
      builder: (context, scale, _) {
        return ValueListenableBuilder<AppLang>(
          valueListenable: AppStrings.language,
          builder: (context, _, _) {
            return MaterialApp(
              title: AppStrings.appTitle,
              debugShowCheckedModeBanner: false,
              theme: buildLedgerTheme(),
              builder: (context, child) {
                final mq = MediaQuery.of(context);
                return MediaQuery(
                  data: mq.copyWith(
                    textScaler: TextScaler.linear(scale),
                  ),
                  child: child ?? const SizedBox.shrink(),
                );
              },
              home: const RegisterScreen(),
            );
          },
        );
      },
    );
  }
}
```

---
## lib/core/date_utils.dart
```dart
import 'package:intl/intl.dart';

/// IST (Asia/Kolkata, UTC+5:30) date helpers so day-close matches the Postgres
/// `public.today_ist()` function.
class IstDate {
  IstDate._();

  static const Duration _istOffset = Duration(hours: 5, minutes: 30);
  static final DateFormat _isoDate = DateFormat('yyyy-MM-dd');
  static final DateFormat _displayDate = DateFormat('dd MMM yyyy');

  static DateTime nowIst() => DateTime.now().toUtc().add(_istOffset);

  static String today() => _isoDate.format(nowIst());

  static String yesterday() =>
      _isoDate.format(nowIst().subtract(const Duration(days: 1)));

  static String previousDay(String isoDate) {
    final parsed = _isoDate.parse(isoDate);
    return _isoDate.format(parsed.subtract(const Duration(days: 1)));
  }

  static String formatDisplay(String? isoDate) {
    if (isoDate == null || isoDate.trim().isEmpty) {
      return _displayDate.format(nowIst());
    }
    try {
      final parsed = _isoDate.parse(isoDate);
      return _displayDate.format(parsed);
    } catch (_) {
      return isoDate;
    }
  }

  static bool isPastDate(String isoDate) => isoDate.compareTo(today()) < 0;

  static String nowIsoUtc() => DateTime.now().toUtc().toIso8601String();
}
```

---
## lib/core/strings.dart
```dart
import 'package:flutter/foundation.dart';

import '../data/local_db.dart';

enum AppLang { en, gu }

/// Single-language strings controlled from Settings.
/// Default is English (`AppLang.en`); switchable to Gujarati (`AppLang.gu`).
class AppStrings {
  AppStrings._();

  static const String _metaKey = 'app_lang';
  static final ValueNotifier<AppLang> language =
      ValueNotifier<AppLang>(AppLang.en);

  static bool get isGu => language.value == AppLang.gu;

  static Future<void> load() async {
    final saved = await LocalDb.instance.getMeta(_metaKey);
    if (saved == 'gu') {
      language.value = AppLang.gu;
    } else {
      language.value = AppLang.en;
    }
  }

  static Future<void> setLanguage(AppLang lang) async {
    language.value = lang;
    await LocalDb.instance.setMeta(_metaKey, lang == AppLang.gu ? 'gu' : 'en');
  }

  static String _t(String en, String gu) => isGu ? gu : en;

  /// If a name is stored as `"English / ગુજરાતી"`, displays only the active
  /// language. Single-language names entered by the user display unchanged.
  static String displayName(String raw) {
    final sep = raw.indexOf(' / ');
    if (sep == -1) return raw;
    final en = raw.substring(0, sep).trim();
    final gu = raw.substring(sep + 3).trim();
    return isGu ? (gu.isEmpty ? en : gu) : (en.isEmpty ? gu : en);
  }

  // General
  static String get appTitle => _t('DoodhSetu', 'દૂધસેતુ');
  static String get menu => _t('Menu', 'મેનૂ');
  static String get today => _t('Today', 'આજે');
  static String get yesterday => _t('Yesterday', 'ગઈકાલે');
  static String get pickDate => _t('Date', 'તારીખ');
  static String get thisMonth => _t('This Month', 'આ મહિનો');
  static String get custom => _t('Custom', 'તારીખ પસંદ');
  static String get total => _t('Total', 'કુલ');
  static String get all => _t('All', 'બધા');
  static String get customer => _t('Customer', 'ગ્રાહક');
  static String get customers => _t('Customers', 'ગ્રાહકો');
  static String get products => _t('Products', 'વસ્તુઓ');
  static String get payments => _t('Payments', 'ચુકવણી');
  static String get returnsLabel => _t('Returns', 'પરત');
  static String get shareTable => _t('Share Table', 'ટેબલ શેર કરો');
  static String get importLabel => _t('Import', 'આયાત');
  static String get exportBackup => _t('Export Backup', 'બેકઅપ કાઢો');
  static String get settings => _t('Settings', 'સેટિંગ્સ');

  // Actions
  static String get newOrder => _t('+ New Order', '+ નવો ઓર્ડર');
  static String get editOrder => _t('Edit Order', 'ઓર્ડર સુધારો');
  static String get edit => _t('Edit', 'સુધારો');
  static String get viewOrder => _t('Order', 'ઓર્ડર');
  static String get dealerNote => _t('Dealer Note', 'ડીલર નોટ');
  static String get save => _t('Save', 'સાચવો');
  static String get saved => _t('Saved', 'સચવાઈ ગયું');
  static String get copy => _t('Copy', 'કોપી');
  static String get copied => _t('Copied', 'કોપી થયું');
  static String get share => _t('Share', 'શેર');
  static String get shareText => _t('Share Text', 'ટેક્સ્ટ શેર કરો');
  static String get change => _t('Change', 'બદલો');
  static String get close => _t('Close', 'બંધ કરો');
  static String get zoomReset => _t('Reset', 'મૂળ કદ');

  // Orders
  static String get delivered => _t('Delivered', 'પહોંચાડ્યું');
  static String get selectCustomer => _t('Pick Customer', 'ગ્રાહક પસંદ કરો');
  static String get prefilledHint =>
      _t('Prefilled from yesterday', 'ગઈકાલનો ઓર્ડર ભરેલો છે');
  static String get pastDayCorrectionHint => _t(
        'Past day: saves as correction',
        'પાછલો દિવસ: સુધારા તરીકે સચવાશે',
      );
  static String get noOrders => _t('No orders yet', 'હજુ કોઈ ઓર્ડર નથી');

  // Customers & Products
  static String get addCustomer => _t('+ Add Customer', '+ ગ્રાહક ઉમેરો');
  static String get editCustomer => _t('Edit Customer', 'ગ્રાહક સુધારો');
  static String get noCustomers => _t('No customers', 'કોઈ ગ્રાહક નથી');
  static String get name => _t('Name', 'નામ');
  static String get type => _t('Type', 'પ્રકાર');
  static String get phoneOptional => _t('Phone (Optional)', 'ફોન (મરજિયાત)');
  static String get active => _t('Active', 'ચાલુ');
  static String get inactive => _t('Inactive', 'બંધ');

  static String get addProduct => _t('+ Add Product', '+ વસ્તુ ઉમેરો');
  static String get editProduct => _t('Edit Product', 'વસ્તુ સુધારો');
  static String get noProducts => _t('No products', 'કોઈ વસ્તુ નથી');
  static String get productName => _t('Product Name', 'વસ્તુનું નામ');
  static String get brand => _t('Brand', 'બ્રાન્ડ');
  static String get unit => _t('Unit', 'એકમ');

  // Payments & Returns
  static String get received => _t('Received', 'મળેલ');
  static String get runningTotal => _t('Running Total', 'કુલ મળેલ');
  static String get amount => _t('Amount', 'રકમ');
  static String get lumpSum => _t('Lump Sum', 'એકસાથે');
  static String get perDelivery => _t('Per Delivery', 'ડિલિવરી વખતે');
  static String get pendingPayment => _t('Pending', 'બાકી');
  static String get lastPayment => _t('Last', 'છેલ્લું');
  static String get productOptional => _t('Product (Optional)', 'વસ્તુ (મરજિયાત)');
  static String get pricePerPiece => _t('Price per Piece', 'નંગ દીઠ ભાવ');
  static String get priceRequired =>
      _t('Enter a valid price (> 0)', 'સાચો ભાવ લખો (> 0)');
  static String get totalPriceCol => _t('Total ₹', 'કુલ ₹');
  static String get jama => _t('Jama', 'જમા');
  static String get baki => _t('Baki', 'બાકી');
  static String get kalNuJama => _t('Kal nu Jama', 'કાલનું જમા');
  static String get kalNuBaki => _t('Kal nu Baki', 'કાલનું બાકી');
  static String get saveJama => _t('Save Jama', 'જમા સાચવો');
  static String get extraRow => _t('Extra', 'વધારો');
  static String get orderRow => _t('Order', 'ઓર્ડર');
  static String get dealers => _t('Dealers', 'ડીલરો');
  static String get addDealer => _t('+ Add Dealer', '+ ડીલર ઉમેરો');
  static String get dealerName => _t('Dealer Name', 'ડીલરનું નામ');
  static String get dealersTotal => _t('Dealers Total', 'કુલ ડીલર');
  static String get dluNet => _t('DNU Net', 'DNU બાકી');
  static String get vijayBill => _t('Vijay Bill', 'વિજય બિલ');
  static String get removeDealer => _t('Remove', 'હટાવો');
  static String get paymentType => _t('Payment Type', 'ચુકવણી પ્રકાર');
  static String get savePaid => _t('Save Paid', 'જમા સાચવો');
  static String get addToPending => _t('Add to Pending', 'બાકીમાં ઉમેરો');
  static String get allPending => _t('All Pending', 'બધું બાકી');
  static String get addProductBtn => _t('+ Add Product', '+ વસ્તુ ઉમેરો');
  static String get noteOptional => _t('Note (Optional)', 'નોંધ (મરજિયાત)');
  static String get noPayments =>
      _t('No payments yet', 'હજુ કોઈ ચુકવણી નથી');
  static String get customerOptional =>
      _t('Customer (Optional)', 'ગ્રાહક (મરજિયાત)');
  static String get generalNone => _t('General / None', 'સામાન્ય');
  static String get qty => _t('Qty', 'જથ્થો');
  static String get reason => _t('Reason', 'કારણ');
  static String get noReturns => _t('No returns yet', 'હજુ કોઈ પરત નથી');

  // Settings
  static String get languageTitle => _t('Language', 'ભાષા');
  static String get textButtonSize =>
      _t('Text & Button Size', 'અક્ષર અને બટનનું કદ');
  static String get smaller => _t('Smaller', 'નાનું');
  static String get bigger => _t('Bigger', 'મોટું');
  static String get backupStatus => _t('Backup Status', 'બેકઅપ સ્થિતિ');
  static String get cloudSync => _t('Cloud Sync', 'ક્લાઉડ સિંક');
  static String get connected => _t('Connected', 'જોડાયેલ');
  static String get offlineOnly => _t('Offline only', 'ફક્ત ફોનમાં');
  static String get pending => _t('Pending', 'બાકી');
  static String get lastSync => _t('Last Sync', 'છેલ્લું સિંક');
  static String get never => _t('Never', 'હજુ નહીં');
  static String get nightlyBackup => _t('Nightly Backup', 'રાત્રે બેકઅપ');
  static String get syncNow => _t('Sync Now', 'હમણાં સિંક કરો');
  static String get importBackup => _t('Import Backup', 'બેકઅપ આયાત કરો');
  static String get exportDatabase => _t('Export Database', 'ડેટાબેઝ એક્સપોર્ટ કરો');
  static String get syncOfflineNote =>
      _t('Offline mode (no Supabase keys in build)', 'ઓફલાઇન મોડ');
  static String get synced => _t('Synced', 'સિંક થયું');
  static String get syncFailed => _t('Sync failed', 'સિંક નિષ્ફળ');
  static String get imported => _t('Imported', 'આયાત');
  static String get skippedDuplicates =>
      _t('Skipped duplicates', 'ડુપ્લિકેટ છોડ્યા');
  static String get importError => _t('Import error', 'આયાત ભૂલ');

  // Dashboard / Reports
  static String get dashboard => _t('Reports Dashboard', 'રિપોર્ટ ડેશબોર્ડ');
  static String get openDashboard => _t('Open Reports Dashboard', 'રિપોર્ટ ડેશબોર્ડ ખોલો');
  static String get periodDay => _t('Day', 'દિવસ');
  static String get periodWeek => _t('Week', 'અઠવાડિયું');
  static String get periodMonth => _t('Month', 'મહિનો');
  static String get periodYear => _t('Year', 'વર્ષ');
  static String get totalOrdersQty => _t('Total Qty Ordered', 'કુલ ઓર્ડર જથ્થો');
  static String get activeCustomersCount => _t('Active Customers', 'ગ્રાહકો');
  static String get totalPaymentsReceived => _t('Payments Received', 'મળેલ ચુકવણી');
  static String get totalReturnsQty => _t('Returns Qty', 'પરત જથ્થો');
  static String get byProduct => _t('By Product', 'વસ્તુ મુજબ');
  static String get byCustomer => _t('By Customer', 'ગ્રાહક મુજબ');
  static String get noDataPeriod => _t('No data for this period', 'આ સમયગાળામાં કોઈ માહિતી નથી');

  static String unitLabel(String unitType) {
    return _t('Piece', 'નંગ');
  }

  /// Always bilingual label for per-customer shared order notes.
  static String bilingualUnitLabel() => 'Piece / નંગ';

  /// Always bilingual name helper (shows both English & Gujarati when present).
  static String bilingualName(String raw) => raw;

  static String customerTypeLabel(String type) {
    switch (type) {
      case 'hotel':
        return _t('Hotel', 'હોટલ');
      case 'dairy':
        return _t('Dairy', 'ડેરી');
      case 'shop':
        return _t('Shop', 'દુકાન');
      default:
        return _t('Other', 'અન્ય');
    }
  }
}
```

---
## lib/core/theme.dart
```dart
import 'package:flutter/material.dart';

/// Paper ledger color palette designed for high contrast (4.5:1+) in daylight.
class LedgerColors {
  LedgerColors._();

  static const Color paper = Color(0xFFFAF3E3);
  static const Color paperAlt = Color(0xFFF2E6CE);
  static const Color paperHeader = Color(0xFFEAD9BA);
  static const Color paperTotal = Color(0xFFE3CEA8);
  static const Color gridLine = Color(0xFFBBA37E);
  static const Color gridLineStrong = Color(0xFF6B4E35);

  static const Color ink = Color(0xFF2B1D12); // ~13:1 on paper
  static const Color inkMuted = Color(0xFF5A4331); // ~7.2:1 on paper
  static const Color terracotta = Color(0xFFA84420); // ~5.4:1 with white
  static const Color terracottaDark = Color(0xFF7D2F14);
  static const Color deliveredGreen = Color(0xFF1E6B3A);
  static const Color white = Color(0xFFFFFFFF);
}

ThemeData buildLedgerTheme() {
  const baseTextTheme = TextTheme(
    bodyLarge: TextStyle(
      fontFamily: 'NotoSansGujarati',
      fontSize: 18,
      color: LedgerColors.ink,
      height: 1.25,
    ),
    bodyMedium: TextStyle(
      fontFamily: 'NotoSansGujarati',
      fontSize: 18,
      color: LedgerColors.ink,
      height: 1.25,
    ),
    titleLarge: TextStyle(
      fontFamily: 'NotoSansGujarati',
      fontSize: 22,
      fontWeight: FontWeight.w700,
      color: LedgerColors.ink,
      height: 1.2,
    ),
    titleMedium: TextStyle(
      fontFamily: 'NotoSansGujarati',
      fontSize: 20,
      fontWeight: FontWeight.w700,
      color: LedgerColors.ink,
      height: 1.2,
    ),
    labelLarge: TextStyle(
      fontFamily: 'NotoSansGujarati',
      fontSize: 18,
      fontWeight: FontWeight.w700,
      color: LedgerColors.white,
    ),
  );

  return ThemeData(
    useMaterial3: true,
    fontFamily: 'NotoSansGujarati',
    scaffoldBackgroundColor: LedgerColors.paper,
    colorScheme: const ColorScheme.light(
      primary: LedgerColors.terracotta,
      onPrimary: LedgerColors.white,
      secondary: LedgerColors.ink,
      onSecondary: LedgerColors.white,
      surface: LedgerColors.paper,
      onSurface: LedgerColors.ink,
      outline: LedgerColors.gridLineStrong,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: LedgerColors.ink,
      foregroundColor: LedgerColors.paper,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'NotoSansGujarati',
        fontSize: 21,
        fontWeight: FontWeight.w700,
        color: LedgerColors.paper,
      ),
    ),
    textTheme: baseTextTheme,
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: LedgerColors.terracotta,
        foregroundColor: LedgerColors.white,
        minimumSize: const Size(0, 56),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(
          fontFamily: 'NotoSansGujarati',
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: LedgerColors.ink,
        side: const BorderSide(color: LedgerColors.ink, width: 2),
        minimumSize: const Size(0, 56),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(
          fontFamily: 'NotoSansGujarati',
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    dividerColor: LedgerColors.gridLine,
  );
}
```

---
## lib/core/ui_scale.dart
```dart
import 'package:flutter/foundation.dart';

import '../data/local_db.dart';

/// App-wide text & button scale factor controlled from Settings.
/// Default (1.0) is already large (18sp+ body, 56dp+ buttons).
class UiScaleController {
  UiScaleController._();
  static final UiScaleController instance = UiScaleController._();

  static const double minScale = 0.90;
  static const double defaultScale = 1.00;
  static const double maxScale = 1.45;
  static const String _metaKey = 'ui_scale';

  final ValueNotifier<double> scale = ValueNotifier<double>(defaultScale);

  Future<void> load() async {
    final raw = await LocalDb.instance.getMeta(_metaKey);
    if (raw == null) return;
    final parsed = double.tryParse(raw);
    if (parsed == null) return;
    scale.value = parsed.clamp(minScale, maxScale);
  }

  Future<void> setScale(double value) async {
    final clamped = value.clamp(minScale, maxScale);
    scale.value = clamped;
    await LocalDb.instance.setMeta(_metaKey, clamped.toStringAsFixed(2));
  }
}
```

---
## lib/core/local_prefs.dart
```dart
import 'dart:convert';

import '../data/local_db.dart';

/// Stores UI-level defaults (per-product piece price and per-customer payment
/// preference) inside `sync_meta` so existing Supabase tables stay unchanged.
/// Editing a price or preference never modifies historical orders or payments.
class LocalPrefs {
  LocalPrefs._();

  static const _pricesKey = 'product_prices';
  static const _custPayTypeKey = 'customer_pay_types';

  static Future<Map<String, double>> getProductPrices() async {
    final raw = await LocalDb.instance.getMeta(_pricesKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map(
        (k, v) => MapEntry(k, (v as num).toDouble()),
      );
    } catch (_) {
      return {};
    }
  }

  static Future<void> setProductPrice(String productId, double price) async {
    final map = await getProductPrices();
    if (price <= 0) {
      map.remove(productId);
    } else {
      map[productId] = price;
    }
    await LocalDb.instance.setMeta(_pricesKey, jsonEncode(map));
  }

  // Per-customer, per-product negotiated price (not shown in main table)
  static const _custProdPricesPrefix = 'cust_prod_prices_';

  static Future<Map<String, double>> getCustomerProductPrices(
    String customerId,
  ) async {
    final raw =
        await LocalDb.instance.getMeta('$_custProdPricesPrefix$customerId');
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, (v as num).toDouble()));
    } catch (_) {
      return {};
    }
  }

  static Future<void> setCustomerProductPrice(
    String customerId,
    String productId,
    double price,
  ) async {
    final map = await getCustomerProductPrices(customerId);
    if (price <= 0) {
      map.remove(productId);
    } else {
      map[productId] = price;
    }
    await LocalDb.instance.setMeta(
      '$_custProdPricesPrefix$customerId',
      jsonEncode(map),
    );
  }

  static Future<Map<String, String>> getCustomerPayTypes() async {
    final raw = await LocalDb.instance.getMeta(_custPayTypeKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, v.toString()));
    } catch (_) {
      return {};
    }
  }

  static Future<void> setCustomerPayType(String customerId, String type) async {
    final map = await getCustomerPayTypes();
    map[customerId] = type;
    await LocalDb.instance.setMeta(_custPayTypeKey, jsonEncode(map));
  }

  // ---------------------------------------------------------------------------
  // Dealers (completely separate from customers)
  // ---------------------------------------------------------------------------
  static const _dealersKey = 'dealers_list';
  static const _dealerDayPrefix = 'dealer_day_';
  static const _manualRowsPrefix = 'ledger_manual_';

  static const List<Map<String, String>> defaultDealers = [
    {'id': 'd-rajhansh', 'name': 'Rajhansh / રાજહંશ'},
    {'id': 'd-gold', 'name': 'Gold / ગોલ્ડ'},
    {'id': 'd-tt', 'name': 'T.T.'},
    {'id': 'd-suvarna', 'name': 'Suvarna / સુવર્ણ'},
    {'id': 'd-dp', 'name': 'D.P. / ડી.પી.'},
    {'id': 'd-gira', 'name': 'Gira / ગિરા'},
  ];

  static Future<List<Map<String, String>>> getDealers() async {
    final raw = await LocalDb.instance.getMeta(_dealersKey);
    if (raw == null || raw.isEmpty) {
      return defaultDealers.map((e) => Map<String, String>.from(e)).toList();
    }
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      if (list.isEmpty) {
        return defaultDealers.map((e) => Map<String, String>.from(e)).toList();
      }
      return list
          .map((e) => Map<String, String>.from(e as Map))
          .toList();
    } catch (_) {
      return defaultDealers.map((e) => Map<String, String>.from(e)).toList();
    }
  }

  static Future<void> saveDealers(List<Map<String, String>> dealers) async {
    await LocalDb.instance.setMeta(_dealersKey, jsonEncode(dealers));
  }

  static Future<Map<String, dynamic>> getDealerDay(String isoDate) async {
    final raw = await LocalDb.instance.getMeta('$_dealerDayPrefix$isoDate');
    if (raw == null || raw.isEmpty) {
      return {
        'amounts': <String, double>{},
        'notes': <String, String>{},
        'vijay_jama': 0.0,
        'vijay_baki': 0.0,
      };
    }
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      final rawAmounts = (m['amounts'] as Map<String, dynamic>?) ?? {};
      final rawNotes = (m['notes'] as Map<String, dynamic>?) ?? {};
      return {
        'amounts': rawAmounts.map((k, v) => MapEntry(k, (v as num).toDouble())),
        'notes': rawNotes.map((k, v) => MapEntry(k, v.toString())),
        'dlu_jama': ((m['dlu_jama'] as num?) ?? 0).toDouble(),
        'dlu_baki': ((m['dlu_baki'] as num?) ?? 0).toDouble(),
        'vijay_jama': ((m['vijay_jama'] as num?) ?? 0).toDouble(),
        'vijay_baki': ((m['vijay_baki'] as num?) ?? 0).toDouble(),
      };
    } catch (_) {
      return {
        'amounts': <String, double>{},
        'notes': <String, String>{},
        'dlu_jama': 0.0,
        'dlu_baki': 0.0,
        'vijay_jama': 0.0,
        'vijay_baki': 0.0,
      };
    }
  }

  static Future<void> saveDealerDay({
    required String isoDate,
    required Map<String, double> amounts,
    required Map<String, String> notes,
    double dluJama = 0,
    double dluBaki = 0,
    required double vijayJama,
    required double vijayBaki,
  }) async {
    final payload = {
      'amounts': amounts,
      'notes': notes,
      'dlu_jama': dluJama,
      'dlu_baki': dluBaki,
      'vijay_jama': vijayJama,
      'vijay_baki': vijayBaki,
    };
    await LocalDb.instance.setMeta(
      '$_dealerDayPrefix$isoDate',
      jsonEncode(payload),
    );
  }

  // ---------------------------------------------------------------------------
  // Register View manual bottom rows: "Extra" and "Order" (no auto-fill)
  // ---------------------------------------------------------------------------
  static Future<Map<String, String>> getManualRowValues(
    String isoDate,
    String rowKey, // 'extra' | 'order'
  ) async {
    final raw =
        await LocalDb.instance.getMeta('$_manualRowsPrefix${isoDate}_$rowKey');
    if (raw == null || raw.isEmpty) return {};
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return m.map((k, v) => MapEntry(k, v.toString()));
    } catch (_) {
      return {};
    }
  }

  static Future<void> setManualRowValue(
    String isoDate,
    String rowKey,
    String productId,
    String value,
  ) async {
    final map = await getManualRowValues(isoDate, rowKey);
    if (value.trim().isEmpty) {
      map.remove(productId);
    } else {
      map[productId] = value.trim();
    }
    await LocalDb.instance.setMeta(
      '$_manualRowsPrefix${isoDate}_$rowKey',
      jsonEncode(map),
    );
  }
}
```
