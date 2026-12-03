import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/option_picker_sheet.dart';
import '../../core/widgets/primary_button.dart';
import '../../models/bike_diary_models.dart';
import '../../providers/bike_diary_provider.dart';
import '../../providers/garage_provider.dart';

/// Модальне вікно збереження записаної або редагування поїздки (Save / Update Trip)
class TripFormSheet extends StatefulWidget {
  final TripModel? existingTrip;
  final String? initialBikeName;
  final String? initialLocation;
  final int? initialDurationMinutes;
  final double? initialDistanceKm;
  final String? recordedDurationLabel;
  final bool autofocusTitle;

  const TripFormSheet({
    super.key,
    this.existingTrip,
    this.initialBikeName,
    this.initialLocation,
    this.initialDurationMinutes,
    this.initialDistanceKm,
    this.recordedDurationLabel,
    this.autofocusTitle = false,
  });

  static Future<String?> show(
    BuildContext context, {
    TripModel? existingTrip,
    String? initialBikeName,
    String? initialLocation,
    int? initialDurationMinutes,
    double? initialDistanceKm,
    String? recordedDurationLabel,
    bool autofocusTitle = false,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF121713),
      barrierColor: Colors.black.withValues(alpha: 0.72),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => TripFormSheet(
        existingTrip: existingTrip,
        initialBikeName: initialBikeName,
        initialLocation: initialLocation,
        initialDurationMinutes: initialDurationMinutes,
        initialDistanceKm: initialDistanceKm,
        recordedDurationLabel: recordedDurationLabel,
        autofocusTitle: autofocusTitle,
      ),
    );
  }

  @override
  State<TripFormSheet> createState() => _TripFormSheetState();
}

class _TripFormSheetState extends State<TripFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _locationController;
  late final TextEditingController _distanceController;
  late final TextEditingController _durationController;
  late final TextEditingController _avgSpeedController;
  late final TextEditingController _maxSpeedController;
  late final TextEditingController _elevationController;
  late final TextEditingController _notesController;
  late String _selectedBikeName;

  bool get _isEditing => widget.existingTrip != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingTrip;
    final garage = context.read<GarageProvider>();
    final bikes = garage.bikes;
    final defaultBikeName = widget.initialBikeName ??
        garage.activeBike?.fullName ??
        (bikes.isNotEmpty ? bikes.first.fullName : 'Trek Marlin 7');

    _titleController = TextEditingController(
      text: existing?.title ?? '',
    );
    _locationController = TextEditingController(
      text: existing?.location ?? widget.initialLocation ?? '',
    );
    _distanceController = TextEditingController(
      text: existing != null
          ? existing.distanceKm.toStringAsFixed(1)
          : (widget.initialDistanceKm ?? 24.5).toStringAsFixed(1),
    );
    _durationController = TextEditingController(
      text: existing != null
          ? existing.durationMinutes.toString()
          : (widget.initialDurationMinutes ?? 65).toString(),
    );
    _avgSpeedController = TextEditingController(
      text: existing != null ? existing.avgSpeedKmh.toStringAsFixed(1) : '22.0',
    );
    _maxSpeedController = TextEditingController(
      text: existing != null ? existing.maxSpeedKmh.toStringAsFixed(1) : '38.5',
    );
    _elevationController = TextEditingController(
      text: existing != null ? existing.elevationGainM.toString() : '290',
    );
    _notesController = TextEditingController(
      text: existing?.notes ?? '',
    );
    _selectedBikeName = existing?.bikeName ?? defaultBikeName;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _distanceController.dispose();
    _durationController.dispose();
    _avgSpeedController.dispose();
    _maxSpeedController.dispose();
    _elevationController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _onSubmit() {
    if (!_formKey.currentState!.validate()) return;

    final distance = double.tryParse(_distanceController.text.trim()) ?? 10.0;
    final duration = int.tryParse(_durationController.text.trim()) ?? 30;
    final avgSpeed = double.tryParse(_avgSpeedController.text.trim()) ?? 20.0;
    final maxSpeed = double.tryParse(_maxSpeedController.text.trim()) ?? 35.0;
    final elevation = int.tryParse(_elevationController.text.trim()) ?? 100;

    final provider = context.read<BikeDiaryProvider>();
    if (_isEditing) {
      provider.updateTrip(
        widget.existingTrip!.copyWith(
          title: _titleController.text.trim(),
          location: _locationController.text.trim(),
          bikeName: _selectedBikeName,
          distanceKm: distance,
          durationMinutes: duration,
          avgSpeedKmh: avgSpeed,
          maxSpeedKmh: maxSpeed,
          elevationGainM: elevation,
          notes: _notesController.text.trim(),
        ),
      );
    } else {
      provider.addTrip(
        title: _titleController.text,
        location: _locationController.text,
        bikeName: _selectedBikeName,
        distanceKm: distance,
        durationMinutes: duration,
        avgSpeedKmh: avgSpeed,
        maxSpeedKmh: maxSpeed,
        elevationGainM: elevation,
        notes: _notesController.text.trim().isEmpty
            ? 'Smooth ride recorded in Bike Diary.'
            : _notesController.text,
      );
    }

    Navigator.of(context).pop(_titleController.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final bikeNames = context
        .watch<GarageProvider>()
        .bikes
        .map((b) => b.fullName)
        .toList();
    if (!bikeNames.contains(_selectedBikeName)) {
      bikeNames.insert(0, _selectedBikeName);
    }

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
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _isEditing
                        ? 'Edit Trip'
                        : (widget.recordedDurationLabel != null
                            ? 'Save Recorded Trip'
                            : 'Log New Trip'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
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
              if (widget.recordedDurationLabel != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF142D1B),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF285534)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.timer_outlined,
                        color: AppColors.primary,
                        size: 15,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Recorded time: ${widget.recordedDurationLabel}',
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              _buildField(
                label: 'TRIP TITLE',
                hint: 'e.g. Morning Forest Loop',
                controller: _titleController,
                autofocus: widget.autofocusTitle,
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Enter trip title' : null,
              ),
              const SizedBox(height: 12),
              _buildField(
                label: 'LOCATION',
                hint: 'e.g. Green Lake Park',
                controller: _locationController,
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Enter location' : null,
              ),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: () async {
                  final chosen = await showOptionPickerSheet<String>(
                    context: context,
                    title: 'Select Bicycle',
                    selectedValue: _selectedBikeName,
                    items: bikeNames
                        .map(
                          (name) => OptionPickerItem<String>(
                            value: name,
                            label: name,
                            icon: Icons.directions_bike_rounded,
                          ),
                        )
                        .toList(),
                  );
                  if (chosen != null && mounted) {
                    setState(() => _selectedBikeName = chosen);
                  }
                },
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
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'BICYCLE',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 10.5,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _selectedBikeName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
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
              Row(
                children: [
                  Expanded(
                    child: _buildField(
                      label: 'DISTANCE (KM)',
                      hint: '24.5',
                      controller: _distanceController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildField(
                      label: 'DURATION (MIN)',
                      hint: '65',
                      controller: _durationController,
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _buildField(
                      label: 'AVG SPEED',
                      hint: '22.0',
                      controller: _avgSpeedController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildField(
                      label: 'ELEVATION (M)',
                      hint: '290',
                      controller: _elevationController,
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildField(
                label: 'NOTES & COMMENTS',
                hint: 'How was the ride?',
                controller: _notesController,
                maxLines: 3,
              ),
              const SizedBox(height: 18),
              PrimaryButton(
                text: _isEditing ? 'Save Trip Changes' : 'Save Trip',
                onPressed: _onSubmit,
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
