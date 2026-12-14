import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/bike_image_display.dart';
import '../../core/widgets/media_picker_sheet.dart';
import '../../core/widgets/option_picker_sheet.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/sync_error_banner.dart';
import '../../core/widgets/trip_media_gallery.dart';
import '../../core/widgets/trip_route_map_preview.dart';
import '../../l10n/app_localizations.dart';
import '../../models/bike_diary_models.dart';
import '../../providers/bike_diary_provider.dart';
import '../../providers/garage_provider.dart';
import '../../providers/media_storage_provider.dart';
import '../../providers/profile_provider.dart';
import '../../repositories/bike_diary_store.dart';

/// Модальне вікно збереження записаної або редагування поїздки (Save / Update Trip)
class TripFormSheet extends StatefulWidget {
  final TripModel? existingTrip;
  final String? initialBikeName;
  final String? initialLocation;
  final int? initialDurationMinutes;
  final double? initialDistanceKm;
  final double? initialAvgSpeedKmh;
  final double? initialMaxSpeedKmh;
  final int? initialElevationGainM;
  final DateTime? initialStartedAt;
  final DateTime? initialEndedAt;
  final String? recordedDurationLabel;
  final List<RoutePoint> initialRoutePoints;
  final List<String> initialMediaUrls;
  final Future<PickedMedia?> Function(BuildContext)? mediaPicker;
  final bool autofocusTitle;

  const TripFormSheet({
    super.key,
    this.existingTrip,
    this.initialBikeName,
    this.initialLocation,
    this.initialDurationMinutes,
    this.initialDistanceKm,
    this.initialAvgSpeedKmh,
    this.initialMaxSpeedKmh,
    this.initialElevationGainM,
    this.initialStartedAt,
    this.initialEndedAt,
    this.recordedDurationLabel,
    this.initialRoutePoints = const [],
    this.initialMediaUrls = const [],
    this.mediaPicker,
    this.autofocusTitle = false,
  });

