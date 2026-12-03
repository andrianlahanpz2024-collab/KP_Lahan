import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/option_picker_sheet.dart';
import '../../providers/garage_provider.dart';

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

  @override
  void initState() {
    super.initState();
    final bike = context.read<GarageProvider>().getBikeById(widget.bikeId);
    _bikeId = bike?.id ?? '';
    _nameController =
        TextEditingController(text: bike?.fullName ?? 'Trek Marlin 7');
    _weightController = TextEditingController(
      text: bike != null ? bike.weightKg.toStringAsFixed(1) : '13.8',
    );
    _mileageController = TextEditingController(
      text: bike != null ? '${bike.mileageKm.round()} km' : '2,418 km',
    );
    _descriptionController = TextEditingController(
      text: bike?.description ??
          'Primary trail and commute mountain bike. Tubeless setup.',
    );
    _selectedType = bike?.typeLabel ?? 'Hardtail MTB';
    _isActive = bike?.isActive ?? true;
    _imageAsset = bike?.imageAsset;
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

  void _onSave() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.redAccent,
          content: Text('Bike name cannot be empty'),
        ),
      );
      return;
    }

    final weight = double.tryParse(_weightController.text.trim()) ?? 13.8;
    final mileageRaw =
        _mileageController.text.replaceAll(RegExp(r'[^0-9.]'), '');
    final mileage = double.tryParse(mileageRaw) ?? 0;

    if (_bikeId.isNotEmpty) {
      context.read<GarageProvider>().updateBike(
        bikeId: _bikeId,
        fullName: name,
        typeLabel: _selectedType,
        weightKg: weight,
        mileageKm: mileage,
        description: _descriptionController.text.trim(),
        isActive: _isActive,
      );
    }
    _onGoBack();
  }

  Future<void> _onDeletePressed() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF151A16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFF28322B)),
        ),
        title: const Text(
          'Delete Bicycle?',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'This will remove the bicycle and its service entries from your garage.',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13.5),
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
        context.read<GarageProvider>().deleteBike(_bikeId);
      }
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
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
                          label: 'BIKE NAME',
                          controller: _nameController,
                        ),
                        const SizedBox(height: 14),
                        _buildTypeSelector(),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _buildLabeledField(
                                label: 'WEIGHT IN KG',
                                controller: _weightController,
                                keyboardType: const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildLabeledField(
                                label: 'TOTAL INITIAL MILEAGE',
                                controller: _mileageController,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _buildLabeledField(
                          label: 'DESCRIPTION',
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
                              const Text(
                                'Set as Active Bike',
                                style: TextStyle(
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
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.delete_outline_rounded,
                            color: Color(0xFFE85A45),
                            size: 19,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Delete Bicycle',
                            style: TextStyle(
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
        const Expanded(
          child: Text(
            'Edit Bike',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 21,
              fontWeight: FontWeight.bold,
              letterSpacing: -0.3,
            ),
          ),
        ),
        TextButton(
          onPressed: _onSave,
          child: const Text(
            'Save',
            style: TextStyle(
              color: AppColors.primary,
              fontSize: 15.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPhotoBanner() {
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
          if (_imageAsset != null)
            Image.asset(_imageAsset!, fit: BoxFit.cover)
          else
            const Center(
              child: Icon(
                Icons.directions_bike_rounded,
                size: 64,
                color: Color(0xFF425446),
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
                onTap: () {},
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
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.photo_camera_outlined,
                        color: AppColors.primary,
                        size: 15,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Change Photo',
                        style: TextStyle(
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
                  '$_selectedType · ${_weightController.text} kg',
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
          title: 'Select Bike Type',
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
                  const Text(
                    'BIKE TYPE',
                    style: TextStyle(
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
