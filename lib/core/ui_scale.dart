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
