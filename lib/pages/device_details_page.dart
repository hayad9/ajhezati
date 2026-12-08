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

  Widget _buildHeaderCard(
    BuildContext context,
    Map<String, Object?> device,
  ) {
    final theme = Theme.of(context);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [
              theme.colorScheme.primary.withValues(alpha: 0.18),
              theme.colorScheme.primary.withValues(alpha: 0.04),
            ],
          ),
        ),
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            DeviceImage(
              imagePath: device['image_path'] as String?,
              typeName: device['type_name'] as String?,
              size: 104,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${device['model']}',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${device['type_name']}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  StatusChip(status: '${device['status']}'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// بطاقة معلومات بصفوف مفصولة بخطوط رفيعة لإظهار البيانات بشكل مرتب.
  Widget _buildInfoCard(BuildContext context, List<Widget> children) {
    final divider = Divider(
      height: 1,
      indent: 16,
      endIndent: 16,
      color:
          Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.5),
    );

    final rows = <Widget>[];
    for (var index = 0; index < children.length; index++) {
      if (index > 0) rows.add(divider);
      rows.add(children[index]);
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(children: rows),
      ),
    );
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
              _buildHeaderCard(context, device),
              SectionHeader(
                title: tr(context, 'basicInfo'),
                icon: Icons.badge_outlined,
              ),
              _buildInfoCard(context, [
                InfoRow(
                  icon: Icons.category_outlined,
                  label: tr(context, 'deviceType'),
                  value: '${device['type_name']}',
                ),
                InfoRow(
                  icon: Icons.memory_outlined,
                  label: tr(context, 'model'),
                  value: '${device['model']}',
                ),
                InfoRow(
                  icon: Icons.qr_code_2_outlined,
                  label: tr(context, 'serialNumber'),
                  value: '${device['serial_number']}',
                ),
                InfoRow(
                  icon: Icons.person_outline,
                  label: tr(context, 'assignedUser'),
                  value: '${device['assigned_user'] ?? ''}',
                ),
                InfoRow(
                  icon: Icons.meeting_room_outlined,
                  label: tr(context, 'room'),
                  value: '${device['room_name']}',
                ),
                InfoRow(
                  icon: Icons.layers_outlined,
                  label: tr(context, 'floor'),
                  value: '${device['floor'] ?? ''}',
                ),
                InfoRow(
                  icon: Icons.flag_outlined,
                  label: tr(context, 'status'),
                  value: '${device['status']}',
                  trailing: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: StatusChip(status: '${device['status']}'),
                  ),
                ),
              ]),
              SectionHeader(
                title: tr(context, 'techDetails'),
                icon: Icons.tune_outlined,
              ),
              _buildInfoCard(context, [
                DetailItem(
                  label: tr(context, 'specs'),
                  value: '${device['specs'] ?? ''}',
                ),
                DetailItem(
                  label: tr(context, 'accessories'),
                  value: '${device['accessories'] ?? ''}',
                ),
              ]),
              SectionHeader(
                title: tr(context, 'notes'),
                icon: Icons.sticky_note_2_outlined,
              ),
              _buildInfoCard(context, [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    '${device['notes'] ?? ''}'.trim().isEmpty
                        ? tr(context, 'noNotes')
                        : '${device['notes']}',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
              ]),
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
