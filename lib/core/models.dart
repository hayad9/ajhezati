import 'package:isar_community/isar.dart';

part 'models.g.dart';

@Collection(accessor: 'rooms')
class Room {
  Id id = Isar.autoIncrement;

  @Index()
  String name = '';

  String floor = '';
  String notes = '';
  DateTime createdAt = DateTime.now();
}

@Collection(accessor: 'deviceTypes')
class DeviceType {
  Id id = Isar.autoIncrement;

  @Index(unique: true, type: IndexType.value)
  String name = '';

  DateTime createdAt = DateTime.now();
}

@Collection(accessor: 'floors')
class Floor {
  Id id = Isar.autoIncrement;

  @Index(unique: true, type: IndexType.value)
  String name = '';

  DateTime createdAt = DateTime.now();
}

@Collection(accessor: 'devices')
class Device {
  Id id = Isar.autoIncrement;

  @Index()
  int typeId = 0;

  @Index()
  int roomId = 0;

  String model = '';
  String serialNumber = '';
  String assignedUser = '';
  String status = 'new';
  String specs = '';
  String accessories = '';
  String notes = '';
  String? imagePath;
  DateTime createdAt = DateTime.now();
  DateTime updatedAt = DateTime.now();
}

@Collection(accessor: 'inventoryRecords')
class InventoryRecord {
  Id id = Isar.autoIncrement;

  @Index()
  int deviceId = 0;

  DateTime inventoryDate = DateTime.now();
  int roomId = 0;
  int typeId = 0;
  String model = '';
  String serialNumber = '';
  String assignedUser = '';
  String status = 'new';
  String specs = '';
  String accessories = '';
  String notes = '';
  String? imagePath;
  DateTime createdAt = DateTime.now();
}