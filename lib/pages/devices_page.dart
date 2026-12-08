import 'dart:async';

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
  final TextEditingController _searchController = TextEditingController();

  // تأخير تنفيذ البحث حتى يتوقف المستخدم عن الكتابة، لتقليل استعلامات قاعدة البيانات.
  Timer? _searchDebounce;

  int? _selectedTypeId;
  int? _selectedRoomId;
  String? _selectedStatus;

  bool get _hasActiveFilters =>
      _selectedTypeId != null ||
      _selectedRoomId != null ||
      _selectedStatus != null;

  int get _activeFiltersCount =>
      (_selectedTypeId != null ? 1 : 0) +
      (_selectedRoomId != null ? 1 : 0) +
      (_selectedStatus != null ? 1 : 0);

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _onSearchChanged(String _) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), _refresh);
  }

  void _clearFilters() {
    setState(() {
      _selectedTypeId = null;
      _selectedRoomId = null;
      _selectedStatus = null;
    });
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
              _buildSearchBar(context),
              _buildFilters(context, types, rooms),
              Expanded(child: _buildList(context)),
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

  // ---------------------------------------------------------------------------
  // Search bar
  // ---------------------------------------------------------------------------

  Widget _buildSearchBar(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
            BoxShadow(
              color: scheme.shadow.withValues(alpha: 0.08),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: TextField(
          controller: _searchController,
          onChanged: _onSearchChanged,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: tr(context, 'search'),
            prefixIcon: Icon(Icons.search, color: scheme.onSurfaceVariant),
            suffixIcon: _searchController.text.isEmpty
                ? null
                : IconButton(
                    tooltip: tr(context, 'clearFilters'),
                    onPressed: () {
                      _searchDebounce?.cancel();
                      _searchController.clear();
                      _refresh();
                    },
                    icon: const Icon(Icons.close),
                  ),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(999),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(999),
              borderSide: BorderSide(
                color: scheme.outlineVariant.withValues(alpha: 0.6),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(999),
              borderSide: BorderSide(color: scheme.primary, width: 1.6),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Filters
  // ---------------------------------------------------------------------------

  Widget _buildFilters(
    BuildContext context,
    List<Map<String, Object?>> types,
    List<Map<String, Object?>> rooms,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final title = _hasActiveFilters
        ? '${tr(context, 'filters')} ($_activeFiltersCount)'
        : tr(context, 'filters');

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Theme(
          data: theme.copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            shape: const Border(),
            collapsedShape: const Border(),
            tilePadding: const EdgeInsets.symmetric(horizontal: 14),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.tune, size: 20, color: scheme.primary),
            ),
            title: Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            children: [
              DropdownButtonFormField<int?>(
                initialValue: _selectedTypeId,
                decoration: InputDecoration(
                  labelText: tr(context, 'deviceType'),
                  prefixIcon: const Icon(Icons.category_outlined),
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
                initialValue: _selectedRoomId,
                decoration: InputDecoration(
                  labelText: tr(context, 'room'),
                  prefixIcon: const Icon(Icons.meeting_room_outlined),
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
                initialValue: _selectedStatus,
                decoration: InputDecoration(
                  labelText: tr(context, 'status'),
                  prefixIcon: const Icon(Icons.flag_outlined),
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
              if (_hasActiveFilters) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: _clearFilters,
                    icon: const Icon(Icons.restart_alt),
                    label: Text(tr(context, 'clearFilters')),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Device list
  // ---------------------------------------------------------------------------

  Widget _buildList(BuildContext context) {
    return FutureBuilder<List<Map<String, Object?>>>(
      future: DatabaseHelper.instance.getDevices(
        search: _searchController.text,
        typeId: _selectedTypeId,
        roomId: _selectedRoomId,
        status: _selectedStatus,
      ),
      builder: (context, devicesSnapshot) {
        if (!devicesSnapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final devices = devicesSnapshot.data!;

        if (devices.isEmpty) {
          return _buildEmptyState(context);
        }

        return RefreshIndicator(
          onRefresh: () async => _refresh(),
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
            itemCount: devices.length,
            itemBuilder: (context, index) {
              final device = devices[index];

              return _DeviceCard(
                device: device,
                onTap: () => _openDeviceDetails(device['id'] as int),
                onEdit: () => _openDeviceForm(device: device),
                onDelete: () => _deleteDevice(device['id'] as int),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.devices_other,
              size: 56,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
            ),
            const SizedBox(height: 12),
            Text(
              tr(context, 'noDevices'),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// بطاقة جهاز واحدة بتصميم موحّد: الصورة، الاسم، النوع، الموقع، الحالة والخيارات.
class _DeviceCard extends StatelessWidget {
  const _DeviceCard({
    required this.device,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  final Map<String, Object?> device;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final model = '${device['model'] ?? ''}'.trim();
    final typeName = '${device['type_name'] ?? ''}'.trim();
    final roomName = '${device['room_name'] ?? ''}'.trim();
    final serial = '${device['serial_number'] ?? ''}'.trim();
    final status = '${device['status'] ?? ''}';
    final imagePath = device['image_path'] as String?;

    final title =
        model.isNotEmpty ? model : (typeName.isNotEmpty ? typeName : '—');

    final metaParts = <String>[
      if (roomName.isNotEmpty) roomName,
      if (serial.isNotEmpty) serial,
    ];
    final meta = metaParts.isEmpty ? '—' : metaParts.join(' • ');

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 6, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DeviceImage(
                imagePath: imagePath,
                typeName: typeName,
                size: 52,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // السطر الأول: اسم الجهاز وشارة الحالة على نفس المستوى.
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurface,
                              height: 1.2,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (status.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          StatusChip(
                            status: status,
                            compact: true,
                            showIcon: true,
                          ),
                        ],
                      ],
                    ),
                    // السطر الثاني: نوع الجهاز أسفل الاسم مباشرة.
                    if (typeName.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Text(
                          typeName,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w600,
                            height: 1.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    const SizedBox(height: 6),
                    // السطر الثالث: الموقع.
                    Row(
                      children: [
                        Icon(
                          Icons.place_outlined,
                          size: 14,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            meta,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              height: 1.2,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: '',
                iconSize: 20,
                onSelected: (value) {
                  if (value == 'edit') onEdit();
                  if (value == 'delete') onDelete();
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        const Icon(Icons.edit_outlined, size: 18),
                        const SizedBox(width: 10),
                        Text(tr(context, 'edit')),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(
                          Icons.delete_outline,
                          size: 18,
                          color: scheme.error,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          tr(context, 'delete'),
                          style: TextStyle(color: scheme.error),
                        ),
                      ],
                    ),
                  ),
                ],
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    Icons.more_vert,
                    size: 20,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