  static Future<String?> show(
    BuildContext context, {
    TripModel? existingTrip,
    String? initialBikeName,
    String? initialLocation,
    int? initialDurationMinutes,
    double? initialDistanceKm,
    double? initialAvgSpeedKmh,
    double? initialMaxSpeedKmh,
    int? initialElevationGainM,
    DateTime? initialStartedAt,
    DateTime? initialEndedAt,
    String? recordedDurationLabel,
    List<RoutePoint> initialRoutePoints = const [],
    List<String> initialMediaUrls = const [],
    Future<PickedMedia?> Function(BuildContext)? mediaPicker,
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
        initialAvgSpeedKmh: initialAvgSpeedKmh,
        initialMaxSpeedKmh: initialMaxSpeedKmh,
        initialElevationGainM: initialElevationGainM,
        initialStartedAt: initialStartedAt,
        initialEndedAt: initialEndedAt,
        recordedDurationLabel: recordedDurationLabel,
        initialRoutePoints: initialRoutePoints,
        initialMediaUrls: initialMediaUrls,
        mediaPicker: mediaPicker,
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
  late final String _draftTripId;
  late final List<String> _mediaUrls;

  bool get _isEditing => widget.existingTrip != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingTrip;
    final garage = context.read<GarageProvider>();
    final defaultBikeName = widget.initialBikeName ??
        garage.activeBike?.fullName ??
        BikeDiaryStore.noBikeName;

    final profile = context.maybeReadProfile();
    final rawDistanceKm =
        existing?.distanceKm ?? widget.initialDistanceKm ?? 0.0;
    final rawAvgSpeedKmh =
        existing?.avgSpeedKmh ?? widget.initialAvgSpeedKmh ?? 0.0;
    final rawMaxSpeedKmh =
        existing?.maxSpeedKmh ?? widget.initialMaxSpeedKmh ?? 0.0;
    final rawElevationM =
        (existing?.elevationGainM ?? widget.initialElevationGainM ?? 0)
            .toDouble();

    _titleController = TextEditingController(
      text: existing?.title ?? '',
    );
    _locationController = TextEditingController(
      text: existing?.location ?? widget.initialLocation ?? '',
    );
    final distanceText =
        profile?.formatDistanceValue(
          rawDistanceKm,
          decimals: _isEditing ? 1 : 2,
        ) ??
        (_isEditing
            ? rawDistanceKm.toStringAsFixed(1)
            : rawDistanceKm.toStringAsFixed(2));
    _distanceController = TextEditingController(text: distanceText);
    _durationController = TextEditingController(
      text: existing != null
          ? existing.durationMinutes.toString()
          : (widget.initialDurationMinutes ?? 0).toString(),
    );
    _avgSpeedController = TextEditingController(
      text: (profile?.convertSpeed(rawAvgSpeedKmh) ?? rawAvgSpeedKmh)
          .toStringAsFixed(1),
    );
    _maxSpeedController = TextEditingController(
      text: (profile?.convertSpeed(rawMaxSpeedKmh) ?? rawMaxSpeedKmh)
          .toStringAsFixed(1),
    );
    _elevationController = TextEditingController(
      text: (profile?.convertElevation(rawElevationM) ?? rawElevationM)
          .round()
          .toString(),
    );
    _notesController = TextEditingController(
      text: existing?.notes ?? '',
    );
    final rawSelectedBike = existing?.bikeName ?? defaultBikeName;
    _selectedBikeName = BikeDiaryStore.isNoBikeName(rawSelectedBike)
        ? BikeDiaryStore.noBikeName
        : rawSelectedBike;
    _draftTripId =
        existing?.id ?? 'trip-${DateTime.now().microsecondsSinceEpoch}';
    _mediaUrls = List<String>.from(
      existing?.mediaUrls ?? widget.initialMediaUrls,
    );
  }

  Future<void> _pickAndUploadMedia() async {
    final l10n = context.l10nRead;
    final picked = widget.mediaPicker != null
        ? await widget.mediaPicker!(context)
        : await pickPhotoOrVideo(
            context,
            title: l10n.tr('Add Photo or Video', 'Додати фото або відео'),
          );
    if (picked == null || !mounted) return;

    final storage = context.read<MediaStorageProvider>();
    final uploadedUrl = await storage.uploadTripMedia(
      tripId: _draftTripId,
      file: File(picked.file.path),
      isVideo: picked.isVideo,
    );
    if (!mounted) return;

    if (uploadedUrl != null) {
      setState(() {
        _mediaUrls.add(uploadedUrl);
      });
    } else {
      showMutationErrorSnackBar(context, storage.errorMessage);
    }
  }

  Future<void> _removeMediaUrl(String url) async {
    setState(() {
      _mediaUrls.remove(url);
    });
    await context.read<MediaStorageProvider>().deleteFileByUrl(
          url,
          tripId: _draftTripId,
        );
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

  Future<void> _onSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    final profile = context.maybeReadProfile();
    final diaryProvider = context.read<BikeDiaryProvider>();
    final garageProvider = context.read<GarageProvider>();

    final isNoBike = BikeDiaryStore.isNoBikeName(_selectedBikeName);
    final matchedBike = isNoBike
        ? null
        : garageProvider.bikes
            .where((b) => b.fullName == _selectedBikeName)
            .firstOrNull;
    final selectedBikeId = isNoBike ? '' : (matchedBike?.id ?? '');
    final canonicalBikeName =
        isNoBike ? BikeDiaryStore.noBikeName : _selectedBikeName;

    if (_isEditing) {
      final distanceInput =
          double.tryParse(_distanceController.text.trim()) ?? 0.0;
      final duration = int.tryParse(_durationController.text.trim()) ?? 0;
      final avgSpeedInput =
          double.tryParse(_avgSpeedController.text.trim()) ?? 0.0;
      final maxSpeedInput =
          double.tryParse(_maxSpeedController.text.trim()) ?? 0.0;
      final elevationInput =
          double.tryParse(_elevationController.text.trim()) ?? 0.0;

      final distance = profile?.toMetricDistance(distanceInput) ?? distanceInput;
      final avgSpeed = profile?.toMetricSpeed(avgSpeedInput) ?? avgSpeedInput;
      final maxSpeed = profile?.toMetricSpeed(maxSpeedInput) ?? maxSpeedInput;
      final elevation =
          (profile?.toMetricElevation(elevationInput) ?? elevationInput).round();

      final oldTrip = widget.existingTrip!;
      final oldDistance = oldTrip.distanceKm;
      final oldBikeId = oldTrip.bikeId;
      final oldBikeName = oldTrip.bikeName;
      final effectiveBikeId =
          isNoBike ? '' : (selectedBikeId.isNotEmpty ? selectedBikeId : oldBikeId);

      final ok = await diaryProvider.updateTrip(
        oldTrip.copyWith(
          bikeId: effectiveBikeId,
          title: _titleController.text.trim(),
          location: _locationController.text.trim(),
          bikeName: canonicalBikeName,
          distanceKm: distance,
          durationMinutes: duration,
          avgSpeedKmh: avgSpeed,
          maxSpeedKmh: maxSpeed,
          elevationGainM: elevation,
          notes: _notesController.text.trim(),
          mediaUrls: _mediaUrls,
        ),
      );
      if (!mounted) return;
      if (!ok) {
        showMutationErrorSnackBar(context, diaryProvider.mutationError);
        return;
      }

      final sameBike =
          BikeDiaryStore.isNoBikeName(oldBikeName) == isNoBike &&
          (isNoBike ||
              (oldBikeId.isNotEmpty && oldBikeId == effectiveBikeId) ||
              oldBikeName == canonicalBikeName);
      if (sameBike) {
        final delta = distance - oldDistance;
        if (!isNoBike && delta != 0) {
          await garageProvider.applyTripDistance(
            bikeId: effectiveBikeId,
            bikeName: canonicalBikeName,
            distanceDeltaKm: delta,
          );
        }
      } else {
        if (!BikeDiaryStore.isNoBikeName(oldBikeName) && oldDistance != 0) {
          await garageProvider.applyTripDistance(
            bikeId: oldBikeId,
            bikeName: oldBikeName,
            distanceDeltaKm: -oldDistance,
          );
        }
        if (!isNoBike && distance != 0) {
          await garageProvider.applyTripDistance(
            bikeId: effectiveBikeId,
            bikeName: canonicalBikeName,
            distanceDeltaKm: distance,
          );
        }
      }
    } else {
      final parsedDistance =
          double.tryParse(_distanceController.text.trim()) ?? 0.0;
      final parsedDuration =
          int.tryParse(_durationController.text.trim()) ?? 0;
      final parsedAvgSpeed =
          double.tryParse(_avgSpeedController.text.trim()) ?? 0.0;
      final parsedMaxSpeed =
          double.tryParse(_maxSpeedController.text.trim()) ?? 0.0;
      final parsedElevation =
          double.tryParse(_elevationController.text.trim()) ?? 0.0;

      final distance = widget.initialDistanceKm ??
          (profile?.toMetricDistance(parsedDistance) ?? parsedDistance);
      final duration = widget.initialDurationMinutes ?? parsedDuration;
      final avgSpeed = widget.initialAvgSpeedKmh ??
          (profile?.toMetricSpeed(parsedAvgSpeed) ?? parsedAvgSpeed);
      final maxSpeed = widget.initialMaxSpeedKmh ??
          (profile?.toMetricSpeed(parsedMaxSpeed) ?? parsedMaxSpeed);
      final elevation = widget.initialElevationGainM ??
          (profile?.toMetricElevation(parsedElevation) ?? parsedElevation)
              .round();

      final savedTrip = await diaryProvider.addTrip(
        tripId: _draftTripId,
        title: _titleController.text,
        location: _locationController.text,
        bikeName: canonicalBikeName,
        bikeId: selectedBikeId,
        distanceKm: distance,
        durationMinutes: duration,
        avgSpeedKmh: avgSpeed,
        maxSpeedKmh: maxSpeed,
        elevationGainM: elevation,
        routePoints: widget.initialRoutePoints,
        mediaUrls: _mediaUrls,
        startedAt: widget.initialStartedAt,
        endedAt: widget.initialEndedAt,
        notes: _notesController.text.trim().isEmpty
            ? 'Smooth ride recorded in Bike Diary.'
            : _notesController.text,
      );
      if (!mounted) return;
      if (savedTrip == null) {
        showMutationErrorSnackBar(context, diaryProvider.mutationError);
        return;
      }
      if (!isNoBike) {
        await garageProvider.applyTripDistance(
          bikeId: savedTrip.bikeId,
          bikeName: savedTrip.bikeName,
          distanceDeltaKm: savedTrip.distanceKm,
        );
      }
    }

    if (mounted) {
      Navigator.of(context).pop(_titleController.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final profile = context.maybeWatchProfile();
    final distanceUnit = (profile?.distanceUnit ?? 'km').toUpperCase();
    final speedUnit = (profile?.speedUnit ?? 'km/h').toUpperCase();
    final elevationUnit = (profile?.elevationUnit ?? 'm').toUpperCase();
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final bikes = context.watch<GarageProvider>().bikes;
    final bikeNames = <String>[
      ...bikes.map((b) => b.fullName),
      BikeDiaryStore.noBikeName,
    ];
    if (!bikeNames.contains(_selectedBikeName)) {
      bikeNames.insert(0, _selectedBikeName);
    }

    BikeModel? findBikeForName(String name) {
      if (BikeDiaryStore.isNoBikeName(name)) return null;
      final existingBikeId = widget.existingTrip?.bikeId;
      if (existingBikeId != null && existingBikeId.isNotEmpty) {
        final byId = bikes
            .where((b) => b.id == existingBikeId && b.fullName == name)
            .firstOrNull;
        if (byId != null) return byId;
      }
      return bikes.where((b) => b.fullName == name).firstOrNull;
    }

    final selectedBikeIsNoBike = BikeDiaryStore.isNoBikeName(_selectedBikeName);
    final selectedBikeModel = findBikeForName(_selectedBikeName);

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
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      _isEditing
                          ? l10n.tr('Edit Trip', 'Редагувати поїздку')
                          : (widget.recordedDurationLabel != null
                              ? l10n.tr(
                                  'Save Recorded Trip',
                                  'Зберегти записану поїздку',
                                )
                              : l10n.tr('Log New Trip', 'Нова поїздка')),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    behavior: HitTestBehavior.opaque,
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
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
                      Flexible(
                        child: Text(
                          l10n.tr(
                            'Recorded time: ${widget.recordedDurationLabel}',
                            'Записаний час: ${widget.recordedDurationLabel}',
                          ),
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (!_isEditing && widget.initialRoutePoints.isNotEmpty) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    height: 110,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0xFF242D26)),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: TripRouteMapPreview(
                      routePoints: widget.initialRoutePoints,
                      boundsPadding: const EdgeInsets.all(16),
                      strokeWidth: 3.6,
                      fallback: const SizedBox.shrink(),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              _buildField(
                label: l10n.tr('TRIP TITLE', 'НАЗВА ПОЇЗДКИ'),
                hint: l10n.tr(
                  'e.g. Morning Forest Loop',
                  'напр.: Ранкове коло лісом',
                ),
                controller: _titleController,
                autofocus: widget.autofocusTitle,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? l10n.tr('Enter trip title', 'Введіть назву поїздки')
                    : null,
              ),
              const SizedBox(height: 12),
              _buildField(
                label: l10n.tr('LOCATION', 'ЛОКАЦІЯ'),
                hint: l10n.tr(
                  'e.g. Green Lake Park',
                  'напр.: Стрийський парк',
                ),
                controller: _locationController,
                readOnly: !_isEditing,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? l10n.tr('Enter location', 'Введіть локацію')
                    : null,
              ),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: () async {
                  final chosen = await showOptionPickerSheet<String>(
                    context: context,
                    title: l10n.tr('Select Bicycle', 'Оберіть велосипед'),
                    selectedValue: _selectedBikeName,
                    items: bikeNames.map((name) {
                      final isNoBikeOption = BikeDiaryStore.isNoBikeName(name);
                      return OptionPickerItem<String>(
                        value: name,
                        label: l10n.bikeDisplayLabel(name),
                        leading: BikePhotoThumbnail(
                          bike: findBikeForName(name),
                          isNoBike: isNoBikeOption,
                          size: 40,
                          borderRadius: 10,
                          isSelected: name == _selectedBikeName,
                          fallbackIconSize: 20,
                        ),
                      );
                    }).toList(),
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
                    children: [
                      BikePhotoThumbnail(
                        bike: selectedBikeModel,
                        isNoBike: selectedBikeIsNoBike,
                        size: 38,
                        borderRadius: 10,
                        fallbackIconSize: 20,
                        fallbackIconColor: selectedBikeIsNoBike
                            ? AppColors.textSecondary
                            : const Color(0xFF5AC8FA),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.tr('BICYCLE', 'ВЕЛОСИПЕД'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 10.5,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              l10n.bikeDisplayLabel(_selectedBikeName),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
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
                      label: l10n.tr(
                        'DISTANCE ($distanceUnit)',
                        'ДИСТАНЦІЯ ($distanceUnit)',
                      ),
                      hint: (profile?.convertDistance(0.0) ?? 0.0)
                          .toStringAsFixed(2),
                      controller: _distanceController,
                      readOnly: !_isEditing,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildField(
                      label: l10n.tr('DURATION (MIN)', 'ТРИВАЛІСТЬ (ХВ)'),
                      hint: '0',
                      controller: _durationController,
                      readOnly: !_isEditing,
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
                      label: l10n.tr(
                        'AVG SPEED ($speedUnit)',
                        'СЕР. ШВИДКІСТЬ ($speedUnit)',
                      ),
                      hint: (profile?.convertSpeed(0.0) ?? 0.0)
                          .toStringAsFixed(1),
                      controller: _avgSpeedController,
                      readOnly: !_isEditing,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildField(
                      label: l10n.tr(
                        'ELEVATION ($elevationUnit)',
                        'ПІДЙОМ ($elevationUnit)',
                      ),
                      hint: (profile?.convertElevation(0) ?? 0)
                          .round()
                          .toString(),
                      controller: _elevationController,
                      readOnly: !_isEditing,
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildField(
                label: l10n.tr('NOTES & COMMENTS', 'НОТАТКИ ТА КОМЕНТАРІ'),
                hint: l10n.tr('How was the ride?', 'Як минула поїздка?'),
                controller: _notesController,
                maxLines: 3,
              ),
              const SizedBox(height: 12),
              _buildMediaSection(l10n),
              const SizedBox(height: 18),
              PrimaryButton(
                text: _isEditing
                    ? l10n.tr('Save Trip Changes', 'Зберегти зміни')
                    : l10n.tr('Save Trip', 'Зберегти поїздку'),
                isLoading: context.watch<BikeDiaryProvider>().isSaving,
                onPressed: context.watch<MediaStorageProvider>().isUploading
                    ? null
                    : _onSubmit,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMediaSection(AppLocalizations l10n) {
    final storage = context.watch<MediaStorageProvider>();
    final isUploading = storage.isUploading;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF141915),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF242D26)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.tr('PHOTOS & VIDEOS', 'ФОТО ТА ВІДЕО'),
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 10.5,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: isUploading ? null : _pickAndUploadMedia,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isUploading)
                        const SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.primary,
                          ),
                        )
                      else
                        const Icon(
                          Icons.add_photo_alternate_outlined,
                          color: AppColors.primary,
                          size: 16,
                        ),
                      const SizedBox(width: 5),
                      Text(
                        isUploading
                            ? l10n.tr(
                                'Uploading ${(storage.progress * 100).round()}%',
                                'Завантаження ${(storage.progress * 100).round()}%',
                              )
                            : l10n.tr('+ Add', '+ Додати'),
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_mediaUrls.isEmpty)
            InkWell(
              onTap: isUploading ? null : _pickAndUploadMedia,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF101511),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFF1F2821)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.perm_media_outlined,
                      color: AppColors.textSecondary,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l10n.tr(
                          'Attach photos or videos of your ride',
                          'Додайте фото або відео з поїздки',
                        ),
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _mediaUrls.map((url) {
                return TripMediaThumbnailTile(
                  url: url,
                  width: 96,
                  height: 70,
                  onRemove: () => _removeMediaUrl(url),
                );
              }).toList(),
            ),
        ],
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
    bool readOnly = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: readOnly ? const Color(0xFF101411) : const Color(0xFF141915),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: readOnly ? const Color(0xFF1E261F) : const Color(0xFF242D26),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    label,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 10.5,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ),
              if (readOnly) ...[
                const SizedBox(width: 4),
                const Icon(
                  Icons.lock_outline_rounded,
                  color: AppColors.textMuted,
                  size: 13,
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          TextFormField(
            controller: controller,
            keyboardType: keyboardType,
            maxLines: maxLines,
            autofocus: autofocus && !readOnly,
            readOnly: readOnly,
            showCursor: !readOnly,
            enableInteractiveSelection: !readOnly,
            canRequestFocus: !readOnly,
            validator: validator,
            style: TextStyle(
              color: readOnly ? AppColors.textSecondary : Colors.white,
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
