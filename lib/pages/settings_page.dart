import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/app_strings.dart';
import '../core/backup_helper.dart';
import '../core/database_helper.dart';
import '../widgets/common_widgets.dart';
import 'manage_items_page.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.locale,
    required this.onLanguageChanged,
    required this.themeMode,
    required this.onThemeModeChanged,
  });

  final Locale locale;
  final ValueChanged<String> onLanguageChanged;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _busy = false;

  Future<void> _openManager({
    required String table,
    required String title,
  }) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ManageItemsPage(
          table: table,
          title: title,
        ),
      ),
    );

    if (mounted) setState(() {});
  }

  Future<void> _exportDatabase() async {
    if (_busy) return;
    setState(() => _busy = true);

    try {
      final content = await DatabaseHelper.instance.exportToJson();
      final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
      final saved = await BackupHelper.saveTextFile(
        content,
        'ajhezati_backup_$stamp.json',
      );

      if (!mounted) return;
      if (saved) showAppMessage(context, tr(context, 'exported'));
    } catch (error) {
      if (mounted) showAppMessage(context, tr(context, 'error'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importDatabase() async {
    if (_busy) return;

    final content = await BackupHelper.pickJsonFile();
    if (content == null || !mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(tr(context, 'importConfirmTitle')),
          content: Text(tr(context, 'importConfirmMessage')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(tr(context, 'no')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(tr(context, 'yes')),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);

    try {
      await DatabaseHelper.instance.importFromJson(content);

      if (!mounted) return;
      showAppMessage(context, tr(context, 'imported'));
      setState(() {});
    } on FormatException {
      if (mounted) showAppMessage(context, tr(context, 'invalidBackupFile'));
    } catch (error) {
      if (mounted) showAppMessage(context, tr(context, 'error'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
      children: [
        SectionHeader(
          title: tr(context, 'general'),
          icon: Icons.tune,
        ),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.meeting_room_outlined),
                title: Text(tr(context, 'rooms')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _openManager(
                  table: 'rooms',
                  title: tr(context, 'rooms'),
                ),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              ListTile(
                leading: const Icon(Icons.layers_outlined),
                title: Text(tr(context, 'floors')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _openManager(
                  table: 'floors',
                  title: tr(context, 'floors'),
                ),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              ListTile(
                leading: const Icon(Icons.category_outlined),
                title: Text(tr(context, 'deviceTypes')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _openManager(
                  table: 'device_types',
                  title: tr(context, 'deviceTypes'),
                ),
              ),
            ],
          ),
        ),
        SectionHeader(
          title: tr(context, 'appearance'),
          icon: Icons.palette_outlined,
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(context, 'language'),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment<String>(
                        value: 'ar',
                        label: Text(tr(context, 'arabic')),
                      ),
                      ButtonSegment<String>(
                        value: 'en',
                        label: Text(tr(context, 'english')),
                      ),
                    ],
                    selected: {widget.locale.languageCode},
                    onSelectionChanged: (selection) {
                      widget.onLanguageChanged(selection.first);
                    },
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  tr(context, 'themeMode'),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.light,
                        icon: const Icon(Icons.light_mode_outlined, size: 18),
                        label: Text(tr(context, 'light')),
                      ),
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.dark,
                        icon: const Icon(Icons.dark_mode_outlined, size: 18),
                        label: Text(tr(context, 'dark')),
                      ),
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.system,
                        icon: const Icon(Icons.brightness_auto_outlined,
                            size: 18),
                        label: Text(tr(context, 'system')),
                      ),
                    ],
                    selected: {widget.themeMode},
                    onSelectionChanged: (selection) {
                      widget.onThemeModeChanged(selection.first);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        SectionHeader(
          title: tr(context, 'dataManagement'),
          icon: Icons.storage_outlined,
        ),
        Card(
          child: Column(
            children: [
              ListTile(
                enabled: !_busy,
                leading: const Icon(Icons.file_upload_outlined),
                title: Text(tr(context, 'exportDatabase')),
                subtitle: Text(tr(context, 'exportDatabaseHint')),
                trailing: _busy
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.chevron_right),
                onTap: _exportDatabase,
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              ListTile(
                enabled: !_busy,
                leading: const Icon(Icons.file_download_outlined),
                title: Text(tr(context, 'importDatabase')),
                subtitle: Text(tr(context, 'importDatabaseHint')),
                trailing: const Icon(Icons.chevron_right),
                onTap: _importDatabase,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
