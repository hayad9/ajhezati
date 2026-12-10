import 'package:flutter/material.dart';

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
  State<ManageItemsPage> createState() => _ManageItemsPageState();
}

class _ManageItemsPageState extends State<ManageItemsPage> {
  Future<List<Map<String, Object?>>> _loadItems() {
    if (widget.table == 'rooms') {
      return DatabaseHelper.instance.getRooms();
    }

    if (widget.table == 'floors') {
      return DatabaseHelper.instance.getFloors();
    }

    return DatabaseHelper.instance.getDeviceTypes();
  }

  /// يطلب من المستخدم اسم طابق جديد ويضيفه، ثم يعيد الاسم.
  Future<String?> _promptNewFloor() async {
    final controller = TextEditingController();

    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(tr(context, 'addFloor')),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: InputDecoration(labelText: tr(context, 'name')),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(tr(context, 'cancel')),
            ),
            FilledButton(
              onPressed: () {
                final value = controller.text.trim();
                if (value.isNotEmpty) Navigator.pop(dialogContext, value);
              },
              child: Text(tr(context, 'save')),
            ),
          ],
        );
      },
    );

    final trimmed = name?.trim() ?? '';
    if (trimmed.isEmpty) return null;

    try {
      await DatabaseHelper.instance.addNamedItem('floors', trimmed);
    } on DuplicateEntryException {
      // الطابق موجود مسبقاً، يمكن اختياره مباشرة.
    } catch (error) {
      if (mounted) showAppMessage(context, error.toString());
      return null;
    }

    return trimmed;
  }

  Future<void> _openItemDialog({
    Map<String, Object?>? item,
  }) async {
    final nameController = TextEditingController(
      text: '${item?['name'] ?? ''}',
    );

    final isRoom = widget.table == 'rooms';

    var floors = isRoom
        ? await DatabaseHelper.instance.getFloors()
        : const <Map<String, Object?>>[];

    var selectedFloor = '${item?['floor'] ?? ''}';
    if (selectedFloor.isEmpty && floors.isNotEmpty) {
      selectedFloor = '${floors.first['name']}';
    }

    if (!mounted) {
      nameController.dispose();
      return;
    }

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: Text(
                item == null ? tr(context, 'add') : tr(context, 'edit'),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameController,
                      autofocus: true,
                      decoration: InputDecoration(
                        labelText: tr(context, 'name'),
                      ),
                    ),
                    if (isRoom) ...[
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        initialValue:
                            selectedFloor.isEmpty ? null : selectedFloor,
                        decoration: InputDecoration(
                          labelText: tr(context, 'floor'),
                        ),
                        hint: Text(tr(context, 'chooseFloor')),
                        items: floors
                            .map(
                              (floor) => DropdownMenuItem<String>(
                                value: '${floor['name']}',
                                child: Text('${floor['name']}'),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          setDialogState(() => selectedFloor = value ?? '');
                        },
                      ),
                      if (floors.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            tr(context, 'noFloors'),
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                          ),
                        ),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton.icon(
                          onPressed: () async {
                            final newFloor = await _promptNewFloor();
                            if (newFloor == null || !mounted) return;

                            final updated =
                                await DatabaseHelper.instance.getFloors();
                            if (!mounted) return;

                            setDialogState(() {
                              floors = updated;
                              selectedFloor = newFloor;
                            });
                          },
                          icon: const Icon(Icons.add_location_alt_outlined),
                          label: Text(tr(context, 'addFloor')),
                        ),
                      ),
                    ],
                  ],
                ),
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
      },
    );

    final name = nameController.text.trim();

    Future.delayed(const Duration(milliseconds: 300), () {
      nameController.dispose();
    });

    if (result != true || name.isEmpty) return;

    final floor = isRoom ? selectedFloor.trim() : '';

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
    } on DuplicateEntryException {
      if (!mounted) return;

      showAppMessage(context, tr(context, 'duplicate'));
    } catch (error) {
      if (!mounted) return;

      showAppMessage(context, error.toString());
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
    } on DuplicateEntryException {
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
              final titleText =
                  floor.isNotEmpty ? '$floor - $roomName' : roomName;

              return ListTile(
                leading: Icon(
                  widget.table == 'rooms'
                      ? Icons.meeting_room
                      : widget.table == 'floors'
                          ? Icons.layers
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
