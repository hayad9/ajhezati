import 'package:flutter/material.dart';

import '../core/app_strings.dart';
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

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        ListTile(
          leading: const Icon(Icons.meeting_room),
          title: Text(tr(context, 'rooms')),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _openManager(
            table: 'rooms',
            title: tr(context, 'rooms'),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.category),
          title: Text(tr(context, 'deviceTypes')),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _openManager(
            table: 'device_types',
            title: tr(context, 'deviceTypes'),
          ),
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.language),
          title: Text(tr(context, 'language')),
        ),
        RadioListTile<String>(
          value: 'ar',
          groupValue: widget.locale.languageCode,
          title: Text(tr(context, 'arabic')),
          onChanged: (value) {
            if (value != null) {
              widget.onLanguageChanged(value);
            }
          },
        ),
        RadioListTile<String>(
          value: 'en',
          groupValue: widget.locale.languageCode,
          title: Text(tr(context, 'english')),
          onChanged: (value) {
            if (value != null) {
              widget.onLanguageChanged(value);
            }
          },
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.brightness_6),
          title: Text(tr(context, 'themeMode')),
        ),
        RadioListTile<ThemeMode>(
          value: ThemeMode.light,
          groupValue: widget.themeMode,
          title: Text(tr(context, 'light')),
          onChanged: (value) {
            if (value != null) {
              widget.onThemeModeChanged(value);
            }
          },
        ),
        RadioListTile<ThemeMode>(
          value: ThemeMode.dark,
          groupValue: widget.themeMode,
          title: Text(tr(context, 'dark')),
          onChanged: (value) {
            if (value != null) {
              widget.onThemeModeChanged(value);
            }
          },
        ),
        RadioListTile<ThemeMode>(
          value: ThemeMode.system,
          groupValue: widget.themeMode,
          title: Text(tr(context, 'system')),
          onChanged: (value) {
            if (value != null) {
              widget.onThemeModeChanged(value);
            }
          },
        ),
      ],
    );
  }
}