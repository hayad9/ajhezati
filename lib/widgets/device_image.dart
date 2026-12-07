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
    final hasImage = imagePath != null &&
        imagePath!.isNotEmpty &&
        File(imagePath!).existsSync();

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: size,
        height: size,
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: hasImage
            ? Image.file(
          File(imagePath!),
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) {
            return Icon(getDeviceTypeIcon(typeName));
          },
        )
            : Icon(getDeviceTypeIcon(typeName)),
      ),
    );
  }
}
