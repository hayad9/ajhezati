import 'package:flutter/material.dart';

import '../core/app_strings.dart';

void showAppMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message)),
  );
}

Future<bool> showDeleteConfirmation(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: Text(tr(context, 'delete')),
        content: Text(tr(context, 'confirmDelete')),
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

  return result ?? false;
}

class DetailItem extends StatelessWidget {
  const DetailItem({
    super.key,
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge,
      ),
      subtitle: Text(
        value.trim().isEmpty ? '—' : value,
        style: Theme.of(context).textTheme.bodyLarge,
      ),
    );
  }
}