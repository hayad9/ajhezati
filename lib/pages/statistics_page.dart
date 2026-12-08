import 'dart:async';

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
  final FocusNode _searchFocusNode = FocusNode();
  Timer? _searchDebounce;

  String _dimension = 'all';
  int? _typeId;
  String? _status;

  List<Map<String, Object?>> _types = const [];
  StatisticsResult? _result;
  bool _loading = true;
  bool _exporting = false;
  int _requestId = 0;

  bool get _hasActiveFilters =>
      _searchController.text.trim().isNotEmpty ||
      _typeId != null ||
      _status != null ||
      _dimension != 'all';

  @override
  void initState() {
    super.initState();
    _searchFocusNode.addListener(_handleSearchFocus);
    _loadTypes();
    _load();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchFocusNode.removeListener(_handleSearchFocus);
    _searchFocusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _handleSearchFocus() {
    if (mounted) setState(() {});
  }

  void _onSearchChanged(String _) {
    setState(() {});
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () => _load());
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {});
    _load();
  }

  void _clearFilters() {
    _searchDebounce?.cancel();
    _searchController.clear();
    _searchFocusNode.unfocus();
    setState(() {
      _dimension = 'all';
      _typeId = null;
      _status = null;
    });
    _load();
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
    final scheme = theme.colorScheme;
    final isLight = theme.brightness == Brightness.light;
    final background = theme.scaffoldBackgroundColor;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isLight
              ? [
                  Color.lerp(background, Colors.white, 0.72)!,
                  Color.lerp(background, const Color(0xFF2E9E7E), 0.16)!,
                ]
              : [background, const Color(0xFF122520)],
        ),
      ),
      child: RefreshIndicator(
        onRefresh: _load,
        color: scheme.primary,
        backgroundColor: scheme.surface,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsetsDirectional.fromSTEB(16, 18, 16, 120),
          children: [
            _buildSummaryCard(context, result),
            const SizedBox(height: 18),
            _buildSearchField(context),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(flex: 6, child: _buildDimensionFilter(context)),
                const SizedBox(width: 10),
                Expanded(flex: 5, child: _buildExportButton(context)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _buildTypeFilter(context)),
                const SizedBox(width: 10),
                Expanded(child: _buildStatusFilter(context)),
              ],
            ),
            const SizedBox(height: 22),
            _buildResultsHeader(context, result),
            const SizedBox(height: 12),
            if (_loading)
              _buildLoadingState(context)
            else if (result == null || result.groups.isEmpty)
              _buildEmptyState(context)
            else
              ...result.groups.map(
                (group) => _buildGroupCard(context, group, result.total),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCard(
    BuildContext context,
    StatisticsResult? result,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isLight = theme.brightness == Brightness.light;

    final total = result?.total ?? 0;
    final statusCounts =
        result == null ? const <String, int>{} : _statusCounts(result);
    final newCount = statusCounts['new'] ?? 0;
    final minorCount = statusCounts['minorDamage'] ?? 0;

    final base = isLight
        ? scheme.primary
        : Color.lerp(scheme.primary, Colors.black, 0.45)!;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            Color.lerp(base, Colors.white, 0.16)!,
            base,
            Color.lerp(base, Colors.black, 0.30)!,
          ],
          stops: const [0, 0.55, 1],
        ),
        boxShadow: [
          BoxShadow(
            color: base.withValues(alpha: isLight ? 0.30 : 0.45),
            blurRadius: 26,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Stack(
        children: [
          PositionedDirectional(
            top: -60,
            start: -45,
            child: _softCircle(
              175,
              Colors.white.withValues(alpha: 0.07),
            ),
          ),
          PositionedDirectional(
            bottom: -80,
            end: -35,
            child: _softCircle(
              165,
              Color.lerp(base, Colors.white, 0.5)!.withValues(alpha: 0.12),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 18, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.verified_user_rounded,
                        size: 20,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        tr(context, 'totalDevices'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.92),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.insights_rounded,
                      size: 20,
                      color: Colors.white.withValues(alpha: 0.55),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  child: Text(
                    '$total',
                    key: ValueKey<int>(total),
                    style: theme.textTheme.displaySmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      height: 1.05,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _summaryPill(context, 'new', newCount),
                    _summaryPill(context, 'minorDamage', minorCount),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryPill(BuildContext context, String status, int count) {
    final theme = Theme.of(context);
    final dotColor = Color.lerp(statusColor(status), Colors.white, 0.35)!;

    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 7),
          Text(
            statusText(context, status),
            style: theme.textTheme.labelLarge?.copyWith(
              color: Colors.white.withValues(alpha: 0.95),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$count',
            style: theme.textTheme.titleSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isLight = theme.brightness == Brightness.light;
    final focused = _searchFocusNode.hasFocus;
    final hasText = _searchController.text.isNotEmpty;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: focused
              ? scheme.primary.withValues(alpha: 0.55)
              : scheme.outlineVariant.withValues(alpha: isLight ? 0.55 : 0.32),
          width: focused ? 1.6 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: focused
                ? scheme.primary.withValues(alpha: 0.16)
                : Colors.black.withValues(alpha: isLight ? 0.035 : 0.18),
            blurRadius: focused ? 20 : 14,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        focusNode: _searchFocusNode,
        onChanged: _onSearchChanged,
        textInputAction: TextInputAction.search,
        style: theme.textTheme.bodyLarge?.copyWith(
          fontWeight: FontWeight.w600,
        ),
        decoration: InputDecoration(
          hintText: tr(context, 'searchStatistics'),
          hintStyle: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant.withValues(alpha: 0.9),
          ),
          filled: false,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 16),
          prefixIcon: Icon(
            Icons.search_rounded,
            size: 23,
            color: scheme.primary,
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 48,
            minHeight: 48,
          ),
          suffixIcon: hasText
              ? IconButton(
                  onPressed: _clearSearch,
                  icon: Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: scheme.onSurfaceVariant,
                  ),
                )
              : null,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
        ),
      ),
    );
  }

  Widget _buildDimensionFilter(BuildContext context) {
    return _FilterPill<String>(
      label: tr(context, 'statistics'),
      icon: Icons.tune_rounded,
      value: _dimension,
      items: [
        DropdownMenuItem<String>(
          value: 'all',
          child: Text(tr(context, 'all')),
        ),
        DropdownMenuItem<String>(
          value: 'type',
          child: Text(tr(context, 'byType')),
        ),
        DropdownMenuItem<String>(
          value: 'model',
          child: Text(tr(context, 'byModel')),
        ),
        DropdownMenuItem<String>(
          value: 'room',
          child: Text(tr(context, 'byRoom')),
        ),
        DropdownMenuItem<String>(
          value: 'status',
          child: Text(tr(context, 'byStatus')),
        ),
      ],
      onChanged: (value) {
        if (value == null || value == _dimension) return;
        _searchDebounce?.cancel();
        setState(() => _dimension = value);
        _load();
      },
    );
  }

  Widget _buildTypeFilter(BuildContext context) {
    return _FilterPill<int?>(
      label: tr(context, 'deviceType'),
      icon: Icons.widgets_outlined,
      value: _typeId,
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
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
      onChanged: (value) {
        _searchDebounce?.cancel();
        setState(() => _typeId = value);
        _load();
      },
    );
  }

  Widget _buildStatusFilter(BuildContext context) {
    return _FilterPill<String?>(
      label: tr(context, 'status'),
      icon: Icons.monitor_heart_outlined,
      value: _status,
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
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
      onChanged: (value) {
        _searchDebounce?.cancel();
        setState(() => _status = value);
        _load();
      },
    );
  }

  Widget _buildExportButton(BuildContext context) {
    return _GradientButton(
      label: tr(context, 'exportExcel'),
      busy: _exporting,
      onPressed: _exporting ? null : _exportExcel,
    );
  }

  Widget _buildResultsHeader(
    BuildContext context,
    StatisticsResult? result,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final count = result?.total ?? 0;

    return Row(
      children: [
        Text(
          tr(context, 'results'),
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          constraints: const BoxConstraints(minWidth: 34),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: LinearGradient(
              colors: [
                Color.lerp(scheme.primary, Colors.white, 0.18)!,
                scheme.primary,
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: scheme.primary.withValues(alpha: 0.25),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Text(
            '$count',
            textAlign: TextAlign.center,
            style: theme.textTheme.labelMedium?.copyWith(
              color: scheme.onPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            height: 2,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: LinearGradient(
                begin: AlignmentDirectional.centerStart,
                end: AlignmentDirectional.centerEnd,
                colors: [
                  scheme.primary.withValues(alpha: 0.55),
                  scheme.primary.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLoadingState(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 56),
      child: Center(
        child: SizedBox.square(
          dimension: 34,
          child: CircularProgressIndicator(
            strokeWidth: 3,
            color: scheme.primary,
            backgroundColor: scheme.primary.withValues(alpha: 0.15),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isLight = theme.brightness == Brightness.light;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: scheme.outlineVariant.withValues(
            alpha: isLight ? 0.45 : 0.28,
          ),
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 76,
            height: 76,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: isLight ? 0.09 : 0.18),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.query_stats_rounded,
              size: 34,
              color: scheme.primary,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            tr(context, 'noResults'),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          if (_hasActiveFilters) ...[
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: _clearFilters,
              icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
              label: Text(tr(context, 'clearFilters')),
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
    final scheme = theme.colorScheme;
    final isLight = theme.brightness == Brightness.light;
    final color = _groupColor(group.label);
    final ratio = overall == 0 ? 0.0 : group.total / overall;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: scheme.outlineVariant.withValues(
            alpha: isLight ? 0.45 : 0.28,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isLight ? 0.04 : 0.18),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: [
                  color.withValues(alpha: isLight ? 0.18 : 0.30),
                  color.withValues(alpha: isLight ? 0.08 : 0.16),
                ],
              ),
            ),
            child: Icon(_groupIcon(group.label), size: 24, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _groupLabel(context, group.label),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${(ratio * 100).round()}%',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: color,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: ratio),
                  duration: const Duration(milliseconds: 450),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, _) {
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: value,
                        minHeight: 7,
                        backgroundColor: scheme.surfaceContainerHighest,
                        valueColor: AlwaysStoppedAnimation<Color>(color),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            constraints: const BoxConstraints(minWidth: 44),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: isLight ? 0.10 : 0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              '${group.total}',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                color: color,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _softCircle(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

/// قائمة منسدلة بتصميم حبوب (pill) تعرض التسمية والقيمة والأيقونة.
class _FilterPill<T> extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.icon,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String label;
  final IconData icon;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isLight = theme.brightness == Brightness.light;

    return Container(
      height: 64,
      padding: const EdgeInsetsDirectional.only(start: 10, end: 6),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: scheme.outlineVariant.withValues(
            alpha: isLight ? 0.55 : 0.35,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isLight ? 0.035 : 0.18),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: isLight ? 0.10 : 0.20),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, size: 18, color: scheme.primary),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  DropdownButtonHideUnderline(
                    child: DropdownButton<T>(
                      value: value,
                      isExpanded: true,
                      isDense: true,
                      alignment: AlignmentDirectional.centerStart,
                      borderRadius: BorderRadius.circular(16),
                      dropdownColor: scheme.surface,
                      icon: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: scheme.onSurfaceVariant,
                      ),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                      items: items,
                      onChanged: onChanged,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// زر متدرج اللون مع أيقونة، يُستخدم لتصدير Excel.
class _GradientButton extends StatelessWidget {
  const _GradientButton({
    required this.label,
    required this.onPressed,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final enabled = onPressed != null;
    final radius = BorderRadius.circular(18);

    return Opacity(
      opacity: enabled ? 1 : 0.6,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: [
                Color.lerp(scheme.primary, Colors.white, 0.14)!,
                scheme.primary,
                Color.lerp(scheme.primary, Colors.black, 0.24)!,
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: scheme.primary.withValues(alpha: enabled ? 0.32 : 0.14),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: InkWell(
            onTap: onPressed,
            borderRadius: radius,
            child: SizedBox(
              height: 64,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (busy)
                    SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          scheme.onPrimary,
                        ),
                      ),
                    )
                  else
                    Icon(
                      Icons.file_download_outlined,
                      size: 20,
                      color: scheme.onPrimary,
                    ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: scheme.onPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
