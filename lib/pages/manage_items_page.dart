import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../core/app_strings.dart';
import '../core/constants.dart';
import '../core/database_helper.dart';
import '../widgets/common_widgets.dart';

class ManageItemsPage extends StatefulWidget {
  const ManageItemsPage({
    super.key,
    required this.table,
    required this.title,
  });

  final String table;
  final String title;

  @override
  State<ManageItemsPage> createState() =>
      _ManageItemsPageState();
}

class _ManageItemsPageState extends State<ManageItemsPage> {
  Future<List<Map<String, Object?>>> _loadItems() {
    if (widget.table == 'rooms') {
      return DatabaseHelper.instance.getRooms();
    }

    return DatabaseHelper.instance.getDeviceTypes();
  }

  Future<void> _openItemDialog({
    Map<String, Object?>? item,
  }) async {
    final nameController = TextEditingController(
      text: '${item?['name'] ?? ''}',
    );
    final floorController = TextEditingController(
      text: '${item?['floor'] ?? ''}',
    );

    final isRoom = widget.table == 'rooms';

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(
            item == null
                ? tr(context, 'add')
                : tr(context, 'edit'),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isRoom) ...[
                TextField(
                  controller: floorController,
                  decoration: InputDecoration(
                    labelText: tr(context, 'floor'),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: nameController,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: tr(context, 'name'),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(tr(context, 'cancel')),
            ),
            FilledButton(
              onPressed: () {
                if (nameController.text.trim().isNotEmpty) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: Text(tr(context, 'save')),
            ),
          ],
        );
      },
    );

    final name = nameController.text.trim();
    final floor = floorController.text.trim();

    Future.delayed(const Duration(milliseconds: 300), () {
      nameController.dispose();
      floorController.dispose();
    });

    if (result != true || name.isEmpty) return;

    try {
      if (item == null) {
        await DatabaseHelper.instance.addNamedItem(
          widget.table,
          name,
          floor: floor,
        );
      } else {
        await DatabaseHelper.instance.updateNamedItem(
          widget.table,
          item['id'] as int,
          name,
          floor: floor,
        );
      }

      if (mounted) setState(() {});
    } on DatabaseException catch (error) {
      if (!mounted) return;

      if (error.isUniqueConstraintError()) {
        showAppMessage(context, tr(context, 'duplicate'));
      } else {
        showAppMessage(context, error.toString());
      }
    }
  }

  Future<void> _deleteItem(
      Map<String, Object?> item,
      ) async {
    final confirmed = await showDeleteConfirmation(context);
    if (!confirmed) return;

    try {
      await DatabaseHelper.instance.deleteNamedItem(
        widget.table,
        item['id'] as int,
      );

      if (mounted) setState(() {});
    } on DatabaseException {
      if (mounted) {
        showAppMessage(context, tr(context, 'cannotDelete'));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: FutureBuilder<List<Map<String, Object?>>>(
        future: _loadItems(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final items = snapshot.data!;

          return ListView.separated(
            itemCount: items.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final item = items[index];
              final floor = item['floor'] as String? ?? '';
              final roomName = item['name'] as String? ?? '';
              final titleText = floor.isNotEmpty ? '$floor - $roomName' : roomName;

              return ListTile(
                leading: Icon(
                  widget.table == 'rooms'
                      ? Icons.meeting_room
                      : getDeviceTypeIcon('${item['name']}'),
                ),
                title: Text(titleText),
                trailing: PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'edit') {
                      _openItemDialog(item: item);
                    }

                    if (value == 'delete') {
                      _deleteItem(item);
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'edit',
                      child: Text(tr(context, 'edit')),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text(tr(context, 'delete')),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openItemDialog(),
        icon: const Icon(Icons.add),
        label: Text(tr(context, 'add')),
      ),
    );
  }
}
