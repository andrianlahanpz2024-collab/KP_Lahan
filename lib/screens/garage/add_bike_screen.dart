import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/bike_image_display.dart';
import '../../core/widgets/media_picker_sheet.dart';
import '../../core/widgets/option_picker_sheet.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/sync_error_banner.dart';
import '../../l10n/app_localizations.dart';
import '../../models/bike_diary_models.dart';
import '../../providers/garage_provider.dart';
import '../../providers/media_storage_provider.dart';
import '../../providers/profile_provider.dart';

/// Екран створення нового велосипеда (Create Bike + Components)
class AddBikeScreen extends StatefulWidget {
  const AddBikeScreen({super.key});

  @override
  State<AddBikeScreen> createState() => _AddBikeScreenState();
}

class _AddBikeScreenState extends State<AddBikeScreen> {
  final TextEditingController _brandController = TextEditingController();
  final TextEditingController _modelController = TextEditingController();
  final TextEditingController _mileageController = TextEditingController();
  final TextEditingController _weightController = TextEditingController();
  final TextEditingController _chainLubeController = TextEditingController();
  final TextEditingController _chainReplaceController = TextEditingController();
  final TextEditingController _brakePadsController = TextEditingController();
  final TextEditingController _tiresController = TextEditingController();

  String _selectedType = 'MTB';
  late final String _draftBikeId =
      'bike-${DateTime.now().microsecondsSinceEpoch}';
  String? _uploadedImageUrl;

