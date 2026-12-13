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
