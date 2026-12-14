import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/date_utils.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../core/ui_scale.dart';
import '../data/local_db.dart';
import '../data/sync_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String? _lastSync;
  int _pendingCount = 0;
  bool _syncing = false;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  Future<void> _loadStatus() async {
    final lastSync = await LocalDb.instance.getMeta('last_sync_at');
    final pending = await LocalDb.instance.getPendingOutboxCount();
    if (!mounted) return;
    setState(() {
      _lastSync = lastSync;
      _pendingCount = pending;
    });
  }

  Future<void> _runSync() async {
    setState(() {
      _syncing = true;
      _statusMessage = null;
    });
    final res = await SyncService.instance.syncNow();
    await _loadStatus();
    if (!mounted) return;
    setState(() {
      _syncing = false;
      if (!res.configured) {
        _statusMessage = AppStrings.syncOfflineNote;
      } else if (res.error != null) {
        _statusMessage = '${AppStrings.syncFailed}: ${res.error}';
      } else {
        _statusMessage = '${AppStrings.synced} (↑${res.pushed} ↓${res.pulled})';
      }
    });
  }

  Future<void> _importBackup() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json', 'txt'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.first;
      String raw;
      if (file.bytes != null) {
        raw = utf8.decode(file.bytes!);
      } else if (!kIsWeb && file.path != null) {
        raw = await File(file.path!).readAsString();
      } else {
        return;
      }

      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final outcome = await LocalDb.instance.importFullBackup(decoded);
      await _loadStatus();
      if (!mounted) return;
      setState(() {
        _statusMessage =
            '${AppStrings.imported}: ${outcome.inserted}  •  ${AppStrings.skippedDuplicates}: ${outcome.skipped}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = '${AppStrings.importError}: $e';
      });
    }
  }

  Future<void> _exportDatabase() async {
    try {
      final jsonText = await LocalDb.instance.exportFullDatabaseJson();
      final fileName = 'doodhsetu-backup-${IstDate.today()}.json';
      if (kIsWeb) {
        final bytes = Uint8List.fromList(utf8.encode(jsonText));
        await Share.shareXFiles(
          [XFile.fromData(bytes, name: fileName, mimeType: 'application/json')],
          subject: fileName,
        );
      } else {
        final dir = await getTemporaryDirectory();
        final file = File(p.join(dir.path, fileName));
        await file.writeAsString(jsonText);
        await Share.shareXFiles(
          [XFile(file.path, mimeType: 'application/json')],
          subject: fileName,
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = '${AppStrings.importError}: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final configured = SyncService.instance.isConfigured;

    return ValueListenableBuilder<AppLang>(
      valueListenable: AppStrings.language,
      builder: (context, lang, _) {
        return Scaffold(
          appBar: AppBar(title: Text(AppStrings.settings)),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // 1) Language selector (Default English, switchable to Gujarati)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: LedgerColors.paperAlt,
                    border: Border.all(
                      color: LedgerColors.gridLineStrong,
                      width: 1.8,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        AppStrings.languageTitle,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: LedgerColors.ink,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _LangButton(
                              label: 'English',
                              selected: lang == AppLang.en,
                              onTap: () => AppStrings.setLanguage(AppLang.en),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _LangButton(
                              label: 'ગુજરાતી',
                              selected: lang == AppLang.gu,
                              onTap: () => AppStrings.setLanguage(AppLang.gu),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // 2) Text & Button Size Slider
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: LedgerColors.paperAlt,
                    border: Border.all(
                      color: LedgerColors.gridLineStrong,
                      width: 1.8,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ValueListenableBuilder<double>(
                    valueListenable: UiScaleController.instance.scale,
                    builder: (context, scale, _) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            AppStrings.textButtonSize,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: LedgerColors.ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${(scale * 100).round()}%',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              color: LedgerColors.terracotta,
                            ),
                          ),
                          Slider(
                            value: scale,
                            min: UiScaleController.minScale,
                            max: UiScaleController.maxScale,
                            divisions: 11,
                            activeColor: LedgerColors.terracotta,
                            inactiveColor: LedgerColors.gridLine,
                            label: '${(scale * 100).round()}%',
                            onChanged: (v) =>
                                UiScaleController.instance.setScale(v),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                AppStrings.smaller,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: LedgerColors.inkMuted,
                                ),
                              ),
                              Text(
                                AppStrings.bigger,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: LedgerColors.inkMuted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 52 * scale,
                            child: OutlinedButton(
                              onPressed: () => UiScaleController.instance
                                  .setScale(UiScaleController.defaultScale),
                              child: Text(AppStrings.zoomReset),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),

                const SizedBox(height: 16),

                // 3) Backup & Sync Status
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: LedgerColors.paperAlt,
                    border: Border.all(
                      color: LedgerColors.gridLineStrong,
                      width: 1.8,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        AppStrings.backupStatus,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: LedgerColors.ink,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _StatusRow(
                        label: AppStrings.cloudSync,
                        value: configured
                            ? AppStrings.connected
                            : AppStrings.offlineOnly,
                        valueColor: configured
                            ? LedgerColors.deliveredGreen
                            : LedgerColors.terracottaDark,
                      ),
                      const SizedBox(height: 8),
                      _StatusRow(
                        label: AppStrings.pending,
                        value: '$_pendingCount',
                        valueColor: _pendingCount == 0
                            ? LedgerColors.deliveredGreen
                            : LedgerColors.terracottaDark,
                      ),
                      const SizedBox(height: 8),
                      _StatusRow(
                        label: AppStrings.lastSync,
                        value: _lastSync == null
                            ? AppStrings.never
                            : _lastSync!.replaceFirst('T', ' ').substring(0, 16),
                        valueColor: LedgerColors.ink,
                      ),
                      const SizedBox(height: 8),
                      _StatusRow(
                        label: AppStrings.nightlyBackup,
                        value: 'Google Drive',
                        valueColor: LedgerColors.inkMuted,
                      ),
                      if (_statusMessage != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          _statusMessage!,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: LedgerColors.ink,
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      SizedBox(
                        height: 56,
                        child: ElevatedButton.icon(
                          onPressed: _syncing ? null : _runSync,
                          icon: _syncing
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: LedgerColors.white,
                                  ),
                                )
                              : const Icon(Icons.sync, size: 26),
                          label: Text(AppStrings.syncNow),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 56,
                        child: OutlinedButton.icon(
                          onPressed: _importBackup,
                          icon: const Icon(Icons.upload_file, size: 24),
                          label: Text(AppStrings.importBackup),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 56,
                        child: OutlinedButton.icon(
                          onPressed: _exportDatabase,
                          icon: const Icon(Icons.download, size: 24),
                          label: Text(AppStrings.exportDatabase),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _LangButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _LangButton({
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
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? LedgerColors.ink : LedgerColors.gridLineStrong,
              width: 2,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: selected ? LedgerColors.paper : LedgerColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;

  const _StatusRow({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 16, color: LedgerColors.inkMuted),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}
