import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/constants.dart';
import '../core/database_helper.dart';
import '../widgets/common_widgets.dart';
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

  /// مفتاح الترتيب الحالي: default / nameAsc / nameDesc / type
  String _selectedSort = 'default';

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

  // ---------------------------------------------------------------------------
  // Sorting
  // ---------------------------------------------------------------------------

  String _sortLabel(BuildContext context, String key) {
    switch (key) {
      case 'nameAsc':
        return tr(context, 'sortNameAsc');
      case 'nameDesc':
        return tr(context, 'sortNameDesc');
      case 'type':
        return tr(context, 'sortType');
      default:
        return tr(context, 'sortDefault');
    }
  }

  String _deviceSortTitle(Map<String, Object?> device) {
    final model = '${device['model'] ?? ''}'.trim();
    if (model.isNotEmpty) return model;
    return '${device['type_name'] ?? ''}'.trim();
  }

  /// الترتيب يتم على القائمة المعادة من قاعدة البيانات دون تعديل الاستعلام.
  List<Map<String, Object?>> _applySort(List<Map<String, Object?>> devices) {
    if (_selectedSort == 'default') return devices;

    final sorted = List<Map<String, Object?>>.of(devices);
    sorted.sort((a, b) {
      switch (_selectedSort) {
        case 'type':
          final byType = '${a['type_name'] ?? ''}'
              .trim()
              .compareTo('${b['type_name'] ?? ''}'.trim());
          if (byType != 0) return byType;
          return _deviceSortTitle(a).compareTo(_deviceSortTitle(b));
        case 'nameDesc':
          return _deviceSortTitle(b).compareTo(_deviceSortTitle(a));
        case 'nameAsc':
        default:
          return _deviceSortTitle(a).compareTo(_deviceSortTitle(b));
      }
    });
    return sorted;
  }

  // ---------------------------------------------------------------------------
  // Navigation / actions
  // ---------------------------------------------------------------------------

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
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topCenter,
            end: AlignmentDirectional.bottomCenter,
            colors: [
              Color.alphaBlend(
                theme.colorScheme.primary.withValues(alpha: 0.06),
                theme.scaffoldBackgroundColor,
              ),
              theme.scaffoldBackgroundColor,
            ],
            stops: const [0, 0.42],
          ),
        ),
        child: FutureBuilder<List<List<Map<String, Object?>>>>(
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
      ),
      floatingActionButton: _AddDeviceButton(
        onPressed: () => _openDeviceForm(),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Search bar
  // ---------------------------------------------------------------------------

  Widget _buildSearchBar(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isLight = theme.brightness == Brightness.light;

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
            BoxShadow(
              color: scheme.shadow.withValues(alpha: isLight ? 0.07 : 0.3),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: TextField(
          controller: _searchController,
          onChanged: _onSearchChanged,
          textInputAction: TextInputAction.search,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            hintText: tr(context, 'search'),
            hintStyle: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant.withValues(alpha: 0.85),
            ),
            prefixIcon: Icon(Icons.search_rounded, color: scheme.primary),
            suffixIcon: _searchController.text.isEmpty
                ? null
                : IconButton(
                    tooltip: tr(context, 'clearFilters'),
                    onPressed: () {
                      _searchDebounce?.cancel();
                      _searchController.clear();
                      _refresh();
                    },
                    icon: Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
            filled: true,
            fillColor: isLight ? Colors.white : scheme.surface,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 16),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(999),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(999),
              borderSide: BorderSide(
                color: scheme.outlineVariant.withValues(
                  alpha: isLight ? 0.55 : 0.25,
                ),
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
  // Filters + sort
  // ---------------------------------------------------------------------------

  Widget _buildFilters(
    BuildContext context,
    List<Map<String, Object?>> types,
    List<Map<String, Object?>> rooms,
  ) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 6),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: _SortPill(
                value: _selectedSort,
                label:
                    '${tr(context, 'sortBy')}: ${_sortLabel(context, _selectedSort)}',
                onSelected: (value) {
                  setState(() => _selectedSort = value);
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: _FilterPill(
                label: tr(context, 'filters'),
                count: _activeFiltersCount,
                onTap: () => _openFiltersSheet(types, rooms),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openFiltersSheet(
    List<Map<String, Object?>> types,
    List<Map<String, Object?>> rooms,
  ) async {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            void update(VoidCallback change) {
              if (!mounted) return;
              setState(change);
              setSheetState(() {});
            }

            return Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                16,
                0,
                16,
                16 + MediaQuery.paddingOf(context).bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.tune_rounded, size: 20, color: scheme.primary),
                      const SizedBox(width: 8),
                      Text(
                        tr(context, 'filters'),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<int?>(
                    key: ValueKey<String>('filter-type-$_selectedTypeId'),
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
                      update(() => _selectedTypeId = value);
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int?>(
                    key: ValueKey<String>('filter-room-$_selectedRoomId'),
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
                      update(() => _selectedRoomId = value);
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    key: ValueKey<String>('filter-status-$_selectedStatus'),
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
                      update(() => _selectedStatus = value);
                    },
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      if (_hasActiveFilters)
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              update(_clearFilters);
                            },
                            icon:
                                const Icon(Icons.restart_alt_rounded, size: 18),
                            label: Text(tr(context, 'clearFilters')),
                          ),
                        ),
                      if (_hasActiveFilters) const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          child: Text(tr(context, 'done')),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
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

        final devices = _applySort(devicesSnapshot.data!);

        if (devices.isEmpty) {
          return _buildEmptyState(context);
        }

        return RefreshIndicator(
          onRefresh: () async => _refresh(),
          child: ListView.builder(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 16, 132),
            physics: const AlwaysScrollableScrollPhysics(),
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
    final scheme = theme.colorScheme;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(32, 48, 32, 32),
      children: [
        Center(
          child: Container(
            width: 92,
            height: 92,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.devices_other_rounded,
              size: 42,
              color: scheme.primary.withValues(alpha: 0.85),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          tr(context, 'noDevices'),
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium?.copyWith(
            color: scheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (_hasActiveFilters) ...[
          const SizedBox(height: 8),
          Center(
            child: TextButton.icon(
              onPressed: _clearFilters,
              icon: const Icon(Icons.restart_alt_rounded, size: 18),
              label: Text(tr(context, 'clearFilters')),
            ),
          ),
        ],
      ],
    );
  }
}

/// شارة التصفية: تفتح لوحة الفلاتر السفلية.
class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.count,
    required this.onTap,
  });

  final String label;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final radius = BorderRadius.circular(18);
    final isActive = count > 0;

    return SizedBox(
      height: 50,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.primary.withValues(alpha: isActive ? 0.14 : 0.08),
          borderRadius: radius,
          border: Border.all(
            color: scheme.primary.withValues(alpha: isActive ? 0.4 : 0.16),
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(10, 0, 10, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.tune_rounded, size: 18, color: scheme.primary),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (isActive) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '$count',
                        style: TextStyle(
                          color: scheme.onPrimary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// شارة الترتيب: قائمة منسدلة لاختيار ترتيب الأجهزة.
class _SortPill extends StatelessWidget {
  const _SortPill({
    required this.value,
    required this.label,
    required this.onSelected,
  });

  final String value;
  final String label;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isLight = theme.brightness == Brightness.light;

    return SizedBox(
      height: 50,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: isLight ? Colors.white : scheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: scheme.outlineVariant.withValues(
              alpha: isLight ? 0.55 : 0.25,
            ),
          ),
          boxShadow: [
            BoxShadow(
              color: scheme.shadow.withValues(alpha: isLight ? 0.05 : 0.24),
              blurRadius: 12,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: PopupMenuButton<String>(
          tooltip: tr(context, 'sortBy'),
          initialValue: value,
          onSelected: onSelected,
          color: scheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          itemBuilder: (_) => [
            for (final key in const ['default', 'nameAsc', 'nameDesc', 'type'])
              PopupMenuItem<String>(
                value: key,
                child: Row(
                  children: [
                    Icon(
                      key == value
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      size: 18,
                      color: key == value
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        _sortText(context, key),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight:
                              key == value ? FontWeight.w800 : FontWeight.w500,
                          color:
                              key == value ? scheme.primary : scheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(10, 0, 6, 0),
            child: Row(
              children: [
                Icon(Icons.swap_vert_rounded, size: 18, color: scheme.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _sortText(BuildContext context, String key) {
    switch (key) {
      case 'nameAsc':
        return tr(context, 'sortNameAsc');
      case 'nameDesc':
        return tr(context, 'sortNameDesc');
      case 'type':
        return tr(context, 'sortType');
      default:
        return tr(context, 'sortDefault');
    }
  }
}

/// زر «إضافة جهاز» العائم بتدرج أخضر وظل ملوّن.
class _AddDeviceButton extends StatelessWidget {
  const _AddDeviceButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final radius = BorderRadius.circular(999);

    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            Color.lerp(scheme.primary, Colors.white, 0.12)!,
            scheme.primary,
            Color.lerp(scheme.primary, Colors.black, 0.2)!,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: 0.36),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onPressed,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(18, 14, 16, 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add_rounded, size: 22, color: scheme.onPrimary),
                const SizedBox(width: 8),
                Text(
                  tr(context, 'addDevice'),
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: scheme.onPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// شارة «جديد» المزدوجة (جديد + NEW).
class _NewBadge extends StatelessWidget {
  const _NewBadge();

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final foreground = statusChipForeground('new', brightness);
    final background = statusChipBackground('new', brightness);

    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(8, 2, 3, 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: foreground.withValues(alpha: 0.24)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            trStatus(context, 'جديد', 'New'),
            style: TextStyle(
              color: foreground,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 5),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            decoration: BoxDecoration(
              color: foreground.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              'NEW',
              style: TextStyle(
                color: foreground,
                fontSize: 8.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// مربع أيقونة نوع الجهاز (Vector فقط، دون أي صور).
class _TypeIconBox extends StatelessWidget {
  const _TypeIconBox({required this.typeName});

  final String? typeName;

  static const double _size = 54;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = scheme.primary;

    return Container(
      width: _size,
      height: _size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: base.withValues(alpha: 0.16)),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            base.withValues(alpha: 0.16),
            base.withValues(alpha: 0.06),
          ],
        ),
      ),
      child: Icon(
        getDeviceTypeIcon(typeName),
        size: _size * 0.48,
        color: Color.lerp(base, Colors.black, 0.12),
      ),
    );
  }
}

/// بطاقة جهاز: أيقونة النوع + الاسم والنوع والموقع والشارات + قائمة الخيارات.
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
    final isLight = theme.brightness == Brightness.light;

    final model = '${device['model'] ?? ''}'.trim();
    final typeName = '${device['type_name'] ?? ''}'.trim();
    final roomName = '${device['room_name'] ?? ''}'.trim();
    final serial = '${device['serial_number'] ?? ''}'.trim();
    final rawStatus = '${device['status'] ?? ''}'.trim();
    final status = rawStatus.isEmpty ? '' : normalizeStatus(rawStatus);

    final title =
        model.isNotEmpty ? model : (typeName.isNotEmpty ? typeName : '—');

    final metaParts = <String>[
      if (roomName.isNotEmpty) roomName,
      if (serial.isNotEmpty) serial,
    ];
    final meta = metaParts.isEmpty ? '—' : metaParts.join(' • ');

    final radius = BorderRadius.circular(22);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isLight ? Colors.white : scheme.surface,
        borderRadius: radius,
        border: Border.all(
          color: scheme.outlineVariant.withValues(
            alpha: isLight ? 0.5 : 0.22,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isLight ? 0.06 : 0.32),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 4, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // الجهة اليمنى: أيقونة نوع الجهاز.
                _TypeIconBox(typeName: typeName),
                const SizedBox(width: 12),
                // المنتصف: النصوص والشارات.
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: scheme.onSurface,
                              height: 1.25,
                            ),
                          ),
                          if (status == 'new')
                            const _NewBadge()
                          else if (status.isNotEmpty && status != 'clean')
                            StatusChip(
                              status: status,
                              compact: true,
                              showIcon: true,
                            ),
                        ],
                      ),
                      if (typeName.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          typeName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                            height: 1.3,
                          ),
                        ),
                      ],
                      const SizedBox(height: 7),
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 14,
                            color: scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              meta,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontSize: 12,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // الجهة اليسرى: قائمة الخيارات.
                PopupMenuButton<String>(
                  tooltip: '',
                  iconSize: 20,
                  padding: EdgeInsets.zero,
                  splashRadius: 20,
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
                  child: SizedBox(
                    width: 40,
                    height: 40,
                    child: Icon(
                      Icons.more_vert_rounded,
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
