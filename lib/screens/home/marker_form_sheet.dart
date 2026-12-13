import 'dart:io';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/bike_image_display.dart';
import '../../core/widgets/media_picker_sheet.dart';
import '../../core/widgets/option_picker_sheet.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/sync_error_banner.dart';
import '../../l10n/app_localizations.dart';
import '../../models/bike_diary_models.dart';
import '../../providers/bike_diary_provider.dart';
import '../../providers/media_storage_provider.dart';
import '../../providers/profile_provider.dart';

/// Модальне вікно додавання, редагування або видалення маркера на мапі
class MarkerFormSheet extends StatefulWidget {
  final MapMarkerModel? existingMarker;
  final double initialX;
  final double initialY;
  final double initialLatitude;
  final double initialLongitude;
  final double initialDistanceKm;
  final ValueListenable<LatLng>? userLocationListenable;

  const MarkerFormSheet({
    super.key,
    this.existingMarker,
    this.initialX = 0.5,
    this.initialY = 0.4,
    this.initialLatitude = 0.0,
    this.initialLongitude = 0.0,
    this.initialDistanceKm = 0.6,
    this.userLocationListenable,
  });

  static Future<void> show(
    BuildContext context, {
    MapMarkerModel? existingMarker,
    double initialX = 0.5,
    double initialY = 0.4,
    double initialLatitude = 0.0,
    double initialLongitude = 0.0,
    double initialDistanceKm = 0.6,
    ValueListenable<LatLng>? userLocationListenable,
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
        initialLatitude: initialLatitude,
        initialLongitude: initialLongitude,
        initialDistanceKm: initialDistanceKm,
        userLocationListenable: userLocationListenable,
      ),
    );
  }

  @override
  State<MarkerFormSheet> createState() => _MarkerFormSheetState();
}

