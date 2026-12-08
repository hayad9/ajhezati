import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/app_strings.dart';
import '../core/backup_helper.dart';
import '../core/constants.dart';
import '../core/database_helper.dart';
import '../widgets/common_widgets.dart';

class StatisticsPage extends StatefulWidget {
  const StatisticsPage({super.key});

  @override
  State<StatisticsPage> createState() => _StatisticsPageState();
}

class _StatisticsPageState extends State<StatisticsPage> {
  final TextEditingController _searchController = TextEditingController();

  String _dimension = 'all';
  int? _typeId;
  String? _status;

  List<Map<String, Object?>> _types = const [];
  StatisticsResult? _result;
  bool _loading = true;
  bool _exporting = false;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _loadTypes();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadTypes() async {
    final types = await DatabaseHelper.instance.getDeviceTypes();
    if (!mounted) return;
    setState(() => _types = types);
  }

  Future<void> _load() async {
    final requestId = ++_requestId;

    final result = await DatabaseHelper.instance.getStatistics(
      dimension: _dimension,
      search: _searchController.text,
      typeId: _typeId,
      status: _status,
    );

    if (!mounted || requestId != _requestId) return;

    setState(() {
      _result = result;
      _loading = false;
    });
  }

  Future<void> _exportExcel() async {
    final result = _result;

    if (result == null || result.devices.isEmpty) {
      showAppMessage(context, tr(context, 'exportedEmpty'));
      return;
    }

    setState(() => _exporting = true);

    try {
      final details = ExcelTable(
        name: tr(context, 'devices'),
        headers: [
          tr(context, 'deviceType'),
          tr(context, 'room'),
          tr(context, 'floor'),
          tr(context, 'assignedUser'),
          tr(context, 'model'),
          tr(context, 'serialNumber'),
          tr(context, 'status'),
          tr(context, 'specs'),
          tr(context, 'accessories'),
          tr(context, 'notes'),
        ],
        rows: result.devices
            .map(
              (device) => <Object?>[
                device['type_name'],
                device['room_name'],
                device['floor'],
                device['assigned_user'],
                device['model'],
                device['serial_number'],
                statusText(context, '${device['status']}'),
                device['specs'],
                device['accessories'],
                device['notes'],
              ],
            )
            .toList(),
      );

      final summary = ExcelTable(
        name: tr(context, 'summary'),
        headers: [tr(context, 'results'), tr(context, 'totalDevices')],
        rows: result.groups
            .map(
              (group) => <Object?>[
                _groupLabel(context, group.label),
                group.total,
              ],
            )
            .toList(),
      );

      final bytes = BackupHelper.buildWorkbook([summary, details]);
      final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
      final saved = await BackupHelper.saveBytesFile(
        bytes,
        'ajhezati_statistics_$stamp.xlsx',
      );

      if (!mounted) return;

      if (saved) {
        showAppMessage(context, tr(context, 'exported'));
      }
    } catch (error) {
      if (mounted) {
        showAppMessage(context, tr(context, 'error'));
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  String _groupLabel(BuildContext context, String label) {
    if (_dimension == 'status') {
      return statusText(context, label);
    }
    if (_dimension == 'all') {
      return tr(context, 'totalDevices');
    }
    return label;
  }

  IconData _groupIcon(String label) {
    switch (_dimension) {
      case 'type':
        return getDeviceTypeIcon(label);
      case 'model':
        return Icons.memory;
      case 'room':
        return Icons.meeting_room_outlined;
      case 'status':
        return statusIcon(label);
      default:
        return Icons.devices;
    }
  }

  Color _groupColor(String label) {
    if (_dimension == 'status') return statusColor(label);
    return Theme.of(context).colorScheme.primary;
  }

  Map<String, int> _statusCounts(StatisticsResult result) {
    final counts = <String, int>{};

    for (final device in result.devices) {
      final status = normalizeStatus('${device['status']}');
      counts[status] = (counts[status] ?? 0) + 1;
    }

    return counts;
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final theme = Theme.of(context);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          _buildSummaryCard(context, result),
          const SizedBox(height: 16),
          TextField(
            controller: _searchController,
            onChanged: (_) {
              setState(() {});
              _load();
            },
            decoration: InputDecoration(
              hintText: tr(context, 'searchStatistics'),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchController.text.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        _searchController.clear();
                        setState(() {});
                        _load();
                      },
                      icon: const Icon(Icons.clear),
                    ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _dimension,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: tr(context, 'statistics'),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                  items: [
                    DropdownMenuItem(
                      value: 'all',
                      child: Text(tr(context, 'all')),
                    ),
                    DropdownMenuItem(
                      value: 'type',
                      child: Text(tr(context, 'byType')),
                    ),
                    DropdownMenuItem(
                      value: 'model',
                      child: Text(tr(context, 'byModel')),
                    ),
                    DropdownMenuItem(
                      value: 'room',
                      child: Text(tr(context, 'byRoom')),
                    ),
                    DropdownMenuItem(
                      value: 'status',
                      child: Text(tr(context, 'byStatus')),
                    ),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() => _dimension = value);
                    _load();
                  },
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _exporting ? null : _exportExcel,
                icon: _exporting
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.file_download_outlined, size: 20),
                label: Text(tr(context, 'exportExcel')),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 52),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int?>(
                  initialValue: _typeId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: tr(context, 'deviceType'),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                  items: [
                    DropdownMenuItem<int?>(
                      value: null,
                      child: Text(tr(context, 'all')),
                    ),
                    ..._types.map(
                      (type) => DropdownMenuItem<int?>(
                        value: type['id'] as int,
                        child: Text(
                          '${type['name']}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (value) {
                    setState(() => _typeId = value);
                    _load();
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<String?>(
                  initialValue: _status,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: tr(context, 'status'),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                  items: [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text(tr(context, 'all')),
                    ),
                    ...deviceStatuses.map(
                      (status) => DropdownMenuItem<String?>(
                        value: status,
                        child: Text(
                          statusText(context, status),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (value) {
                    setState(() => _status = value);
                    _load();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Text(
                tr(context, 'results'),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${result?.total ?? 0}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (result == null || result.groups.isEmpty)
            _buildEmptyState(context)
          else
            ...result.groups.map(
              (group) => _buildGroupCard(context, group, result.total),
            ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(
    BuildContext context,
    StatisticsResult? result,
  ) {
    final theme = Theme.of(context);
    final total = result?.total ?? 0;
    final statusCounts =
        result == null ? const <String, int>{} : _statusCounts(result);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            theme.colorScheme.primary,
            Color.lerp(
                  theme.colorScheme.primary,
                  Colors.black,
                  0.35,
                ) ??
                theme.colorScheme.primary,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: theme.colorScheme.primary.withValues(alpha: 0.25),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.insights,
                color: Colors.white.withValues(alpha: 0.85),
              ),
              const SizedBox(width: 8),
              Text(
                tr(context, 'totalDevices'),
                style: theme.textTheme.titleMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '$total',
            style: theme.textTheme.displaySmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (statusCounts.isNotEmpty) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: statusCounts.entries.map((entry) {
                final color = statusColor(entry.key);
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: Color.lerp(color, Colors.white, 0.45),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${statusText(context, entry.key)} · ${entry.value}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGroupCard(
    BuildContext context,
    StatisticsGroup group,
    int overall,
  ) {
    final theme = Theme.of(context);
    final color = _groupColor(group.label);
    final ratio = overall == 0 ? 0.0 : group.total / overall;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                _groupIcon(group.label),
                color: color,
                size: 24,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _groupLabel(context, group.label),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 6,
                      backgroundColor:
                          theme.colorScheme.surfaceContainerHighest,
                      valueColor: AlwaysStoppedAnimation<Color>(color),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${group.total}',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${(ratio * 100).round()}%',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          Icon(
            Icons.insights_outlined,
            size: 56,
            color: theme.colorScheme.outline,
          ),
          const SizedBox(height: 12),
          Text(
            tr(context, 'noResults'),
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
