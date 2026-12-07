import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

class ImageHelper {
  static final ImagePicker _picker = ImagePicker();

  static Future<String?> pickAndSave(ImageSource source) async {
    final selectedImage = await _picker.pickImage(
      source: source,
      imageQuality: 80,
      maxWidth: 1800,
    );

    if (selectedImage == null) return null;

    final applicationDirectory =
    await getApplicationDocumentsDirectory();

    final imageDirectory = Directory(
      path.join(applicationDirectory.path, 'device_images'),
    );

    if (!await imageDirectory.exists()) {
      await imageDirectory.create(recursive: true);
    }

    final originalExtension = path.extension(selectedImage.path);
    final extension =
    originalExtension.isEmpty ? '.jpg' : originalExtension;

    final destinationPath = path.join(
      imageDirectory.path,
      '${DateTime.now().microsecondsSinceEpoch}$extension',
    );

    final copiedImage = await File(
      selectedImage.path,
    ).copy(destinationPath);

    return copiedImage.path;
  }
}