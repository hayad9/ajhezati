import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';

/// A single sheet description used to build an Excel workbook.
class ExcelTable {
  const ExcelTable({
    required this.name,
    required this.headers,
    required this.rows,
  });

  final String name;
  final List<String> headers;
  final List<List<Object?>> rows;
}

/// Wraps the file picker so pages can save or load backups and exports.
class BackupHelper {
  BackupHelper._();

  static Future<bool> saveTextFile(
    String content,
    String fileName,
  ) async {
    final bytes = Uint8List.fromList(utf8.encode(content));
    return saveBytesFile(bytes, fileName);
  }

  static Future<bool> saveBytesFile(
    Uint8List bytes,
    String fileName,
  ) async {
    final extension = fileName.contains('.') ? fileName.split('.').last : '';

    final path = await FilePicker.saveFile(
      dialogTitle: fileName,
      fileName: fileName,
      type: extension.isEmpty ? FileType.any : FileType.custom,
      allowedExtensions: extension.isEmpty ? null : [extension],
      bytes: bytes,
    );

    return path != null;
  }

  static Future<String?> pickJsonFile() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['json'],
      withData: true,
    );

    if (result == null || result.files.isEmpty) return null;

    final file = result.files.single;
    var bytes = file.bytes;

    if (bytes == null && file.path != null) {
      final ioFile = File(file.path!);
      if (await ioFile.exists()) {
        bytes = await ioFile.readAsBytes();
      }
    }

    if (bytes == null) return null;

    return utf8.decode(bytes);
  }

  static Uint8List buildWorkbook(List<ExcelTable> tables) {
    final excel = Excel.createExcel();

    for (var index = 0; index < tables.length; index++) {
      final table = tables[index];

      if (index == 0) {
        final defaultSheet = excel.getDefaultSheet();
        if (defaultSheet != null) {
          excel.rename(defaultSheet, table.name);
        }
      }

      final sheet = excel[table.name];

      sheet.appendRow(
        table.headers
            .map<CellValue?>((header) => TextCellValue(header))
            .toList(),
      );

      for (var column = 0; column < table.headers.length; column++) {
        sheet.setColumnWidth(column, 22);
      }

      for (final row in table.rows) {
        sheet.appendRow(
          row.map<CellValue?>(_cellValue).toList(),
        );
      }
    }

    final bytes = excel.save();
    return Uint8List.fromList(bytes ?? const []);
  }

  static CellValue _cellValue(Object? value) {
    if (value == null) return TextCellValue('');
    if (value is int) return IntCellValue(value);
    if (value is double) return DoubleCellValue(value);
    return TextCellValue('$value');
  }
}
