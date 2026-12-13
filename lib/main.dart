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
