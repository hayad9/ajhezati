import 'dart:io';

import 'package:flutter/material.dart';
import '../core/constants.dart';

class DeviceImage extends StatelessWidget {
  const DeviceImage({
    super.key,
    required this.imagePath,
    this.typeName,
    this.size = 64,
  });

  final String? imagePath;
  final String? typeName;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasImage = imagePath != null &&
        imagePath!.isNotEmpty &&
        File(imagePath!).existsSync();

    // خلفية محايدة هادئة (بدون الأخضر المشبع) تصلح للوضعين الفاتح والداكن.
    final neutralBackground = theme.brightness == Brightness.light
        ? const Color(0xFFEDEBE7)
        : const Color(0xFF2A322E);

    Widget fallback() => Container(
          color: neutralBackground,
          alignment: Alignment.center,
          child: Icon(
            getDeviceTypeIcon(typeName),
            size: size * 0.5,
            color: scheme.onSurfaceVariant,
          ),
        );

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: neutralBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: hasImage
          ? Image.file(
              File(imagePath!),
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => fallback(),
            )
          : fallback(),
    );
  }
}