class _MarkerFormSheetState extends State<MarkerFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _notesController;
  late MapMarkerType _selectedType;
  late MarkerVisibility _selectedVisibility;
  late final String _draftMarkerId;
  String? _photoUrl;

  bool get _isEditing => widget.existingMarker != null;

  bool _isForeignMarker(BuildContext context) {
    final existing = widget.existingMarker;
    if (existing == null) return false;
    final currentUid = context.read<BikeDiaryProvider>().currentUserId;
    if (currentUid == null || currentUid.isEmpty) return false;
    return existing.userId != currentUid;
  }

  @override
  void initState() {
    super.initState();
    final existing = widget.existingMarker;
    _draftMarkerId =
        existing?.id ?? 'marker-${DateTime.now().microsecondsSinceEpoch}';
    _photoUrl = existing?.photoUrl;
    _selectedType = existing?.type ?? MapMarkerType.trailhead;
    _selectedVisibility = existing?.visibility ?? MarkerVisibility.public;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _notesController = TextEditingController(text: existing?.notes ?? '');
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickMarkerType() async {
    final l10n = context.l10nRead;
    final chosen = await showOptionPickerSheet<MapMarkerType>(
      context: context,
      title: l10n.tr('Select Marker Type', 'Оберіть тип маркера'),
      selectedValue: _selectedType,
      items: MapMarkerType.values
          .map(
            (t) => OptionPickerItem<MapMarkerType>(
              value: t,
              label: l10n.markerTypeLabel(t),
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
    final l10n = context.l10nRead;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF151A16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFF28322B)),
        ),
        title: Text(
          l10n.tr('Delete Marker?', 'Видалити маркер?'),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          l10n.tr(
            'Are you sure you want to remove "${marker.title}" from the map?',
            'Ви впевнені, що хочете прибрати "${marker.title}" з мапи?',
          ),
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              l10n.cancel,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              l10n.delete,
              style: const TextStyle(
                color: Color(0xFFFF5A5A),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final provider = context.read<BikeDiaryProvider>();
      final ok = await provider.deleteMarker(marker.id);
      if (!mounted) return;
      if (ok) {
        Navigator.of(context).pop();
      } else {
        showMutationErrorSnackBar(context, provider.mutationError);
      }
    }
  }

  double _computeDistanceKm(LatLng? userLocation) {
    if (userLocation != null && _hasDisplayCoordinates) {
      final meters = const Distance().as(
        LengthUnit.Meter,
        userLocation,
        LatLng(_displayLatitude, _displayLongitude),
      );
      return double.parse((meters / 1000.0).toStringAsFixed(1));
    }
    return widget.existingMarker?.distanceKm ?? widget.initialDistanceKm;
  }

  Future<void> _onSave() async {
    if (!_formKey.currentState!.validate()) return;

    final distance = _computeDistanceKm(widget.userLocationListenable?.value);
    final provider = context.read<BikeDiaryProvider>();

    if (_isEditing) {
      final ok = await provider.updateMarker(
        widget.existingMarker!.copyWith(
          title: _titleController.text.trim(),
          type: _selectedType,
          distanceKm: distance,
          notes: _notesController.text.trim(),
          photoUrl: _photoUrl,
          clearPhotoUrl: _photoUrl == null,
          visibility: _selectedVisibility,
        ),
      );
      if (!mounted) return;
      if (ok) {
        Navigator.of(context).pop();
      } else {
        showMutationErrorSnackBar(context, provider.mutationError);
      }
    } else {
      final saved = await provider.addMarker(
        title: _titleController.text.trim(),
        type: _selectedType,
        xFraction: widget.initialX,
        yFraction: widget.initialY,
        latitude: widget.initialLatitude,
        longitude: widget.initialLongitude,
        distanceKm: distance,
        notes: _notesController.text.trim(),
        photoUrl: _photoUrl,
        visibility: _selectedVisibility,
      );
      if (!mounted) return;
      if (saved != null) {
        Navigator.of(context).pop();
      } else {
        showMutationErrorSnackBar(context, provider.mutationError);
      }
    }
  }

  Future<void> _pickAndUploadPhoto() async {
    final l10n = context.l10nRead;
    final picked = await pickImageFromGalleryOrCamera(
      context,
      title: l10n.tr('Add Marker Photo', 'Додати фото маркера'),
    );
    if (picked == null || !mounted) return;

    final storage = context.read<MediaStorageProvider>();
    final uploadedUrl = await storage.uploadMarkerPhoto(
      markerId: _draftMarkerId,
      file: File(picked.path),
    );
    if (!mounted) return;

    if (uploadedUrl != null) {
      setState(() {
        _photoUrl = uploadedUrl;
      });
    } else {
      showMutationErrorSnackBar(context, storage.errorMessage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isReadOnly = _isForeignMarker(context);
    final isSaving = context.watch<BikeDiaryProvider>().isSaving;
    final mediaStorage = context.watch<MediaStorageProvider>();
    final isUploading = mediaStorage.isUploading;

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
                      isReadOnly
                          ? l10n.tr('Marker Details', 'Деталі маркера')
                          : (_isEditing
                              ? l10n.tr('Edit Marker', 'Редагувати маркер')
                              : l10n.tr('New Map Marker', 'Новий маркер мапи')),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (_isEditing && !isReadOnly) ...[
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
              if (isReadOnly) ...[
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF172C1C),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF284D31)),
                  ),
                  child: Text(
                    l10n.tr(
                      'Public marker by another rider (read-only)',
                      'Публічний маркер іншого райдера (лише читання)',
                    ),
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
              _buildField(
                label: l10n.tr('MARKER TITLE', 'НАЗВА МАРКЕРА'),
                hint: l10n.tr(
                  'e.g. Trail Fountain, Viewpoint',
                  'напр.: Джерело на трейлі, Оглядовий',
                ),
                controller: _titleController,
                autofocus: !_isEditing,
                readOnly: isReadOnly,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? l10n.tr('Enter marker title', 'Введіть назву маркера')
                    : null,
              ),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: isReadOnly ? null : _pickMarkerType,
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
                            Text(
                              l10n.tr('MARKER TYPE', 'ТИП МАРКЕРА'),
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 10.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              l10n.markerTypeLabel(_selectedType),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!isReadOnly)
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: AppColors.textSecondary,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _buildAutoDistanceCard(),
              if (_hasDisplayCoordinates) ...[
                const SizedBox(height: 12),
                _buildCoordinatesChip(),
              ],
              const SizedBox(height: 12),
              _buildField(
                label: l10n.tr('NOTES', 'НОТАТКИ'),
                hint: l10n.tr(
                  'Optional note about this location',
                  'Необов’язкова нотатка про це місце',
                ),
                controller: _notesController,
                readOnly: isReadOnly,
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              _buildVisibilitySelector(readOnly: isReadOnly),
              if (!isReadOnly || _photoUrl != null) ...[
                const SizedBox(height: 12),
                _buildPhotoSection(
                  readOnly: isReadOnly,
                  isUploading: isUploading,
                  progress: mediaStorage.progress,
                ),
              ],
              const SizedBox(height: 18),
              if (isReadOnly)
                PrimaryButton(
                  text: l10n.tr('Close', 'Закрити'),
                  onPressed: () => Navigator.of(context).pop(),
                )
              else
                PrimaryButton(
                  text: _isEditing
                      ? l10n.saveChanges
                      : l10n.tr('Save Marker', 'Зберегти маркер'),
                  isLoading: isSaving || isUploading,
                  onPressed: _onSave,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhotoSection({
    required bool readOnly,
    required bool isUploading,
    required double progress,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF141915),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF242D26)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 44,
              height: 44,
              child: isUploading
                  ? const ColoredBox(
                      color: Color(0xFF1A241D),
                      child: Center(
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    )
                  : BikeImageDisplay(
                      imageUrl: _photoUrl,
                      fallback: const ColoredBox(
                        color: Color(0xFF1A241D),
                        child: Icon(
                          Icons.photo_outlined,
                          color: AppColors.textSecondary,
                          size: 20,
                        ),
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              isUploading
                  ? context.l10n.tr(
                      'Uploading ${(progress * 100).round()}%...',
                      'Завантаження ${(progress * 100).round()}%...',
                    )
                  : (_photoUrl != null
                      ? context.l10n.tr(
                          'Location photo attached',
                          'Фото локації додано',
                        )
                      : context.l10n.tr(
                          'Add Location Photo',
                          'Додати фото локації',
                        )),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (!readOnly)
            TextButton(
              onPressed: isUploading ? null : _pickAndUploadPhoto,
              child: Text(
                _photoUrl != null
                    ? context.l10n.tr('Change', 'Змінити')
                    : context.l10n.tr('Upload', 'Завантажити'),
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildVisibilitySelector({required bool readOnly}) {
    final l10n = context.l10n;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF141915),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF242D26)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.tr('VISIBILITY', 'ВИДИМІСТЬ'),
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 10.5,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.tr(
                    'Public markers are visible to all riders',
                    'Публічні маркери видно всім райдерам',
                  ),
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          _VisibilityChip(
            label: l10n.markerVisibilityLabel(MarkerVisibility.public),
            selected: _selectedVisibility == MarkerVisibility.public,
            onTap: readOnly
                ? null
                : () => setState(() {
                      _selectedVisibility = MarkerVisibility.public;
                    }),
          ),
          const SizedBox(width: 6),
          _VisibilityChip(
            label: l10n.markerVisibilityLabel(MarkerVisibility.private),
            selected: _selectedVisibility == MarkerVisibility.private,
            onTap: readOnly
                ? null
                : () => setState(() {
                      _selectedVisibility = MarkerVisibility.private;
                    }),
          ),
        ],
      ),
    );
  }

  double get _displayLatitude =>
      widget.existingMarker?.latitude ?? widget.initialLatitude;

  double get _displayLongitude =>
      widget.existingMarker?.longitude ?? widget.initialLongitude;

  bool get _hasDisplayCoordinates =>
      _displayLatitude != 0.0 || _displayLongitude != 0.0;

  Widget _buildAutoDistanceCard() {
    final listenable = widget.userLocationListenable;
    if (listenable != null && _hasDisplayCoordinates) {
      return ValueListenableBuilder<LatLng>(
        valueListenable: listenable,
        builder: (context, userLocation, _) =>
            _buildAutoDistanceContent(_computeDistanceKm(userLocation)),
      );
    }
    return _buildAutoDistanceContent(_computeDistanceKm(null));
  }

  Widget _buildAutoDistanceContent(double distanceKm) {
    final profile = context.maybeWatchProfile();
    final distanceLabel =
        profile?.formatDistanceValue(distanceKm) ??
        distanceKm.toStringAsFixed(1);
    final distanceUnit = profile?.distanceUnit ?? 'km';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: const Color(0xFF141915),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF242D26)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.near_me_outlined,
            color: AppColors.primary,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.tr('DISTANCE FROM YOU', 'ВІДСТАНЬ ВІД ВАС'),
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 10.5,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$distanceLabel $distanceUnit',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          Text(
            context.l10n.tr('Auto', 'Авто'),
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCoordinatesChip() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF141915),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF242D26)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.my_location_rounded,
            color: AppColors.primary,
            size: 16,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${_displayLatitude.toStringAsFixed(5)}, ${_displayLongitude.toStringAsFixed(5)}',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12.5,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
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
            readOnly: readOnly,
            showCursor: !readOnly,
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

class _VisibilityChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  const _VisibilityChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF142D1B) : const Color(0xFF1A201B),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.primary : const Color(0xFF28332B),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppColors.primary : AppColors.textSecondary,
            fontSize: 12,
            fontWeight: selected ? FontWeight.bold : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
