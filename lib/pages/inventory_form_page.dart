import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../core/app_strings.dart';
import '../core/constants.dart';
import '../core/database_helper.dart';
import '../core/image_helper.dart';
import '../widgets/common_widgets.dart';
import '../widgets/device_image.dart';

class InventoryFormPage extends StatefulWidget {
  const InventoryFormPage({
    super.key,
    required this.device,
  });

  final Map<String, Object?> device;

  @override
  State<InventoryFormPage> createState() => _InventoryFormPageState();
}

class _InventoryFormPageState extends State<InventoryFormPage> {
  late final TextEditingController _modelController;
  late final TextEditingController _serialController;
  late final TextEditingController _userController;
  late final TextEditingController _specsController;
  late final TextEditingController _accessoriesController;
  late final TextEditingController _notesController;

  late int _typeId;
  late int _roomId;
  late String _status;

  DateTime _inventoryDate = DateTime.now();
  String? _imagePath;
  bool _saving = false;

  @override
  void initState() {
    super.initState();

    _typeId = widget.device['type_id'] as int;
    _roomId = widget.device['room_id'] as int;
    final st = '${widget.device['status']}';
    _status = normalizeStatus(st);

    _modelController = TextEditingController(
      text: '${widget.device['model'] ?? ''}',
    );

    _serialController = TextEditingController(
      text: '${widget.device['serial_number'] ?? ''}',
    );

    _userController = TextEditingController(
      text: '${widget.device['assigned_user'] ?? ''}',
    );

    _specsController = TextEditingController(
      text: '${widget.device['specs'] ?? ''}',
    );

    _accessoriesController = TextEditingController(
      text: '${widget.device['accessories'] ?? ''}',
    );

    _notesController = TextEditingController();
  }

  @override
  void dispose() {
    _modelController.dispose();
    _serialController.dispose();
    _userController.dispose();
    _specsController.dispose();
    _accessoriesController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _selectDateAndTime() async {
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: _inventoryDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (selectedDate == null || !mounted) return;

    final selectedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_inventoryDate),
    );

    if (selectedTime == null) return;

    setState(() {
      _inventoryDate = DateTime(
        selectedDate.year,
        selectedDate.month,
        selectedDate.day,
        selectedTime.hour,
        selectedTime.minute,
      );
    });
  }

  Future<void> _selectImage() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt),
                title: Text(tr(context, 'camera')),
                onTap: () {
                  Navigator.pop(sheetContext, ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library),
                title: Text(tr(context, 'gallery')),
                onTap: () {
                  Navigator.pop(sheetContext, ImageSource.gallery);
                },
              ),
            ],
          ),
        );
      },
    );

    if (source == null) return;

    final selectedPath = await ImageHelper.pickAndSave(source);

    if (selectedPath != null && mounted) {
      setState(() => _imagePath = selectedPath);
    }
  }

  Future<void> _saveInventory() async {
    if (_modelController.text.trim().isEmpty) {
      showAppMessage(context, tr(context, 'requiredField'));
      return;
    }

    setState(() => _saving = true);

    try {
      await DatabaseHelper.instance.addInventoryRecord({
        'device_id': widget.device['id'],
        'inventory_date': _inventoryDate.toIso8601String(),
        'type_id': _typeId,
        'room_id': _roomId,
        'model': _modelController.text.trim(),
        'serial_number': _serialController.text.trim(),
        'assigned_user': _userController.text.trim(),
        'specs': _specsController.text.trim(),
        'accessories': _accessoriesController.text.trim(),
        'status': _status,
        'notes': _notesController.text.trim(),
        'image_path': _imagePath,
      });

      if (mounted) Navigator.pop(context, true);
    } on DuplicateEntryException {
      if (!mounted) return;

      showAppMessage(context, tr(context, 'duplicate'));
    } catch (error) {
      if (!mounted) return;

      showAppMessage(context, error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    _status = normalizeStatus(_status);
    return FutureBuilder<List<List<Map<String, Object?>>>>(
      future: Future.wait([
        DatabaseHelper.instance.getDeviceTypes(),
        DatabaseHelper.instance.getRooms(),
      ]),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final types = snapshot.data![0];
        final rooms = snapshot.data![1];

        return Scaffold(
          appBar: AppBar(
            title: Text(tr(context, 'addInventory')),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              OutlinedButton.icon(
                onPressed: _selectDateAndTime,
                icon: const Icon(Icons.event),
                label: Text(
                  '${tr(context, 'inventoryDate')}: '
                  '${DateFormat('yyyy-MM-dd HH:mm').format(_inventoryDate)}',
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: GestureDetector(
                  onTap: _selectImage,
                  child: DeviceImage(
                    imagePath: _imagePath,
                    size: 130,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _selectImage,
                icon: const Icon(Icons.add_a_photo),
                label: Text(tr(context, 'chooseImage')),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: _typeId,
                decoration: InputDecoration(
                  labelText: tr(context, 'deviceType'),
                ),
                items: types.map((type) {
                  return DropdownMenuItem<int>(
                    value: type['id'] as int,
                    child: Text('${type['name']}'),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _typeId = value);
                  }
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _modelController,
                decoration: InputDecoration(
                  labelText: tr(context, 'model'),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _serialController,
                decoration: InputDecoration(
                  labelText: tr(context, 'serialNumber'),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _userController,
                decoration: InputDecoration(
                  labelText: tr(context, 'assignedUser'),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _specsController,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: tr(context, 'specs'),
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _accessoriesController,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: tr(context, 'accessories'),
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: _roomId,
                decoration: InputDecoration(
                  labelText: tr(context, 'room'),
                ),
                items: rooms.map((room) {
                  final floor = room['floor'] as String? ?? '';
                  final roomName = room['name'] as String? ?? '';
                  final display =
                      floor.isNotEmpty ? '$floor - $roomName' : roomName;
                  return DropdownMenuItem<int>(
                    value: room['id'] as int,
                    child: Text(display),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _roomId = value);
                  }
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _status,
                decoration: InputDecoration(
                  labelText: tr(context, 'status'),
                ),
                items: deviceStatuses.map((status) {
                  return DropdownMenuItem<String>(
                    value: status,
                    child: Text(statusText(context, status)),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _status = value);
                  }
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notesController,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: tr(context, 'notes'),
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _saving ? null : _saveInventory,
                icon: _saving
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.save),
                label: Text(tr(context, 'save')),
              ),
            ],
          ),
        );
      },
    );
  }
}
