import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/bike_image_display.dart';
import '../../core/widgets/media_picker_sheet.dart';
import '../../core/widgets/option_picker_sheet.dart';
import '../../core/widgets/sync_error_banner.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/garage_provider.dart';
import '../../providers/media_storage_provider.dart';
import '../../providers/profile_provider.dart';

/// Екран редагування та видалення велосипеда (Update & Delete Bike)
class EditBikeScreen extends StatefulWidget {
  final String? bikeId;

  const EditBikeScreen({
    super.key,
    this.bikeId,
  });

  @override
  State<EditBikeScreen> createState() => _EditBikeScreenState();
}

class _EditBikeScreenState extends State<EditBikeScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _weightController;
  late final TextEditingController _mileageController;
  late final TextEditingController _descriptionController;
  late String _bikeId;
  late String _selectedType;
  late bool _isActive;
  String? _imageAsset;
  String? _imageUrl;

  @override
  void initState() {
    super.initState();
    final bike = context.read<GarageProvider>().getBikeById(widget.bikeId);
    final profile = context.maybeReadProfile();
    final distanceUnit = profile?.distanceUnit ?? 'km';
    final displayWeight = profile?.convertWeight(bike?.weightKg ?? 13.8) ??
        (bike?.weightKg ?? 13.8);
    final displayMileage = profile?.convertDistance(bike?.mileageKm ?? 2418) ??
        (bike?.mileageKm ?? 2418);
    _bikeId = bike?.id ?? '';
    _nameController =
        TextEditingController(text: bike?.fullName ?? 'Trek Marlin 7');
    _weightController = TextEditingController(
      text: displayWeight.toStringAsFixed(1),
    );
    _mileageController = TextEditingController(
      text: '${displayMileage.round()} $distanceUnit',
    );
    _descriptionController = TextEditingController(
      text: bike?.description ??
          'Primary trail and commute mountain bike. Tubeless setup.',
    );
    _selectedType = bike?.typeLabel ?? 'Hardtail MTB';
    _isActive = bike?.isActive ?? true;
    _imageAsset = bike?.imageAsset;
    _imageUrl = bike?.imageUrl;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _weightController.dispose();
    _mileageController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _onGoBack() {
    if (Navigator.canPop(context)) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _onSave() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.redAccent,
          content: Text(
            context.l10nRead.tr(
              'Bike name cannot be empty',
              'Назва велосипеда не може бути порожньою',
            ),
          ),
        ),
      );
      return;
    }

    final profile = context.maybeReadProfile();
    final rawWeight = double.tryParse(_weightController.text.trim()) ??
        (profile?.convertWeight(13.8) ?? 13.8);
    final weight = profile?.toMetricWeight(rawWeight) ?? rawWeight;
    final mileageRaw =
        _mileageController.text.replaceAll(RegExp(r'[^0-9.]'), '');
    final parsedMileage = double.tryParse(mileageRaw) ?? 0;
    final mileage = profile?.toMetricDistance(parsedMileage) ?? parsedMileage;

    if (_bikeId.isNotEmpty) {
      final provider = context.read<GarageProvider>();
      final ok = await provider.updateBike(
        bikeId: _bikeId,
        fullName: name,
        typeLabel: _selectedType,
        weightKg: weight,
        mileageKm: mileage,
        description: _descriptionController.text.trim(),
        isActive: _isActive,
        imageUrl: _imageUrl,
      );
      if (!mounted) return;
      if (!ok) {
        showMutationErrorSnackBar(context, provider.mutationError);
        return;
      }
    }
    _onGoBack();
  }

  Future<void> _onDeletePressed() async {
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
          l10n.tr('Delete Bicycle?', 'Видалити велосипед?'),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          l10n.tr(
            'This will remove the bicycle and its service entries from your garage.',
            'Велосипед і всі його записи обслуговування буде видалено з гаража.',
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
                color: Color(0xFFE85A45),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      if (_bikeId.isNotEmpty) {
        final provider = context.read<GarageProvider>();
        final ok = await provider.deleteBike(_bikeId);
        if (!mounted) return;
        if (!ok) {
          showMutationErrorSnackBar(context, provider.mutationError);
          return;
        }
      }
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final weightUnit = context.maybeWatchProfile()?.weightUnit ?? 'kg';
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _onGoBack();
      },
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.escape): _onGoBack,
          const SingleActivator(LogicalKeyboardKey.goBack): _onGoBack,
        },
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18.0, 12.0, 18.0, 6.0),
                  child: _buildHeader(),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18.0,
                      vertical: 12.0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildPhotoBanner(),
                        const SizedBox(height: 18),
                        _buildLabeledField(
                          label: l10n.tr('BIKE NAME', 'НАЗВА ВЕЛОСИПЕДА'),
                          controller: _nameController,
                        ),
                        const SizedBox(height: 14),
                        _buildTypeSelector(),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _buildLabeledField(
                                label: l10n.tr(
                                  'WEIGHT IN ${weightUnit.toUpperCase()}',
                                  'ВАГА (${weightUnit.toUpperCase()})',
                                ),
                                controller: _weightController,
                                keyboardType: const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildLabeledField(
                                label: l10n.tr(
                                  'TOTAL INITIAL MILEAGE',
                                  'ЗАГАЛЬНИЙ ПРОБІГ',
                                ),
                                controller: _mileageController,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _buildLabeledField(
                          label: l10n.tr('DESCRIPTION', 'ОПИС'),
                          controller: _descriptionController,
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF141915),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFF242D26)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                l10n.tr(
                                  'Set as Active Bike',
                                  'Зробити активним',
                                ),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              Switch(
                                value: _isActive,
                                onChanged: (val) {
                                  setState(() {
                                    _isActive = val;
                                  });
                                },
                                activeThumbColor: const Color(0xFF0E1610),
                                activeTrackColor: AppColors.primary,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: OutlinedButton(
                      onPressed: _onDeletePressed,
                      style: OutlinedButton.styleFrom(
                        backgroundColor: const Color(0xFF141110),
                        side: const BorderSide(
                          color: Color(0xFF8C392A),
                          width: 1.2,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.delete_outline_rounded,
                            color: Color(0xFFE85A45),
                            size: 19,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            l10n.tr('Delete Bicycle', 'Видалити велосипед'),
                            style: const TextStyle(
                              color: Color(0xFFE85A45),
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Material(
          color: AppColors.surfaceInput,
          shape: const CircleBorder(),
          child: InkWell(
            onTap: _onGoBack,
            customBorder: const CircleBorder(),
            child: const SizedBox(
              width: 42,
              height: 42,
              child: Icon(
                Icons.arrow_back_rounded,
                color: AppColors.textPrimary,
                size: 20,
              ),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            context.l10n.tr('Edit Bike', 'Редагувати велосипед'),
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 21,
              fontWeight: FontWeight.bold,
              letterSpacing: -0.3,
            ),
          ),
        ),
        TextButton(
          onPressed: (context.watch<GarageProvider>().isSaving ||
                  context.watch<MediaStorageProvider>().isUploading)
              ? null
              : _onSave,
          child: Text(
            context.l10n.save,
            style: const TextStyle(
              color: AppColors.primary,
              fontSize: 15.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _pickAndUploadBikePhoto() async {
    if (_bikeId.isEmpty) return;
    final picked = await pickImageFromGalleryOrCamera(
      context,
      title: context.l10nRead.tr(
        'Change Bike Photo',
        'Змінити фото велосипеда',
      ),
    );
    if (picked == null || !mounted) return;

    final storage = context.read<MediaStorageProvider>();
    final uploadedUrl = await storage.uploadBikePhoto(
      bikeId: _bikeId,
      file: File(picked.path),
    );
    if (!mounted) return;

    if (uploadedUrl != null) {
      setState(() {
        _imageUrl = uploadedUrl;
      });
    } else {
      showMutationErrorSnackBar(context, storage.errorMessage);
    }
  }

  Widget _buildPhotoBanner() {
    final storage = context.watch<MediaStorageProvider>();
    final isUploading = storage.isUploading;

    return Container(
      height: 176,
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF1A221C),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFF284830),
          width: 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          BikeImageDisplay(
            imageUrl: _imageUrl,
            imageAsset: _imageAsset,
            fallback: const Center(
              child: Icon(
                Icons.directions_bike_rounded,
                size: 64,
                color: Color(0xFF425446),
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.18),
                  Colors.black.withValues(alpha: 0.72),
                ],
              ),
            ),
          ),
          Positioned(
            top: 12,
            right: 12,
            child: Material(
              color: const Color(0xBF111813),
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                onTap: isUploading ? null : _pickAndUploadBikePhoto,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFF334137),
                      width: 1.0,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isUploading)
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.primary,
                          ),
                        )
                      else
                        const Icon(
                          Icons.photo_camera_outlined,
                          color: AppColors.primary,
                          size: 15,
                        ),
                      const SizedBox(width: 6),
                      Text(
                        isUploading
                            ? context.l10n.tr(
                                'Uploading ${(storage.progress * 100).round()}%',
                                'Завантаження ${(storage.progress * 100).round()}%',
                              )
                            : context.l10n.tr('Change Photo', 'Змінити фото'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 14,
            bottom: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _nameController.text.isEmpty
                      ? 'Bike'
                      : _nameController.text,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$_selectedType · ${_weightController.text} ${context.maybeWatchProfile()?.weightUnit ?? 'kg'}',
                  style: const TextStyle(
                    color: Color(0xFFBCC7BE),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLabeledField({
    required String label,
    required TextEditingController controller,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF141915),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF242D26), width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 3),
          TextField(
            controller: controller,
            keyboardType: keyboardType,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
            cursorColor: AppColors.primary,
            decoration: const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.symmetric(vertical: 2),
              border: InputBorder.none,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypeSelector() {
    const types = ['Hardtail MTB', 'Gravel', 'Road', 'City'];
    return GestureDetector(
      onTap: () async {
        final chosen = await showOptionPickerSheet<String>(
          context: context,
          title: context.l10nRead.tr('Select Bike Type', 'Оберіть тип велосипеда'),
          selectedValue: _selectedType,
          items: types
              .map(
                (t) => OptionPickerItem<String>(
                  value: t,
                  label: t,
                  icon: Icons.directions_bike_rounded,
                ),
              )
              .toList(),
        );
        if (chosen != null && mounted) {
          setState(() {
            _selectedType = chosen;
          });
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: const Color(0xFF141915),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF242D26), width: 1.0),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.tr('BIKE TYPE', 'ТИП ВЕЛОСИПЕДА'),
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _selectedType,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: AppColors.textSecondary,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
