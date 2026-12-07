import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/constants.dart';
import '../core/database_helper.dart';
import '../widgets/common_widgets.dart';
import '../widgets/device_image.dart';
import 'device_details_page.dart';
import 'device_form_page.dart';

class DevicesPage extends StatefulWidget {
  const DevicesPage({super.key});

  @override
  State<DevicesPage> createState() => _DevicesPageState();
}

class _DevicesPageState extends State<DevicesPage> {
  final TextEditingController _searchController =
  TextEditingController();

  int? _selectedTypeId;
  int? _selectedRoomId;
  String? _selectedStatus;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _openDeviceForm({
    Map<String, Object?>? device,
  }) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => DeviceFormPage(device: device),
      ),
    );

    if (changed == true) _refresh();
  }

  Future<void> _openDeviceDetails(int deviceId) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DeviceDetailsPage(deviceId: deviceId),
      ),
    );

    _refresh();
  }

  Future<void> _deleteDevice(int deviceId) async {
    final confirmed = await showDeleteConfirmation(context);
    if (!confirmed) return;

    await DatabaseHelper.instance.deleteDevice(deviceId);
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FutureBuilder<List<List<Map<String, Object?>>>>(
        future: Future.wait([
          DatabaseHelper.instance.getDeviceTypes(),
          DatabaseHelper.instance.getRooms(),
        ]),
        builder: (context, metadataSnapshot) {
          if (!metadataSnapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final types = metadataSnapshot.data![0];
          final rooms = metadataSnapshot.data![1];

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                child: TextField(
                  controller: _searchController,
                  onChanged: (_) => _refresh(),
                  decoration: InputDecoration(
                    labelText: tr(context, 'search'),
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchController.text.isEmpty
                        ? null
                        : IconButton(
                      onPressed: () {
                        _searchController.clear();
                        _refresh();
                      },
                      icon: const Icon(Icons.clear),
                    ),
                  ),
                ),
              ),
              ExpansionTile(
                leading: const Icon(Icons.filter_alt),
                title: Text(tr(context, 'filters')),
                childrenPadding: const EdgeInsets.all(12),
                children: [
                  DropdownButtonFormField<int?>(
                    value: _selectedTypeId,
                    decoration: InputDecoration(
                      labelText: tr(context, 'deviceType'),
                    ),
                    items: [
                      DropdownMenuItem<int?>(
                        value: null,
                        child: Text(tr(context, 'all')),
                      ),
                      ...types.map(
                            (type) => DropdownMenuItem<int?>(
                          value: type['id'] as int,
                          child: Text('${type['name']}'),
                        ),
                      ),
                    ],
                    onChanged: (value) {
                      setState(() => _selectedTypeId = value);
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int?>(
                    value: _selectedRoomId,
                    decoration: InputDecoration(
                      labelText: tr(context, 'room'),
                    ),
                    items: [
                      DropdownMenuItem<int?>(
                        value: null,
                        child: Text(tr(context, 'all')),
                      ),
                      ...rooms.map(
                            (room) => DropdownMenuItem<int?>(
                          value: room['id'] as int,
                          child: Text('${room['name']}'),
                        ),
                      ),
                    ],
                    onChanged: (value) {
                      setState(() => _selectedRoomId = value);
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    value: _selectedStatus,
                    decoration: InputDecoration(
                      labelText: tr(context, 'status'),
                    ),
                    items: [
                      DropdownMenuItem<String?>(
                        value: null,
                        child: Text(tr(context, 'all')),
                      ),
                      ...deviceStatuses.map(
                            (status) => DropdownMenuItem<String?>(
                          value: status,
                          child: Text(statusText(context, status)),
                        ),
                      ),
                    ],
                    onChanged: (value) {
                      setState(() => _selectedStatus = value);
                    },
                  ),
                  TextButton.icon(
                    onPressed: () {
                      setState(() {
                        _selectedTypeId = null;
                        _selectedRoomId = null;
                        _selectedStatus = null;
                      });
                    },
                    icon: const Icon(Icons.restart_alt),
                    label: Text(tr(context, 'clearFilters')),
                  ),
                ],
              ),
              Expanded(
                child: FutureBuilder<List<Map<String, Object?>>>(
                  future: DatabaseHelper.instance.getDevices(
                    search: _searchController.text,
                    typeId: _selectedTypeId,
                    roomId: _selectedRoomId,
                    status: _selectedStatus,
                  ),
                  builder: (context, devicesSnapshot) {
                    if (!devicesSnapshot.hasData) {
                      return const Center(
                        child: CircularProgressIndicator(),
                      );
                    }

                    final devices = devicesSnapshot.data!;

                    if (devices.isEmpty) {
                      return Center(
                        child: Text(tr(context, 'noDevices')),
                      );
                    }

                    return RefreshIndicator(
                      onRefresh: () async => _refresh(),
                      child: ListView.builder(
                        padding: const EdgeInsets.only(bottom: 90),
                        itemCount: devices.length,
                        itemBuilder: (context, index) {
                          final device = devices[index];

                          return Card(
                            margin: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            child: ListTile(
                              onTap: () => _openDeviceDetails(
                                device['id'] as int,
                              ),
                              leading: DeviceImage(
                                imagePath:
                                device['image_path'] as String?,
                                typeName: device['type_name'] as String?,
                                size: 56,
                              ),
                              title: Text(
                                '${device['type_name']} - '
                                    '${device['model']}',
                              ),
                              subtitle: Text(
                                '${device['serial_number']}\n'
                                    '${device['room_name']} • '
                                    '${statusText(context, '${device['status']}')}',
                              ),
                              isThreeLine: true,
                              trailing: PopupMenuButton<String>(
                                onSelected: (value) {
                                  if (value == 'edit') {
                                    _openDeviceForm(device: device);
                                  }

                                  if (value == 'delete') {
                                    _deleteDevice(
                                      device['id'] as int,
                                    );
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
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openDeviceForm(),
        icon: const Icon(Icons.add),
        label: Text(tr(context, 'addDevice')),
      ),
    );
  }
}