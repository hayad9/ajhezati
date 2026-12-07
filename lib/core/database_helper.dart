import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();

  Database? _database;

  Future<Database> get database async {
    _database ??= await _openDatabase();
    return _database!;
  }

  Future<Database> _openDatabase() async {
    final databaseDirectory = await getDatabasesPath();
    final databasePath = path.join(databaseDirectory, 'ajhezati.db');

    return openDatabase(
      databasePath,
      version: 4,
      onConfigure: (database) async {
        await database.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _createDatabase,
      onUpgrade: (database, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          try {
            await database.execute('ALTER TABLE rooms ADD COLUMN floor TEXT NOT NULL DEFAULT ""');
          } catch (_) {}
        }
        if (oldVersion < 3) {
          try {
            await database.execute('ALTER TABLE devices ADD COLUMN specs TEXT NOT NULL DEFAULT ""');
          } catch (_) {}
          try {
            await database.execute('ALTER TABLE inventory_records ADD COLUMN specs TEXT NOT NULL DEFAULT ""');
          } catch (_) {}
        }
        if (oldVersion < 4) {
          try {
            await database.insert('device_types', {
              'name': 'كمبيوتر مكتبي / Desktop',
              'created_at': DateTime.now().toIso8601String(),
            }, conflictAlgorithm: ConflictAlgorithm.ignore);
          } catch (_) {}
        }
      },
    );
  }

  Future<void> _createDatabase(Database database, int version) async {
    await database.execute('''
      CREATE TABLE rooms (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL COLLATE NOCASE,
        floor TEXT NOT NULL DEFAULT '',
        notes TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await database.execute('''
      CREATE TABLE device_types (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL COLLATE NOCASE UNIQUE,
        created_at TEXT NOT NULL
      )
    ''');

    await database.execute('''
      CREATE TABLE devices (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type_id INTEGER NOT NULL,
        room_id INTEGER NOT NULL,
        model TEXT NOT NULL,
        serial_number TEXT COLLATE NOCASE,
        assigned_user TEXT,
        status TEXT NOT NULL,
        specs TEXT NOT NULL DEFAULT '',
        notes TEXT,
        image_path TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY(type_id) REFERENCES device_types(id)
          ON UPDATE CASCADE ON DELETE RESTRICT,
        FOREIGN KEY(room_id) REFERENCES rooms(id)
          ON UPDATE CASCADE ON DELETE RESTRICT
      )
    ''');

    await database.execute('''
      CREATE TABLE inventory_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        device_id INTEGER NOT NULL,
        inventory_date TEXT NOT NULL,
        room_id INTEGER NOT NULL,
        type_id INTEGER NOT NULL,
        model TEXT NOT NULL,
        serial_number TEXT,
        assigned_user TEXT,
        status TEXT NOT NULL,
        specs TEXT NOT NULL DEFAULT '',
        notes TEXT,
        image_path TEXT,
        created_at TEXT NOT NULL,
        FOREIGN KEY(device_id) REFERENCES devices(id)
          ON UPDATE CASCADE ON DELETE CASCADE,
        FOREIGN KEY(room_id) REFERENCES rooms(id)
          ON UPDATE CASCADE ON DELETE RESTRICT,
        FOREIGN KEY(type_id) REFERENCES device_types(id)
          ON UPDATE CASCADE ON DELETE RESTRICT
      )
    ''');

    await database.execute(
      'CREATE INDEX idx_devices_type ON devices(type_id)',
    );

    await database.execute(
      'CREATE INDEX idx_devices_room ON devices(room_id)',
    );

    await database.execute(
      'CREATE INDEX idx_inventory_device ON inventory_records(device_id)',
    );

    final now = DateTime.now().toIso8601String();

    await database.insert('rooms', {
      'name': 'الغرفة الرئيسية / Main room',
      'floor': 'الطابق الأرضي',
      'notes': '',
      'created_at': now,
    });

    await database.insert('device_types', {
      'name': 'لابتوب / Laptop',
      'created_at': now,
    });

    await database.insert('device_types', {
      'name': 'كمبيوتر مكتبي / Desktop',
      'created_at': now,
    });

    await database.insert('device_types', {
      'name': 'طابعة / Printer',
      'created_at': now,
    });
  }

  Future<List<Map<String, Object?>>> getRooms() async {
    final database = await this.database;
    return database.query('rooms', orderBy: 'floor ASC, name ASC');
  }

  Future<List<Map<String, Object?>>> getDeviceTypes() async {
    final database = await this.database;
    return database.query('device_types', orderBy: 'name ASC');
  }

  Future<int> addNamedItem(String table, String name, {String floor = ''}) async {
    _checkTable(table);

    final database = await this.database;

    return database.insert(table, {
      'name': name.trim(),
      if (table == 'rooms') 'floor': floor.trim(),
      'created_at': DateTime.now().toIso8601String(),
      if (table == 'rooms') 'notes': '',
    });
  }

  Future<void> updateNamedItem(
      String table,
      int id,
      String name, {
        String floor = '',
      }) async {
    _checkTable(table);

    final database = await this.database;

    final values = <String, Object?>{
      'name': name.trim(),
    };

    if (table == 'rooms') {
      values['floor'] = floor.trim();
    }

    await database.update(
      table,
      values,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteNamedItem(String table, int id) async {
    _checkTable(table);

    final database = await this.database;

    await database.delete(
      table,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  void _checkTable(String table) {
    if (table != 'rooms' && table != 'device_types') {
      throw ArgumentError('Invalid table');
    }
  }

  Future<List<Map<String, Object?>>> getDevices({
    String search = '',
    int? typeId,
    int? roomId,
    String? status,
  }) async {
    final database = await this.database;
    final conditions = <String>[];
    final arguments = <Object?>[];

    if (search.trim().isNotEmpty) {
      final searchValue = '%${search.trim()}%';

      conditions.add('''
        (
          d.model LIKE ? OR
          d.serial_number LIKE ? OR
          d.assigned_user LIKE ? OR
          d.specs LIKE ? OR
          d.notes LIKE ?
        )
      ''');

      arguments.addAll([
        searchValue,
        searchValue,
        searchValue,
        searchValue,
        searchValue,
      ]);
    }

    if (typeId != null) {
      conditions.add('d.type_id = ?');
      arguments.add(typeId);
    }

    if (roomId != null) {
      conditions.add('d.room_id = ?');
      arguments.add(roomId);
    }

    if (status != null && status.isNotEmpty) {
      conditions.add('d.status = ?');
      arguments.add(status);
    }

    return database.rawQuery('''
      SELECT
        d.*,
        t.name AS type_name,
        CASE WHEN r.floor != '' THEN r.floor || ' - ' || r.name ELSE r.name END AS room_name
      FROM devices d
      INNER JOIN device_types t ON t.id = d.type_id
      INNER JOIN rooms r ON r.id = d.room_id
      ${conditions.isEmpty ? '' : 'WHERE ${conditions.join(' AND ')}'}
      ORDER BY d.updated_at DESC
    ''', arguments);
  }

  Future<Map<String, Object?>?> getDevice(int id) async {
    final database = await this.database;

    final result = await database.rawQuery('''
      SELECT
        d.*,
        t.name AS type_name,
        CASE WHEN r.floor != '' THEN r.floor || ' - ' || r.name ELSE r.name END AS room_name
      FROM devices d
      INNER JOIN device_types t ON t.id = d.type_id
      INNER JOIN rooms r ON r.id = d.room_id
      WHERE d.id = ?
      LIMIT 1
    ''', [id]);

    if (result.isEmpty) return null;
    return result.first;
  }

  Future<int> saveDevice(
      Map<String, Object?> values, {
        int? id,
      }) async {
    final database = await this.database;
    final now = DateTime.now().toIso8601String();

    if (id == null) {
      return database.insert('devices', {
        ...values,
        'created_at': now,
        'updated_at': now,
      });
    }

    await database.update(
      'devices',
      {
        ...values,
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: [id],
    );

    return id;
  }

  Future<void> deleteDevice(int id) async {
    final database = await this.database;

    final device = await database.query(
      'devices',
      columns: ['image_path'],
      where: 'id = ?',
      whereArgs: [id],
    );

    final records = await database.query(
      'inventory_records',
      columns: ['image_path'],
      where: 'device_id = ?',
      whereArgs: [id],
    );

    await database.delete(
      'devices',
      where: 'id = ?',
      whereArgs: [id],
    );

    if (device.isNotEmpty) {
      await _deleteImage(device.first['image_path'] as String?);
    }

    for (final record in records) {
      await _deleteImage(record['image_path'] as String?);
    }
  }

  Future<List<Map<String, Object?>>> getInventoryRecords(
      int deviceId,
      ) async {
    final database = await this.database;

    return database.rawQuery('''
      SELECT
        i.*,
        CASE WHEN r.floor != '' THEN r.floor || ' - ' || r.name ELSE r.name END AS room_name,
        t.name AS type_name
      FROM inventory_records i
      INNER JOIN rooms r ON r.id = i.room_id
      INNER JOIN device_types t ON t.id = i.type_id
      WHERE i.device_id = ?
      ORDER BY i.inventory_date DESC, i.id DESC
    ''', [deviceId]);
  }

  Future<int> addInventoryRecord(
      Map<String, Object?> values,
      ) async {
    final database = await this.database;
    final now = DateTime.now().toIso8601String();

    return database.transaction((transaction) async {
      final recordId = await transaction.insert(
        'inventory_records',
        {
          ...values,
          'created_at': now,
        },
      );

      final updateValues = <String, Object?>{
        'type_id': values['type_id'],
        'room_id': values['room_id'],
        'model': values['model'],
        'serial_number': values['serial_number'],
        'assigned_user': values['assigned_user'],
        'status': values['status'],
        'specs': values['specs'],
        'notes': values['notes'],
        'updated_at': now,
      };

      final recordImage = values['image_path'];

      if (recordImage != null && '$recordImage'.isNotEmpty) {
        updateValues['image_path'] = recordImage;
      }

      await transaction.update(
        'devices',
        updateValues,
        where: 'id = ?',
        whereArgs: [values['device_id']],
      );

      return recordId;
    });
  }

  Future<void> deleteInventoryRecord(int id) async {
    final database = await this.database;

    final rows = await database.query(
      'inventory_records',
      columns: ['image_path'],
      where: 'id = ?',
      whereArgs: [id],
    );

    await database.delete(
      'inventory_records',
      where: 'id = ?',
      whereArgs: [id],
    );

    if (rows.isNotEmpty) {
      final imagePath = rows.first['image_path'] as String?;

      final usedByDevice = await database.query(
        'devices',
        columns: ['id'],
        where: 'image_path = ?',
        whereArgs: [imagePath],
        limit: 1,
      );

      if (usedByDevice.isEmpty) {
        await _deleteImage(imagePath);
      }
    }
  }

  Future<List<Map<String, Object?>>> getStatistics(
      String dimension,
      ) async {
    final database = await this.database;

    switch (dimension) {
      case 'type':
        return database.rawQuery('''
          SELECT t.name AS label, COUNT(d.id) AS total
          FROM device_types t
          LEFT JOIN devices d ON d.type_id = t.id
          GROUP BY t.id, t.name
          ORDER BY total DESC, t.name ASC
        ''');

      case 'model':
        return database.rawQuery('''
          SELECT model AS label, COUNT(*) AS total
          FROM devices
          GROUP BY model
          ORDER BY total DESC, model ASC
        ''');

      case 'room':
        return database.rawQuery('''
          SELECT CASE WHEN r.floor != '' THEN r.floor || ' - ' || r.name ELSE r.name END AS label, COUNT(d.id) AS total
          FROM rooms r
          LEFT JOIN devices d ON d.room_id = r.id
          GROUP BY r.id, r.name, r.floor
          ORDER BY total DESC, label ASC
        ''');

      case 'status':
        return database.rawQuery('''
          SELECT status AS label, COUNT(*) AS total
          FROM devices
          GROUP BY status
          ORDER BY total DESC
        ''');

      default:
        return database.rawQuery('''
          SELECT 'all' AS label, COUNT(*) AS total
          FROM devices
        ''');
    }
  }

  Future<void> _deleteImage(String? imagePath) async {
    if (imagePath == null || imagePath.isEmpty) return;

    final imageFile = File(imagePath);

    if (await imageFile.exists()) {
      await imageFile.delete();
    }
  }
}
