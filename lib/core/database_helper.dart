import 'dart:convert';
import 'dart:io';

import 'package:isar_community/isar.dart';
import 'package:path_provider/path_provider.dart';

import 'constants.dart';
import 'models.dart';

/// A single row of an aggregated statistic.
class StatisticsGroup {
  const StatisticsGroup({
    required this.label,
    required this.total,
  });

  final String label;
  final int total;
}

/// Result of a statistics query: the matching devices plus their grouping.
class StatisticsResult {
  const StatisticsResult({
    required this.total,
    required this.groups,
    required this.devices,
  });

  final int total;
  final List<StatisticsGroup> groups;
  final List<Map<String, Object?>> devices;
}

/// Thrown when an item with the same name already exists.
class DuplicateEntryException implements Exception {
  const DuplicateEntryException();

  @override
  String toString() => 'duplicate';
}

class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();

  Isar? _isar;

  Future<Isar> get database async {
    if (_isar != null && _isar!.isOpen) return _isar!;

    final directory = await getApplicationDocumentsDirectory();

    _isar = await Isar.open(
      [
        RoomSchema,
        DeviceTypeSchema,
        DeviceSchema,
        InventoryRecordSchema,
      ],
      directory: directory.path,
      name: 'ajhezati',
    );

    await _seedIfEmpty();
    return _isar!;
  }

  Future<void> _seedIfEmpty() async {
    final isar = _isar!;

    final roomsCount = await isar.rooms.count();
    final typesCount = await isar.deviceTypes.count();

    if (roomsCount > 0 || typesCount > 0) return;

    final now = DateTime.now();

    await isar.writeTxn(() async {
      await isar.rooms.put(Room()
        ..name = 'الغرفة الرئيسية / Main room'
        ..floor = 'الطابق الأرضي'
        ..notes = ''
        ..createdAt = now);

      await isar.deviceTypes.putAll([
        DeviceType()
          ..name = 'لابتوب / Laptop'
          ..createdAt = now,
        DeviceType()
          ..name = 'كمبيوتر مكتبي / Desktop'
          ..createdAt = now,
        DeviceType()
          ..name = 'طابعة / Printer'
          ..createdAt = now,
      ]);
    });
  }

  // ---------------------------------------------------------------------------
  // Rooms & device types
  // ---------------------------------------------------------------------------

  Future<List<Map<String, Object?>>> getRooms() async {
    final isar = await database;
    final rooms = await isar.rooms.where().findAll();
    rooms.sort((a, b) {
      final byFloor = a.floor.compareTo(b.floor);
      if (byFloor != 0) return byFloor;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return rooms
        .map((room) => {
              'id': room.id,
              'name': room.name,
              'floor': room.floor,
              'notes': room.notes,
              'created_at': room.createdAt.toIso8601String(),
            })
        .toList();
  }

  Future<List<Map<String, Object?>>> getDeviceTypes() async {
    final isar = await database;
    final types = await isar.deviceTypes.where().findAll();
    types.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return types
        .map((type) => {
              'id': type.id,
              'name': type.name,
              'created_at': type.createdAt.toIso8601String(),
            })
        .toList();
  }

  Future<int> addNamedItem(
    String table,
    String name, {
    String floor = '',
  }) async {
    _checkTable(table);

    final isar = await database;
    final trimmed = name.trim();

    if (table == 'rooms') {
      final room = Room()
        ..name = trimmed
        ..floor = floor.trim()
        ..notes = ''
        ..createdAt = DateTime.now();
      await isar.writeTxn(() => isar.rooms.put(room));
      return room.id;
    }

    final existing = await isar.deviceTypes
        .filter()
        .nameEqualTo(trimmed, caseSensitive: false)
        .findFirst();

    if (existing != null) throw const DuplicateEntryException();

    final type = DeviceType()
      ..name = trimmed
      ..createdAt = DateTime.now();
    await isar.writeTxn(() => isar.deviceTypes.put(type));
    return type.id;
  }

  Future<void> updateNamedItem(
    String table,
    int id,
    String name, {
    String floor = '',
  }) async {
    _checkTable(table);

    final isar = await database;
    final trimmed = name.trim();

    if (table == 'rooms') {
      final room = await isar.rooms.get(id);
      if (room == null) return;
      room
        ..name = trimmed
        ..floor = floor.trim();
      await isar.writeTxn(() => isar.rooms.put(room));
      return;
    }

    final existing = await isar.deviceTypes
        .filter()
        .nameEqualTo(trimmed, caseSensitive: false)
        .findFirst();

    if (existing != null && existing.id != id) {
      throw const DuplicateEntryException();
    }

    final type = await isar.deviceTypes.get(id);
    if (type == null) return;
    type.name = trimmed;
    await isar.writeTxn(() => isar.deviceTypes.put(type));
  }

  Future<void> deleteNamedItem(String table, int id) async {
    _checkTable(table);

    final isar = await database;

    if (table == 'rooms') {
      final used = await isar.devices.filter().roomIdEqualTo(id).count();
      if (used > 0) throw const DuplicateEntryException();
      await isar.writeTxn(() => isar.rooms.delete(id));
      return;
    }

    final used = await isar.devices.filter().typeIdEqualTo(id).count();
    if (used > 0) throw const DuplicateEntryException();
    await isar.writeTxn(() => isar.deviceTypes.delete(id));
  }

  void _checkTable(String table) {
    if (table != 'rooms' && table != 'device_types') {
      throw ArgumentError('Invalid table');
    }
  }

  // ---------------------------------------------------------------------------
  // Devices
  // ---------------------------------------------------------------------------

  Future<List<Map<String, Object?>>> getDevices({
    String search = '',
    int? typeId,
    int? roomId,
    String? status,
  }) async {
    final isar = await database;

    final devices = await isar.devices.where().findAll();
    final types = await _typeNameMap(isar);
    final rooms = await _roomMap(isar);

    final query = search.trim().toLowerCase();

    final filtered = devices.where((device) {
      if (typeId != null && device.typeId != typeId) return false;
      if (roomId != null && device.roomId != roomId) return false;
      if (status != null && status.isNotEmpty && device.status != status) {
        return false;
      }
      if (query.isNotEmpty) {
        final room = rooms[device.roomId];
        final haystack = [
          device.model,
          device.serialNumber,
          device.assignedUser,
          device.specs,
          device.accessories,
          device.notes,
          types[device.typeId] ?? '',
          room?.name ?? '',
          room?.floor ?? '',
        ].join(' ').toLowerCase();
        if (!haystack.contains(query)) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    return filtered
        .map((device) => _deviceMap(device, types: types, rooms: rooms))
        .toList();
  }

  /// Aggregates the devices matching [search], [typeId], [roomId] and [status]
  /// by [dimension] (`all`, `type`, `model`, `room` or `status`).
  Future<StatisticsResult> getStatistics({
    String dimension = 'all',
    String search = '',
    int? typeId,
    int? roomId,
    String? status,
  }) async {
    final devices = await getDevices(
      search: search,
      typeId: typeId,
      roomId: roomId,
      status: status,
    );

    if (dimension == 'all') {
      return StatisticsResult(
        total: devices.length,
        groups: [
          StatisticsGroup(label: 'all', total: devices.length),
        ],
        devices: devices,
      );
    }

    String labelOf(Map<String, Object?> device) {
      switch (dimension) {
        case 'type':
          final name = _text(device['type_name']).trim();
          return name.isEmpty ? '-' : name;
        case 'model':
          final name = _text(device['model']).trim();
          return name.isEmpty ? '-' : name;
        case 'room':
          final name = _text(device['room_name']).trim();
          return name.isEmpty ? '-' : name;
        case 'status':
          return normalizeStatus(_text(device['status']));
        default:
          return 'all';
      }
    }

    final counts = <String, int>{};
    for (final device in devices) {
      final label = labelOf(device);
      counts[label] = (counts[label] ?? 0) + 1;
    }

    final groups = counts.entries
        .map((entry) => StatisticsGroup(
              label: entry.key,
              total: entry.value,
            ))
        .toList()
      ..sort((a, b) {
        final byTotal = b.total.compareTo(a.total);
        if (byTotal != 0) return byTotal;
        return a.label.toLowerCase().compareTo(b.label.toLowerCase());
      });

    return StatisticsResult(
      total: devices.length,
      groups: groups,
      devices: devices,
    );
  }

  Future<Map<String, Object?>?> getDevice(int id) async {
    final isar = await database;
    final device = await isar.devices.get(id);
    if (device == null) return null;

    final types = await _typeNameMap(isar);
    final rooms = await _roomMap(isar);

    return _deviceMap(device, types: types, rooms: rooms);
  }

  Future<int> saveDevice(
    Map<String, Object?> values, {
    int? id,
  }) async {
    final isar = await database;
    final now = DateTime.now();

    final device = Device()
      ..typeId = (values['type_id'] as int?) ?? 0
      ..roomId = (values['room_id'] as int?) ?? 0
      ..model = _text(values['model'])
      ..serialNumber = _text(values['serial_number'])
      ..assignedUser = _text(values['assigned_user'])
      ..status = normalizeStatus(_text(values['status']))
      ..specs = _text(values['specs'])
      ..accessories = _text(values['accessories'])
      ..notes = _text(values['notes'])
      ..imagePath = _nullableText(values['image_path'])
      ..createdAt = now
      ..updatedAt = now;

    if (id == null) {
      device.id = Isar.autoIncrement;
    } else {
      device.id = id;
      final existing = await isar.devices.get(id);
      device.createdAt = existing?.createdAt ?? now;
    }

    await isar.writeTxn(() => isar.devices.put(device));
    return device.id;
  }

  Future<void> deleteDevice(int id) async {
    final isar = await database;

    final device = await isar.devices.get(id);
    final records =
        await isar.inventoryRecords.filter().deviceIdEqualTo(id).findAll();

    final imagePaths = <String>[
      if (device?.imagePath != null) device!.imagePath!,
      ...records.map((record) => record.imagePath).whereType<String>(),
    ];

    await isar.writeTxn(() async {
      await isar.inventoryRecords.filter().deviceIdEqualTo(id).deleteAll();
      await isar.devices.delete(id);
    });

    for (final imagePath in imagePaths.toSet()) {
      await _deleteImage(imagePath);
    }
  }

  // ---------------------------------------------------------------------------
  // Inventory records
  // ---------------------------------------------------------------------------

  Future<List<Map<String, Object?>>> getInventoryRecords(int deviceId) async {
    final isar = await database;

    final records = await isar.inventoryRecords
        .filter()
        .deviceIdEqualTo(deviceId)
        .findAll();

    records.sort((a, b) {
      final byDate = b.inventoryDate.compareTo(a.inventoryDate);
      if (byDate != 0) return byDate;
      return b.id.compareTo(a.id);
    });

    final types = await _typeNameMap(isar);
    final rooms = await _roomMap(isar);

    return records.map((record) {
      final room = rooms[record.roomId];
      return {
        'id': record.id,
        'device_id': record.deviceId,
        'inventory_date': record.inventoryDate.toIso8601String(),
        'room_id': record.roomId,
        'type_id': record.typeId,
        'model': record.model,
        'serial_number': record.serialNumber,
        'assigned_user': record.assignedUser,
        'status': record.status,
        'specs': record.specs,
        'accessories': record.accessories,
        'notes': record.notes,
        'image_path': record.imagePath,
        'created_at': record.createdAt.toIso8601String(),
        'type_name': types[record.typeId] ?? '',
        'room_name': room == null ? '' : _roomLabel(room),
      };
    }).toList();
  }

  Future<int> addInventoryRecord(Map<String, Object?> values) async {
    final isar = await database;
    final now = DateTime.now();
    final deviceId = (values['device_id'] as int?) ?? 0;
    final recordImage = _nullableText(values['image_path']);

    final record = InventoryRecord()
      ..deviceId = deviceId
      ..inventoryDate = _parseDate(values['inventory_date']) ?? now
      ..roomId = (values['room_id'] as int?) ?? 0
      ..typeId = (values['type_id'] as int?) ?? 0
      ..model = _text(values['model'])
      ..serialNumber = _text(values['serial_number'])
      ..assignedUser = _text(values['assigned_user'])
      ..status = normalizeStatus(_text(values['status']))
      ..specs = _text(values['specs'])
      ..accessories = _text(values['accessories'])
      ..notes = _text(values['notes'])
      ..imagePath = recordImage
      ..createdAt = now;

    await isar.writeTxn(() async {
      await isar.inventoryRecords.put(record);

      final device = await isar.devices.get(deviceId);
      if (device != null) {
        device
          ..typeId = values['type_id'] as int? ?? device.typeId
          ..roomId = values['room_id'] as int? ?? device.roomId
          ..model = _text(values['model'])
          ..serialNumber = _text(values['serial_number'])
          ..assignedUser = _text(values['assigned_user'])
          ..status = normalizeStatus(_text(values['status']))
          ..specs = _text(values['specs'])
          ..accessories = _text(values['accessories'])
          ..notes = _text(values['notes'])
          ..updatedAt = now;

        if (recordImage != null && recordImage.isNotEmpty) {
          device.imagePath = recordImage;
        }

        await isar.devices.put(device);
      }
    });

    return record.id;
  }

  Future<void> deleteInventoryRecord(int id) async {
    final isar = await database;

    final record = await isar.inventoryRecords.get(id);
    if (record == null) return;

    await isar.writeTxn(() => isar.inventoryRecords.delete(id));

    final imagePath = record.imagePath;
    if (imagePath == null || imagePath.isEmpty) return;

    final usedByDevice =
        await isar.devices.filter().imagePathEqualTo(imagePath).count();
    final usedByRecord = await isar.inventoryRecords
        .filter()
        .imagePathEqualTo(imagePath)
        .count();

    if (usedByDevice == 0 && usedByRecord == 0) {
      await _deleteImage(imagePath);
    }
  }

  // ---------------------------------------------------------------------------
  // Backup: export / import
  // ---------------------------------------------------------------------------

  Future<String> exportToJson() async {
    final isar = await database;

    final rooms = await isar.rooms.where().findAll();
    final types = await isar.deviceTypes.where().findAll();
    final devices = await isar.devices.where().findAll();
    final records = await isar.inventoryRecords.where().findAll();

    final data = <String, dynamic>{
      'app': 'ajhezati',
      'version': 1,
      'exported_at': DateTime.now().toIso8601String(),
      'rooms': rooms
          .map((room) => {
                'id': room.id,
                'name': room.name,
                'floor': room.floor,
                'notes': room.notes,
                'created_at': room.createdAt.toIso8601String(),
              })
          .toList(),
      'device_types': types
          .map((type) => {
                'id': type.id,
                'name': type.name,
                'created_at': type.createdAt.toIso8601String(),
              })
          .toList(),
      'devices': devices
          .map((device) => {
                'id': device.id,
                'type_id': device.typeId,
                'room_id': device.roomId,
                'model': device.model,
                'serial_number': device.serialNumber,
                'assigned_user': device.assignedUser,
                'status': device.status,
                'specs': device.specs,
                'accessories': device.accessories,
                'notes': device.notes,
                'image_path': device.imagePath,
                'created_at': device.createdAt.toIso8601String(),
                'updated_at': device.updatedAt.toIso8601String(),
              })
          .toList(),
      'inventory_records': records
          .map((record) => {
                'id': record.id,
                'device_id': record.deviceId,
                'inventory_date': record.inventoryDate.toIso8601String(),
                'room_id': record.roomId,
                'type_id': record.typeId,
                'model': record.model,
                'serial_number': record.serialNumber,
                'assigned_user': record.assignedUser,
                'status': record.status,
                'specs': record.specs,
                'accessories': record.accessories,
                'notes': record.notes,
                'image_path': record.imagePath,
                'created_at': record.createdAt.toIso8601String(),
              })
          .toList(),
    };

    return const JsonEncoder.withIndent('  ').convert(data);
  }

  Future<void> importFromJson(String content) async {
    final decoded = jsonDecode(content);
    if (decoded is! Map) {
      throw const FormatException('Invalid backup file');
    }

    final map = decoded.cast<String, dynamic>();

    final roomsJson = _asList(map['rooms']);
    final typesJson = _asList(map['device_types']);
    final devicesJson = _asList(map['devices']);
    final recordsJson = _asList(map['inventory_records']);

    final isar = await database;

    final rooms = roomsJson.map((json) {
      final object = Room()
        ..id = _asId(json['id'])
        ..name = _text(json['name'])
        ..floor = _text(json['floor'])
        ..notes = _text(json['notes'])
        ..createdAt = _parseDate(json['created_at']) ?? DateTime.now();
      return object;
    }).toList();

    final types = typesJson.map((json) {
      final object = DeviceType()
        ..id = _asId(json['id'])
        ..name = _text(json['name'])
        ..createdAt = _parseDate(json['created_at']) ?? DateTime.now();
      return object;
    }).toList();

    final devices = devicesJson.map((json) {
      final object = Device()
        ..id = _asId(json['id'])
        ..typeId = _asInt(json['type_id'])
        ..roomId = _asInt(json['room_id'])
        ..model = _text(json['model'])
        ..serialNumber = _text(json['serial_number'])
        ..assignedUser = _text(json['assigned_user'])
        ..status = normalizeStatus(_text(json['status']))
        ..specs = _text(json['specs'])
        ..accessories = _text(json['accessories'])
        ..notes = _text(json['notes'])
        ..imagePath = _nullableText(json['image_path'])
        ..createdAt = _parseDate(json['created_at']) ?? DateTime.now()
        ..updatedAt = _parseDate(json['updated_at']) ?? DateTime.now();
      return object;
    }).toList();

    final records = recordsJson.map((json) {
      final object = InventoryRecord()
        ..id = _asId(json['id'])
        ..deviceId = _asInt(json['device_id'])
        ..inventoryDate = _parseDate(json['inventory_date']) ?? DateTime.now()
        ..roomId = _asInt(json['room_id'])
        ..typeId = _asInt(json['type_id'])
        ..model = _text(json['model'])
        ..serialNumber = _text(json['serial_number'])
        ..assignedUser = _text(json['assigned_user'])
        ..status = normalizeStatus(_text(json['status']))
        ..specs = _text(json['specs'])
        ..accessories = _text(json['accessories'])
        ..notes = _text(json['notes'])
        ..imagePath = _nullableText(json['image_path'])
        ..createdAt = _parseDate(json['created_at']) ?? DateTime.now();
      return object;
    }).toList();

    await isar.writeTxn(() async {
      await isar.inventoryRecords.clear();
      await isar.devices.clear();
      await isar.deviceTypes.clear();
      await isar.rooms.clear();

      if (rooms.isNotEmpty) await isar.rooms.putAll(rooms);
      if (types.isNotEmpty) await isar.deviceTypes.putAll(types);
      if (devices.isNotEmpty) await isar.devices.putAll(devices);
      if (records.isNotEmpty) await isar.inventoryRecords.putAll(records);
    });
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  Future<Map<int, String>> _typeNameMap(Isar isar) async {
    final types = await isar.deviceTypes.where().findAll();
    return {for (final type in types) type.id: type.name};
  }

  Future<Map<int, Room>> _roomMap(Isar isar) async {
    final rooms = await isar.rooms.where().findAll();
    return {for (final room in rooms) room.id: room};
  }

  Map<String, Object?> _deviceMap(
    Device device, {
    required Map<int, String> types,
    required Map<int, Room> rooms,
  }) {
    final room = rooms[device.roomId];
    return {
      'id': device.id,
      'type_id': device.typeId,
      'room_id': device.roomId,
      'model': device.model,
      'serial_number': device.serialNumber,
      'assigned_user': device.assignedUser,
      'status': device.status,
      'specs': device.specs,
      'accessories': device.accessories,
      'notes': device.notes,
      'image_path': device.imagePath,
      'created_at': device.createdAt.toIso8601String(),
      'updated_at': device.updatedAt.toIso8601String(),
      'type_name': types[device.typeId] ?? '',
      'room_name': room == null ? '' : _roomLabel(room),
    };
  }

  String _roomLabel(Room room) =>
      room.floor.isNotEmpty ? '${room.floor} - ${room.name}' : room.name;

  String _text(Object? value) => value == null ? '' : '$value';

  String? _nullableText(Object? value) {
    final text = _text(value);
    return text.isEmpty ? null : text;
  }

  int _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse('$value') ?? 0;
  }

  Id _asId(Object? value) {
    final id = _asInt(value);
    return id == 0 ? Isar.autoIncrement : id;
  }

  DateTime? _parseDate(Object? value) {
    if (value is DateTime) return value;
    if (value == null) return null;
    return DateTime.tryParse('$value');
  }

  List<Map<String, dynamic>> _asList(Object? value) {
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((item) => item.cast<String, dynamic>())
        .toList();
  }

  Future<void> _deleteImage(String? imagePath) async {
    if (imagePath == null || imagePath.isEmpty) return;

    final imageFile = File(imagePath);
    if (await imageFile.exists()) {
      await imageFile.delete();
    }
  }
}
