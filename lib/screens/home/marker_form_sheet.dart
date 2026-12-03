import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/option_picker_sheet.dart';
import '../../core/widgets/primary_button.dart';
import '../../models/bike_diary_models.dart';
import '../../providers/bike_diary_provider.dart';

/// Модальне вікно додавання, редагування або видалення маркера на мапі
class MarkerFormSheet extends StatefulWidget {
  final MapMarkerModel? existingMarker;
  final double initialX;
  final double initialY;
  final double initialDistanceKm;

  const MarkerFormSheet({
    super.key,
    this.existingMarker,
    this.initialX = 0.5,
    this.initialY = 0.4,
    this.initialDistanceKm = 0.6,
  });

  static Future<void> show(
    BuildContext context, {
    MapMarkerModel? existingMarker,
    double initialX = 0.5,
    double initialY = 0.4,
    double initialDistanceKm = 0.6,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF121713),
      barrierColor: Colors.black.withValues(alpha: 0.72),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => MarkerFormSheet(
        existingMarker: existingMarker,
        initialX: initialX,
        initialY: initialY,
        initialDistanceKm: initialDistanceKm,
      ),
    );
  }

  @override
  State<MarkerFormSheet> createState() => _MarkerFormSheetState();
}

class _MarkerFormSheetState extends State<MarkerFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _distanceController;
  late final TextEditingController _notesController;
  late MapMarkerType _selectedType;

  bool get _isEditing => widget.existingMarker != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingMarker;
    _selectedType = existing?.type ?? MapMarkerType.trailhead;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _distanceController = TextEditingController(
      text: (existing?.distanceKm ?? widget.initialDistanceKm)
          .toStringAsFixed(1),
    );
    _notesController = TextEditingController(text: existing?.notes ?? '');
  }

  @override
  void dispose() {
    _titleController.dispose();
    _distanceController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickMarkerType() async {
    final chosen = await showOptionPickerSheet<MapMarkerType>(
      context: context,
      title: 'Select Marker Type',
      selectedValue: _selectedType,
      items: MapMarkerType.values
          .map(
            (t) => OptionPickerItem<MapMarkerType>(
              value: t,
              label: t.label,
              icon: t.icon,
            ),
          )
          .toList(),
    );
    if (chosen != null && mounted) {
      setState(() {
        _selectedType = chosen;
      });
    }
  }

  Future<void> _confirmDelete() async {
    final marker = widget.existingMarker;
    if (marker == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF151A16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFF28322B)),
        ),
        title: const Text(
          'Delete Marker?',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Are you sure you want to remove "${marker.title}" from the map?',
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Delete',
              style: TextStyle(
                color: Color(0xFFFF5A5A),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      context.read<BikeDiaryProvider>().deleteMarker(marker.id);
      Navigator.of(context).pop();
    }
  }

  void _onSave() {
    if (!_formKey.currentState!.validate()) return;

    final distance =
        double.tryParse(_distanceController.text.trim()) ??
        widget.initialDistanceKm;
    final provider = context.read<BikeDiaryProvider>();

    if (_isEditing) {
      provider.updateMarker(
        widget.existingMarker!.copyWith(
          title: _titleController.text.trim(),
          type: _selectedType,
          distanceKm: distance,
          notes: _notesController.text.trim(),
        ),
      );
    } else {
      provider.addMarker(
        title: _titleController.text.trim(),
        type: _selectedType,
        xFraction: widget.initialX,
        yFraction: widget.initialY,
        distanceKm: distance,
        notes: _notesController.text.trim(),
      );
    }

    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(18, 12, 18, bottomInset + 20),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFF3E4940),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _isEditing ? 'Edit Marker' : 'New Map Marker',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (_isEditing) ...[
                    Material(
                      color: const Color(0xFF3B1816),
                      shape: const CircleBorder(),
                      child: InkWell(
                        onTap: _confirmDelete,
                        customBorder: const CircleBorder(),
                        child: const SizedBox(
                          width: 36,
                          height: 36,
                          child: Icon(
                            Icons.delete_outline_rounded,
                            color: Color(0xFFFF5A5A),
                            size: 18,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: const Icon(
                      Icons.close_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildField(
                label: 'MARKER TITLE',
                hint: 'e.g. Trail Fountain, Viewpoint',
                controller: _titleController,
                autofocus: !_isEditing,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Enter marker title'
                    : null,
              ),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: _pickMarkerType,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF141915),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFF242D26)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: _selectedType.color,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _selectedType.icon,
                          color: Colors.black,
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'MARKER TYPE',
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 10.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _selectedType.label,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: AppColors.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _buildField(
                label: 'DISTANCE (KM)',
                hint: '0.8',
                controller: _distanceController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
              ),
              const SizedBox(height: 12),
              _buildField(
                label: 'NOTES',
                hint: 'Optional note about this location',
                controller: _notesController,
                maxLines: 2,
              ),
              const SizedBox(height: 18),
              PrimaryButton(
                text: _isEditing ? 'Save Changes' : 'Save Marker',
                onPressed: _onSave,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildField({
    required String label,
    required String hint,
    required TextEditingController controller,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
    int maxLines = 1,
    bool autofocus = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF141915),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF242D26)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 10.5,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 4),
          TextFormField(
            controller: controller,
            keyboardType: keyboardType,
            maxLines: maxLines,
            autofocus: autofocus,
            validator: validator,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14.5,
            ),
            cursorColor: AppColors.primary,
            decoration: InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.zero,
              border: InputBorder.none,
              hintText: hint,
              hintStyle: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 13.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
