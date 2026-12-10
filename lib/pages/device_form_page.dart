import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/app_strings.dart';
import '../core/constants.dart';
import '../core/database_helper.dart';
import '../core/image_helper.dart';
import '../widgets/common_widgets.dart';
import '../widgets/device_image.dart';

class DeviceFormPage extends StatefulWidget {
  const DeviceFormPage({
    super.key,
    this.device,
  });

  final Map<String, Object?>? device;

  @override
  State<DeviceFormPage> createState() => _DeviceFormPageState();
}

class _DeviceFormPageState extends State<DeviceFormPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _modelController = TextEditingController();
  final TextEditingController _serialController = TextEditingController();
  final TextEditingController _userController = TextEditingController();
  final TextEditingController _specsController = TextEditingController();
  final TextEditingController _accessoriesController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  final FocusNode _modelFocusNode = FocusNode();

  /// يُحمّل مرة واحدة لكل صفحة حتى لا تتكرر استعلامات الأنواع والغرف.
  late final Future<List<List<Map<String, Object?>>>> _metadataFuture;

  /// موديلات محفوظة سابقاً لنوع الجهاز المحدد (تُحمَّل مرة واحدة لكل نوع).
  List<String> _modelSuggestions = const <String>[];

  /// النوع الذي بدأ تحميل اقتراحاته (لتجنّب تكرار الاستعلام).
  int? _suggestionsTypeId;

  /// يُخفى صندوق الاقتراحات بعد اختيار موديل حتى يبدأ المستخدم بالكتابة مجدداً.
  bool _modelSuggestionsHidden = false;

  /// حماية من نتائج استعلامات قديمة عند تغيير نوع الجهاز بسرعة.
  int _suggestionsRequestId = 0;

  int? _typeId;
  int? _roomId;
  String _status = deviceStatuses.first;
  String? _imagePath;
  bool _saving = false;

  @override
  void initState() {
    super.initState();

    _metadataFuture = Future.wait([
      DatabaseHelper.instance.getDeviceTypes(),
      DatabaseHelper.instance.getRooms(),
    ]);

    _modelFocusNode.addListener(_onModelFocusChanged);

    final device = widget.device;

    if (device != null) {
      _typeId = device['type_id'] as int?;
      _roomId = device['room_id'] as int?;
      final st = '${device['status']}';
      _status = normalizeStatus(st);
      _imagePath = device['image_path'] as String?;
      _modelController.text = '${device['model'] ?? ''}';
      _serialController.text = '${device['serial_number'] ?? ''}';
      _userController.text = '${device['assigned_user'] ?? ''}';
      _specsController.text = '${device['specs'] ?? ''}';
      _accessoriesController.text = '${device['accessories'] ?? ''}';
      _notesController.text = '${device['notes'] ?? ''}';
    }
  }

  void _onModelFocusChanged() {
    if (!mounted) return;

    // تُعرض الاقتراحات عند التركيز، وتُخفى فور فقدانه.
    setState(() {
      if (_modelFocusNode.hasFocus) _modelSuggestionsHidden = false;
    });
  }

  @override
  void dispose() {
    _modelFocusNode.removeListener(_onModelFocusChanged);
    _modelFocusNode.dispose();
    _modelController.dispose();
    _serialController.dispose();
    _userController.dispose();
    _specsController.dispose();
    _accessoriesController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Smart Device Autocomplete
  // ---------------------------------------------------------------------------

  /// يجلب موديلات النوع المحدد مرة واحدة فقط، ثم تُصفّى محلياً أثناء الكتابة.
  Future<void> _loadModelSuggestions(int typeId) async {
    final requestId = ++_suggestionsRequestId;

    final suggestions =
        await DatabaseHelper.instance.getModelSuggestions(typeId: typeId);

    if (!mounted || requestId != _suggestionsRequestId) return;

    setState(() => _modelSuggestions = suggestions);
  }

  List<String> get _visibleModelSuggestions {
    if (_modelSuggestions.isEmpty || _modelSuggestionsHidden) {
      return const <String>[];
    }

    if (!_modelFocusNode.hasFocus) return const <String>[];

    final query = _normalizeModelText(_modelController.text);
    final matches = query.isEmpty
        ? _modelSuggestions
        : _modelSuggestions
            .where((model) => _normalizeModelText(model).contains(query))
            .toList();

    return matches.take(6).toList();
  }

  void _applyModelSuggestion(String model) {
    _modelController.value = TextEditingValue(
      text: model,
      selection: TextSelection.collapsed(offset: model.length),
    );

    setState(() => _modelSuggestionsHidden = true);
  }

  Widget _buildModelSuggestions(BuildContext context) {
    final suggestions = _visibleModelSuggestions;

    return AnimatedSize(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      alignment: AlignmentDirectional.topStart,
      child: suggestions.isEmpty
          ? const SizedBox(width: double.infinity)
          : TextFieldTapRegion(
              child: _ModelSuggestionsCard(
                suggestions: suggestions,
                query: _modelController.text,
                onSelected: _applyModelSuggestion,
              ),
            ),
    );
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

  Future<void> _saveDevice() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);

    try {
      await DatabaseHelper.instance.saveDevice(
        {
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
        },
        id: widget.device?['id'] as int?,
      );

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

  String? _requiredText(String? value) {
    if (value == null || value.trim().isEmpty) {
      return tr(context, 'requiredField');
    }

    return null;
  }

  String? _requiredSelection(Object? value) {
    if (value == null) {
      return tr(context, 'requiredField');
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    _status = normalizeStatus(_status);
    return FutureBuilder<List<List<Map<String, Object?>>>>(
      future: _metadataFuture,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final types = snapshot.data![0];
        final rooms = snapshot.data![1];

        if (_typeId == null && types.isNotEmpty) {
          _typeId = types.first['id'] as int;
        }

        if (_roomId == null && rooms.isNotEmpty) {
          _roomId = rooms.first['id'] as int;
        }

        // تحميل اقتراحات الموديلات مرة واحدة لكل نوع جهاز (بدون تكرار).
        if (_typeId != null && _suggestionsTypeId != _typeId) {
          _suggestionsTypeId = _typeId;
          _modelSuggestions = const <String>[];
          _modelSuggestionsHidden = false;
          _loadModelSuggestions(_typeId!);
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(
              widget.device == null
                  ? tr(context, 'addDevice')
                  : tr(context, 'editDevice'),
            ),
          ),
          body: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Center(
                  child: GestureDetector(
                    onTap: _selectImage,
                    child: DeviceImage(
                      imagePath: _imagePath,
                      size: 140,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: _selectImage,
                  icon: const Icon(Icons.add_a_photo),
                  label: Text(tr(context, 'chooseImage')),
                ),
                if (_imagePath != null)
                  TextButton.icon(
                    onPressed: () {
                      setState(() => _imagePath = null);
                    },
                    icon: const Icon(Icons.delete_outline),
                    label: Text(tr(context, 'removeImage')),
                  ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: _typeId,
                  validator: _requiredSelection,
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
                    setState(() => _typeId = value);
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _modelController,
                  focusNode: _modelFocusNode,
                  validator: _requiredText,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) {
                    if (_modelSuggestions.isEmpty) return;
                    setState(() => _modelSuggestionsHidden = false);
                  },
                  decoration: InputDecoration(
                    labelText: tr(context, 'model'),
                  ),
                ),
                _buildModelSuggestions(context),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _serialController,
                  decoration: InputDecoration(
                    labelText: tr(context, 'serialNumber'),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _userController,
                  decoration: InputDecoration(
                    labelText: tr(context, 'assignedUser'),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _specsController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: tr(context, 'specs'),
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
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
                  validator: _requiredSelection,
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
                    setState(() => _roomId = value);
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
                TextFormField(
                  controller: _notesController,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: tr(context, 'notes'),
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _saving ? null : _saveDevice,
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
          ),
        );
      },
    );
  }
}

/// تطبيع نص الموديل للمقارنة: تجاهل حالة الأحرف والمسافات الزائدة.
String _normalizeModelText(String value) =>
    value.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

/// صندوق اقتراحات الموديلات المحفوظة سابقاً (Smart Device Autocomplete).
class _ModelSuggestionsCard extends StatelessWidget {
  const _ModelSuggestionsCard({
    required this.suggestions,
    required this.query,
    required this.onSelected,
  });

  final List<String> suggestions;
  final String query;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isLight = theme.brightness == Brightness.light;
    final radius = BorderRadius.circular(16);

    return Container(
      margin: const EdgeInsetsDirectional.only(top: 6),
      decoration: BoxDecoration(
        color: isLight ? Colors.white : scheme.surface,
        borderRadius: radius,
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: isLight ? 0.6 : 0.3),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isLight ? 0.08 : 0.34),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var index = 0; index < suggestions.length; index++) ...[
                if (index > 0)
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: scheme.outlineVariant.withValues(alpha: 0.35),
                  ),
                InkWell(
                  onTap: () => onSelected(suggestions[index]),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      12,
                      11,
                      12,
                      11,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.history_rounded,
                          size: 18,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _highlightedModelText(
                            context,
                            suggestions[index],
                            query,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// تمييز الجزء المطابق من النص المكتوب داخل الموديل المقترح.
  Widget _highlightedModelText(
    BuildContext context,
    String model,
    String query,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final base = theme.textTheme.bodyMedium?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w600,
        ) ??
        TextStyle(color: scheme.onSurface);

    final needle = query.trim();
    final matchIndex =
        needle.isEmpty ? -1 : model.toLowerCase().indexOf(needle.toLowerCase());

    if (matchIndex < 0) {
      return Text(
        model,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: base,
      );
    }

    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: model.substring(0, matchIndex)),
          TextSpan(
            text: model.substring(matchIndex, matchIndex + needle.length),
            style: TextStyle(
              color: scheme.primary,
              fontWeight: FontWeight.w800,
            ),
          ),
          TextSpan(text: model.substring(matchIndex + needle.length)),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: base,
    );
  }
}
