import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/option_picker_sheet.dart';
import '../../core/widgets/primary_button.dart';
import '../../models/bike_diary_models.dart';
import '../../providers/garage_provider.dart';

/// Екран створення нового велосипеда (Create Bike + Components)
class AddBikeScreen extends StatefulWidget {
  const AddBikeScreen({super.key});

  @override
  State<AddBikeScreen> createState() => _AddBikeScreenState();
}

class _AddBikeScreenState extends State<AddBikeScreen> {
  final TextEditingController _brandController =
      TextEditingController(text: 'Trek');
  final TextEditingController _modelController =
      TextEditingController(text: 'Marlin 7');
  final TextEditingController _mileageController =
      TextEditingController(text: '0');
  final TextEditingController _weightController =
      TextEditingController(text: '13.8');
  final TextEditingController _chainLubeController =
      TextEditingController(text: '150');
  final TextEditingController _chainReplaceController =
      TextEditingController(text: '2,000');
  final TextEditingController _brakePadsController =
      TextEditingController(text: '1,500');
  final TextEditingController _tiresController =
      TextEditingController(text: '3,000');

  String _selectedType = 'MTB';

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

  double _parseNum(String raw, double fallback) {
    final cleaned = raw.replaceAll(',', '').trim();
    return double.tryParse(cleaned) ?? fallback;
  }

  void _onSaveBike() {
    final brand = _brandController.text.trim();
    if (brand.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.redAccent,
          content: Text('Please enter bicycle brand or name'),
        ),
      );
      return;
    }

    final model = _modelController.text.trim();
    final mileage = _parseNum(_mileageController.text, 0);
    final weight = _parseNum(_weightController.text, 13.0);
    final chainLimit = _parseNum(_chainReplaceController.text, 2000);
    final padsLimit = _parseNum(_brakePadsController.text, 1500);
    final tiresLimit = _parseNum(_tiresController.text, 3000);

    final stamp = DateTime.now().microsecondsSinceEpoch;
    final builtComponents = _components.asMap().entries.map((entry) {
      final idx = entry.key;
      final opt = entry.value;
      final limit = switch (opt.shortName) {
        'Chain' => chainLimit,
        'Brake Pads' => padsLimit,
        'Tires' => tiresLimit,
        'Cassette' => 4000.0,
        _ => 50.0,
      };
      return BikeComponent(
        id: 'comp-$stamp-$idx',
        name: opt.name,
        shortName: opt.shortName,
        icon: opt.icon,
        currentUsage: 0,
        limit: limit,
        defaultLimit: limit,
        unit: opt.shortName == 'Fork' ? 'hours' : 'km',
        isTracked: opt.selected,
      );
    }).toList();

    context.read<GarageProvider>().addBike(
      brand: brand,
      model: model,
      category: _selectedType,
      mileageKm: mileage,
      weightKg: weight,
      components: builtComponents,
    );

    _onGoBack();
  }

  @override
  Widget build(BuildContext context) {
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
                        _buildHeader(),
                        const SizedBox(height: 20),
                        const Text(
                          'Bike Basic Info',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 16.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildPhotoUploadCard(),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _CompactInputBox(
                                label: 'Brand / Name',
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
                                label: 'Model',
                                controller: _modelController,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(child: _buildBikeTypeField()),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _CompactInputBox(
                                label: 'Initial Mileage (km)',
                                controller: _mileageController,
                                keyboardType: TextInputType.number,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _CompactInputBox(
                          label: 'WEIGHT IN KG',
                          controller: _weightController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Bike types: MTB, Road, Gravel, City',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 11.5,
                          ),
                        ),
                        const SizedBox(height: 22),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Select Components to Monitor',
                              style: TextStyle(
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
                        const Text(
                          'Service Interval Limits',
                          style: TextStyle(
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
                                label: 'Chain lube limit',
                                controller: _chainLubeController,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _LimitInputBox(
                                label: 'Chain replace limit',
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
                                label: 'Brake pads limit',
                                controller: _brakePadsController,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _LimitInputBox(
                                label: 'Tires limit',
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
                    text: 'Save Bicycle & Components',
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
        const Text(
          'Add New Bicycle',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 21,
            fontWeight: FontWeight.bold,
            letterSpacing: -0.3,
          ),
        ),
      ],
    );
  }

  Widget _buildPhotoUploadCard() {
    return Material(
      color: const Color(0xFF132116),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: () {},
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
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1D3122),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.add_rounded,
                    color: AppColors.primary,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Add Bike Photo',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Optional · Choose from gallery or camera',
                        style: TextStyle(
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

  Widget _buildBikeTypeField() {
    const types = ['MTB', 'Road', 'Gravel', 'City'];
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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF141915),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF242D26), width: 1.0),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Bike Type',
              style: TextStyle(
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
  final TextEditingController controller;
  final Widget? trailing;
  final TextInputType keyboardType;

  const _CompactInputBox({
    required this.label,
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
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 2),
                    border: InputBorder.none,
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
  final TextEditingController controller;

  const _LimitInputBox({
    required this.label,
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
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                  ),
                ),
              ),
              const Text(
                'km',
                style: TextStyle(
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