  String _formatInt(int value) {
    final str = value.toString();
    final buf = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      final posFromRight = str.length - i;
      if (i > 0 && posFromRight % 3 == 0) buf.write(',');
      buf.write(str[i]);
    }
    return buf.toString();
  }

  final List<_MonitorComponentOption> _components = [
    _MonitorComponentOption(
      name: 'Drive Chain',
      shortName: 'Chain',
      icon: Icons.link_rounded,
      selected: true,
    ),
    _MonitorComponentOption(
      name: 'Brake Pads',
      shortName: 'Brake Pads',
      icon: Icons.album_outlined,
      selected: true,
    ),
    _MonitorComponentOption(
      name: 'Tires',
      shortName: 'Tires',
      icon: Icons.trip_origin_rounded,
      selected: true,
    ),
    _MonitorComponentOption(
      name: 'Cassette',
      shortName: 'Cassette',
      icon: Icons.settings_outlined,
      selected: true,
    ),
    _MonitorComponentOption(
      name: 'Suspension Fork',
      shortName: 'Fork',
      icon: Icons.swap_vert_rounded,
      selected: false,
    ),
  ];

  @override
  void dispose() {
    _brandController.dispose();
    _modelController.dispose();
    _mileageController.dispose();
    _weightController.dispose();
    _chainLubeController.dispose();
    _chainReplaceController.dispose();
    _brakePadsController.dispose();
    _tiresController.dispose();
    super.dispose();
  }

  void _onGoBack() {
    if (Navigator.canPop(context)) {
      Navigator.of(context).pop();
    }
  }

  double? _tryParsePositiveNum(String raw) {
    final cleaned = raw.replaceAll(',', '').trim();
    if (cleaned.isEmpty) return null;
    final parsed = double.tryParse(cleaned);
    if (parsed == null || parsed <= 0) return null;
    return parsed;
  }

  double _parseNonNegativeNum(String raw) {
    final cleaned = raw.replaceAll(',', '').trim();
    if (cleaned.isEmpty) return 0;
    final parsed = double.tryParse(cleaned) ?? 0;
    return parsed < 0 ? 0 : parsed;
  }

  Future<void> _onSaveBike() async {
    final brand = _brandController.text.trim();
    if (brand.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.redAccent,
          content: Text(
            context.l10nRead.tr(
              'Please enter bicycle brand or name',
              'Введіть бренд або назву велосипеда',
            ),
          ),
        ),
      );
      return;
    }

    final profile = context.maybeReadProfile();
    final model = _modelController.text.trim();
    final mileageInput = _parseNonNegativeNum(_mileageController.text);
    final weightInput = _tryParsePositiveNum(_weightController.text);
    final chainInput = _tryParsePositiveNum(_chainReplaceController.text);
    final padsInput = _tryParsePositiveNum(_brakePadsController.text);
    final tiresInput = _tryParsePositiveNum(_tiresController.text);

    final mileage = profile?.toMetricDistance(mileageInput) ?? mileageInput;
    final weight = weightInput != null
        ? (profile?.toMetricWeight(weightInput) ?? weightInput)
        : 13.0;
    final chainLimit = chainInput != null
        ? (profile?.toMetricDistance(chainInput) ?? chainInput)
        : 2000.0;
    final padsLimit = padsInput != null
        ? (profile?.toMetricDistance(padsInput) ?? padsInput)
        : 1500.0;
    final tiresLimit = tiresInput != null
        ? (profile?.toMetricDistance(tiresInput) ?? tiresInput)
        : 3000.0;

    final stamp = DateTime.now().microsecondsSinceEpoch;
    final builtComponents = _components.asMap().entries.map((entry) {
      final idx = entry.key;
      final opt = entry.value;
      final limit = switch (opt.shortName) {
        'Chain' => chainLimit,
        'Brake Pads' => padsLimit,
        'Tires' => tiresLimit,
        'Cassette' => 4000.0,
        _ => 1000.0,
      };
      return BikeComponent(
        id: 'comp-$stamp-$idx',
        name: opt.name,
        shortName: opt.shortName,
        icon: opt.icon,
        currentUsage: 0,
        limit: limit,
        defaultLimit: limit,
        unit: 'km',
        isTracked: opt.selected,
      );
    }).toList();

    final provider = context.read<GarageProvider>();
    final saved = await provider.addBike(
      bikeId: _draftBikeId,
      brand: brand,
      model: model,
      category: _selectedType,
      mileageKm: mileage,
      weightKg: weight,
      components: builtComponents,
      imageUrl: _uploadedImageUrl,
    );
    if (!mounted) return;
    if (saved != null) {
      _onGoBack();
    } else {
      showMutationErrorSnackBar(context, provider.mutationError);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final profile = context.maybeWatchProfile();
    final distanceUnit = profile?.distanceUnit ?? 'km';
    final weightUnit = profile?.weightUnit ?? 'kg';
    final selectedCount = _components.where((c) => c.selected).length;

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
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18.0,
                      vertical: 12.0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildHeader(l10n),
                        const SizedBox(height: 20),
                        Text(
                          l10n.tr('Bike Basic Info', 'Основна інформація'),
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 16.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildPhotoUploadCard(l10n),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _CompactInputBox(
                                label: l10n.tr('Brand / Name', 'Бренд / Назва'),
                                hintText: l10n.tr('e.g. Trek', 'напр.: Trek'),
                                controller: _brandController,
                                trailing: const Icon(
                                  Icons.manage_accounts_outlined,
                                  color: AppColors.textSecondary,
                                  size: 18,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _CompactInputBox(
                                label: l10n.tr('Model', 'Модель'),
                                hintText: l10n.tr(
                                  'e.g. Marlin 7',
                                  'напр.: Marlin 7',
                                ),
                                controller: _modelController,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(child: _buildBikeTypeField(l10n)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _CompactInputBox(
                                label: l10n.tr(
                                  'Initial Mileage ($distanceUnit)',
                                  'Початковий пробіг ($distanceUnit)',
                                ),
                                hintText: '0',
                                controller: _mileageController,
                                keyboardType: TextInputType.number,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _CompactInputBox(
                          label: l10n.tr(
                            'WEIGHT IN ${weightUnit.toUpperCase()}',
                            'ВАГА (${weightUnit.toUpperCase()})',
                          ),
                          hintText: (profile?.convertWeight(13.8) ?? 13.8)
                              .toStringAsFixed(1),
                          controller: _weightController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.tr(
                            'Bike types: MTB, Road, Gravel, City',
                            'Типи: MTB, Road, Gravel, City',
                          ),
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 11.5,
                          ),
                        ),
                        const SizedBox(height: 22),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              l10n.tr(
                                'Select Components to Monitor',
                                'Компоненти для відстеження',
                              ),
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 16.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF172C1C),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFF284D31),
                                  width: 1.0,
                                ),
                              ),
                              child: Text(
                                '$selectedCount / ${_components.length}',
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _buildComponentsCard(),
                        const SizedBox(height: 22),
                        Text(
                          l10n.tr(
                            'Service Interval Limits',
                            'Сервісні інтервали',
                          ),
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 16.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _LimitInputBox(
                                label: l10n.tr(
                                  'Chain lube limit',
                                  'Інтервал змащення ланцюга',
                                ),
                                hintText: _formatInt(
                                  (profile?.convertDistance(150) ?? 150)
                                      .round(),
                                ),
                                controller: _chainLubeController,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _LimitInputBox(
                                label: l10n.tr(
                                  'Chain replace limit',
                                  'Заміна ланцюга',
                                ),
                                hintText: _formatInt(
                                  (profile?.convertDistance(2000) ?? 2000)
                                      .round(),
                                ),
                                controller: _chainReplaceController,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _LimitInputBox(
                                label: l10n.tr(
                                  'Brake pads limit',
                                  'Гальмівні колодки',
                                ),
                                hintText: _formatInt(
                                  (profile?.convertDistance(1500) ?? 1500)
                                      .round(),
                                ),
                                controller: _brakePadsController,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _LimitInputBox(
                                label: l10n.tr('Tires limit', 'Ресурс покришок'),
                                hintText: _formatInt(
                                  (profile?.convertDistance(3000) ?? 3000)
                                      .round(),
                                ),
                                controller: _tiresController,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
                  child: PrimaryButton(
                    text: l10n.tr(
                      'Save Bicycle & Components',
                      'Зберегти велосипед і компоненти',
                    ),
                    isLoading: context.watch<GarageProvider>().isSaving ||
                        context.watch<MediaStorageProvider>().isUploading,
                    onPressed: _onSaveBike,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(AppLocalizations l10n) {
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
        Text(
          l10n.tr('Add New Bicycle', 'Новий велосипед'),
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 21,
            fontWeight: FontWeight.bold,
            letterSpacing: -0.3,
          ),
        ),
      ],
    );
  }

  Future<void> _pickAndUploadBikePhoto() async {
    final picked = await pickImageFromGalleryOrCamera(
      context,
      title: context.l10nRead.tr('Add Bike Photo', 'Додати фото велосипеда'),
    );
    if (picked == null || !mounted) return;

    final storage = context.read<MediaStorageProvider>();
    final url = await storage.uploadBikePhoto(
      bikeId: _draftBikeId,
      file: File(picked.path),
    );
    if (!mounted) return;

    if (url != null) {
      setState(() {
        _uploadedImageUrl = url;
      });
    } else {
      showMutationErrorSnackBar(context, storage.errorMessage);
    }
  }

  Widget _buildPhotoUploadCard(AppLocalizations l10n) {
    final storage = context.watch<MediaStorageProvider>();
    final isUploading = storage.isUploading;

    return Material(
      color: const Color(0xFF132116),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: isUploading ? null : _pickAndUploadBikePhoto,
        borderRadius: BorderRadius.circular(18),
        child: CustomPaint(
          painter: _DashedBorderPainter(
            color: const Color(0xFF2B4B33),
            radius: 18,
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    width: 46,
                    height: 46,
                    child: isUploading
                        ? const ColoredBox(
                            color: Color(0xFF1D3122),
                            child: Center(
                              child: SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          )
                        : BikeImageDisplay(
                            imageUrl: _uploadedImageUrl,
                            fallback: const ColoredBox(
                              color: Color(0xFF1D3122),
                              child: Icon(
                                Icons.add_rounded,
                                color: AppColors.primary,
                                size: 24,
                              ),
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isUploading
                            ? l10n.tr(
                                'Uploading Photo (${(storage.progress * 100).round()}%)...',
                                'Завантаження фото (${(storage.progress * 100).round()}%)...',
                              )
                            : (_uploadedImageUrl != null
                                ? l10n.tr(
                                    'Bike Photo Attached',
                                    'Фото велосипеда додано',
                                  )
                                : l10n.tr(
                                    'Add Bike Photo',
                                    'Додати фото велосипеда',
                                  )),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _uploadedImageUrl != null
                            ? l10n.tr(
                                'Tap to replace image in Cloud Storage',
                                'Натисніть, щоб замінити зображення',
                              )
                            : l10n.tr(
                                'Optional · Choose from gallery or camera',
                                'Необов’язково · Обрати з галереї чи камери',
                              ),
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBikeTypeField(AppLocalizations l10n) {
    const types = ['MTB', 'Road', 'Gravel', 'City'];
    return GestureDetector(
      onTap: () async {
        final chosen = await showOptionPickerSheet<String>(
          context: context,
          title: l10n.tr('Select Bike Type', 'Оберіть тип велосипеда'),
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
              l10n.tr('Bike Type', 'Тип велосипеда'),
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 5),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _selectedType,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: AppColors.textSecondary,
                  size: 20,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComponentsCard() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF141915),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF232B25), width: 1.0),
      ),
      child: Column(
        children: [
          for (int i = 0; i < _components.length; i++) ...[
            InkWell(
              onTap: () {
                setState(() {
                  _components[i].selected = !_components[i].selected;
                });
              },
              borderRadius: BorderRadius.vertical(
                top: i == 0 ? const Radius.circular(18) : Radius.zero,
                bottom: i == _components.length - 1
                    ? const Radius.circular(18)
                    : Radius.zero,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: _components[i].selected
                            ? AppColors.primary
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: _components[i].selected
                              ? AppColors.primary
                              : const Color(0xFF5A655D),
                          width: 1.5,
                        ),
                      ),
                      child: _components[i].selected
                          ? const Icon(
                              Icons.check_rounded,
                              color: Colors.black,
                              size: 16,
                            )
                          : null,
                    ),
                    const SizedBox(width: 14),
                    Text(
                      _components[i].name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (i < _components.length - 1)
              const Divider(
                height: 1,
                thickness: 1,
                color: Color(0xFF1E2620),
              ),
          ],
        ],
      ),
    );
  }
}

class _MonitorComponentOption {
  final String name;
  final String shortName;
  final IconData icon;
  bool selected;

  _MonitorComponentOption({
    required this.name,
    required this.shortName,
    required this.icon,
    required this.selected,
  });
}

class _CompactInputBox extends StatelessWidget {
  final String label;
  final String? hintText;
  final TextEditingController controller;
  final Widget? trailing;
  final TextInputType keyboardType;

  const _CompactInputBox({
    required this.label,
    this.hintText,
    required this.controller,
    this.trailing,
    this.keyboardType = TextInputType.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF141915),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF242D26), width: 1.0),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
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
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 2),
                    border: InputBorder.none,
                    hintText: hintText,
                    hintStyle: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing!,
          ],
        ],
      ),
    );
  }
}

class _LimitInputBox extends StatelessWidget {
  final String label;
  final String? hintText;
  final TextEditingController controller;

  const _LimitInputBox({
    required this.label,
    this.hintText,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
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
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                  cursorColor: AppColors.primary,
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                    hintText: hintText,
                    hintStyle: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
              Text(
                context.maybeWatchProfile()?.distanceUnit ?? 'km',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  final Color color;
  final double radius;

  const _DashedBorderPainter({
    required this.color,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    const dashWidth = 6.0;
    const dashSpace = 4.0;
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final next = (distance + dashWidth).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashWidth + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.radius != radius;
  }
}
