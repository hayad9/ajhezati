import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/app_strings.dart';
import '../core/constants.dart';
import '../core/database_helper.dart';
import '../widgets/common_widgets.dart';
import '../widgets/device_image.dart';
import 'device_form_page.dart';
import 'inventory_form_page.dart';

class DeviceDetailsPage extends StatefulWidget {
  const DeviceDetailsPage({
    super.key,
    required this.deviceId,
  });

  final int deviceId;

  @override
  State<DeviceDetailsPage> createState() => _DeviceDetailsPageState();
}

class _DeviceDetailsPageState extends State<DeviceDetailsPage> {
  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _editDevice(
    Map<String, Object?> device,
  ) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => DeviceFormPage(device: device),
      ),
    );

    if (changed == true) _refresh();
  }

  Future<void> _addInventory(
    Map<String, Object?> device,
  ) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => InventoryFormPage(device: device),
      ),
    );

    if (changed == true) _refresh();
  }

  Future<void> _deleteRecord(int recordId) async {
    final confirmed = await showDeleteConfirmation(context);
    if (!confirmed) return;

    await DatabaseHelper.instance.deleteInventoryRecord(recordId);
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, Object?>?>(
      future: DatabaseHelper.instance.getDevice(widget.deviceId),
      builder: (context, deviceSnapshot) {
        if (deviceSnapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final device = deviceSnapshot.data;

        if (device == null) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(child: Text(tr(context, 'noDevices'))),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(tr(context, 'deviceDetails')),
            actions: [
              IconButton(
                onPressed: () => _editDevice(device),
                icon: const Icon(Icons.edit),
              ),
              IconButton(
                onPressed: () async {
                  final navigator = Navigator.of(context);
                  final confirmed = await showDeleteConfirmation(context);
                  if (!confirmed) return;
                  await DatabaseHelper.instance.deleteDevice(widget.deviceId);
                  if (!mounted) return;
                  navigator.pop(true);
                },
                icon: const Icon(Icons.delete),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Center(
                child: DeviceImage(
                  imagePath: device['image_path'] as String?,
                  typeName: device['type_name'] as String?,
                  size: 190,
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Column(
                    children: [
                      DetailItem(
                        label: tr(context, 'deviceType'),
                        value: '${device['type_name']}',
                      ),
                      DetailItem(
                        label: tr(context, 'model'),
                        value: '${device['model']}',
                      ),
                      DetailItem(
                        label: tr(context, 'serialNumber'),
                        value: '${device['serial_number']}',
                      ),
                      DetailItem(
                        label: tr(context, 'assignedUser'),
                        value: '${device['assigned_user'] ?? ''}',
                      ),
                      DetailItem(
                        label: tr(context, 'specs'),
                        value: '${device['specs'] ?? ''}',
                      ),
                      DetailItem(
                        label: tr(context, 'accessories'),
                        value: '${device['accessories'] ?? ''}',
                      ),
                      DetailItem(
                        label: tr(context, 'room'),
                        value: '${device['room_name']}',
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            Text(
                              tr(context, 'status'),
                              style: Theme.of(context)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                            ),
                            const Spacer(),
                            StatusChip(status: '${device['status']}'),
                          ],
                        ),
                      ),
                      DetailItem(
                        label: tr(context, 'notes'),
                        value: '${device['notes'] ?? ''}',
                      ),
                    ],
                  ),
                ),
              ),
              SectionHeader(
                title: tr(context, 'inventoryHistory'),
                icon: Icons.history,
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FilledButton.icon(
                  onPressed: () => _addInventory(device),
                  icon: const Icon(Icons.fact_check),
                  label: Text(tr(context, 'addInventory')),
                ),
              ),
              const SizedBox(height: 12),
              FutureBuilder<List<Map<String, Object?>>>(
                future: DatabaseHelper.instance.getInventoryRecords(
                  widget.deviceId,
                ),
                builder: (context, inventorySnapshot) {
                  if (!inventorySnapshot.hasData) {
                    return const Center(
                      child: CircularProgressIndicator(),
                    );
                  }

                  final records = inventorySnapshot.data!;

                  if (records.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(24),
                      child: Center(
                        child: Text(tr(context, 'noInventory')),
                      ),
                    );
                  }

                  return Column(
                    children: records.map((record) {
                      final inventoryDate = DateTime.parse(
                        '${record['inventory_date']}',
                      ).toLocal();

                      final notes = '${record['notes'] ?? ''}';

                      return Card(
                        child: ListTile(
                          leading: DeviceImage(
                            imagePath: record['image_path'] as String?,
                            typeName: record['type_name'] as String?,
                            size: 54,
                          ),
                          title: Text(
                            DateFormat(
                              'yyyy-MM-dd HH:mm',
                            ).format(inventoryDate),
                          ),
                          subtitle: Text(
                            '${record['room_name']}\n'
                            '${statusText(context, '${record['status']}')}'
                            '${notes.isEmpty ? '' : '\n$notes'}',
                          ),
                          isThreeLine: true,
                          trailing: IconButton(
                            onPressed: () => _deleteRecord(
                              record['id'] as int,
                            ),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
