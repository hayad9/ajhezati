import 'package:flutter/material.dart';

const List<String> deviceStatuses = [
  'new',
  'clean',
  'minorDamage',
  'maintenance',
  'warehouse',
  'outOfService',
  'missing',
];

String statusText(BuildContext context, String status) {
  switch (status) {
    case 'new':
      return trStatus(context, 'جديد', 'New');
    case 'clean':
      return trStatus(context, 'يعمل نظيف', 'Working & Clean');
    case 'minorDamage':
      return trStatus(context, 'يعمل مع ضرر بسيط', 'Working (Minor damage)');
    case 'maintenance':
      return trStatus(context, 'لا يعمل ويحتاج صيانة', 'Needs maintenance');
    case 'warehouse':
      return trStatus(context, 'بالمخزن', 'In warehouse');
    case 'outOfService':
      return trStatus(context, 'خارج الخدمة', 'Out of service');
    case 'missing':
      return trStatus(context, 'مفقود', 'Missing');
    default:
      return status;
  }
}

String trStatus(
  BuildContext context,
  String arabic,
  String english,
) {
  return Localizations.localeOf(context).languageCode == 'ar'
      ? arabic
      : english;
}

String normalizeStatus(String? status) {
  if (status == 'working') return 'clean';
  if (deviceStatuses.contains(status)) return status!;
  return deviceStatuses.first;
}

Color statusColor(String status) {
  switch (normalizeStatus(status)) {
    case 'new':
      return const Color(0xFF176B5B);
    case 'clean':
      return const Color(0xFF2E7D32);
    case 'minorDamage':
      return const Color(0xFFEF6C00);
    case 'maintenance':
      return const Color(0xFFF9A825);
    case 'warehouse':
      return const Color(0xFF1565C0);
    case 'outOfService':
      return const Color(0xFFC62828);
    case 'missing':
      return const Color(0xFF6A1B9A);
    default:
      return const Color(0xFF176B5B);
  }
}

/// لون خلفية هادئ لشارة الحالة يتناسب مع الوضع اللوني الحالي.
Color statusChipBackground(String status, Brightness brightness) {
  return statusColor(status).withValues(
    alpha: brightness == Brightness.light ? 0.14 : 0.26,
  );
}

/// لون نص/أيقونة الشارة بتباين واضح في الوضعين الفاتح والداكن.
Color statusChipForeground(String status, Brightness brightness) {
  final base = statusColor(status);
  return brightness == Brightness.light
      ? Color.lerp(base, Colors.black, 0.45)!
      : Color.lerp(base, Colors.white, 0.6)!;
}

IconData statusIcon(String status) {
  switch (normalizeStatus(status)) {
    case 'new':
      return Icons.fiber_new;
    case 'clean':
      return Icons.check_circle_outline;
    case 'minorDamage':
      return Icons.report_problem_outlined;
    case 'maintenance':
      return Icons.build_outlined;
    case 'warehouse':
      return Icons.warehouse_outlined;
    case 'outOfService':
      return Icons.power_off_outlined;
    case 'missing':
      return Icons.search_off;
    default:
      return Icons.help_outline;
  }
}

IconData getDeviceTypeIcon(String? typeName) {
  final name = (typeName ?? '').toLowerCase();
  if (name.contains('لابتوب') || name.contains('laptop')) {
    return Icons.laptop;
  }
  if (name.contains('ديسكتوب') ||
      name.contains('desktop') ||
      name.contains('مكتبي') ||
      name.contains('pc')) {
    return Icons.monitor;
  }
  if (name.contains('طابعة') || name.contains('printer')) {
    return Icons.print;
  }
  if (name.contains('سكانر') ||
      name.contains('ماسح') ||
      name.contains('scanner')) {
    return Icons.scanner;
  }
  if (name.contains('شاشة') || name.contains('monitor')) {
    return Icons.desktop_mac;
  }
  if (name.contains('راوتر') ||
      name.contains('router') ||
      name.contains('switch')) {
    return Icons.router;
  }
  return Icons.devices;
}
