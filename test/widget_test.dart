import 'package:doodhsetu/core/strings.dart';
import 'package:doodhsetu/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formatQty trims trailing zeros cleanly', () {
    expect(formatQty(0), '');
    expect(formatQty(12.0), '12');
    expect(formatQty(0.5), '0.5');
    expect(formatQty(2.25), '2.25');
    expect(formatTotalQty(0), '0');
    expect(formatTotalQty(15.0), '15');
  });

  test('defaults to English and switches to Gujarati cleanly', () {
    AppStrings.language.value = AppLang.en;
    expect(AppStrings.returnsLabel, 'Returns');
    expect(AppStrings.importLabel, 'Import');
    expect(AppStrings.shareTable, 'Share Table');

    AppStrings.language.value = AppLang.gu;
    expect(AppStrings.returnsLabel, 'પરત');
    expect(AppStrings.importLabel, 'આયાત');
    expect(AppStrings.shareTable, 'ટેબલ શેર કરો');

    // Reset back to default English
    AppStrings.language.value = AppLang.en;
  });
}
