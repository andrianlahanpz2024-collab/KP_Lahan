import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/primary_button.dart';
import '../../models/bike_diary_models.dart';
import '../../providers/garage_provider.dart';

/// Модальне вікно керування відстежуваними компонентами (Create / Toggle / Delete Components)
class TrackedComponentsSheet extends StatefulWidget {
  final String? bikeId;

  const TrackedComponentsSheet({
    super.key,
    this.bikeId,
  });

  static Future<void> show(
    BuildContext context, {
    String? bikeId,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF121713),
      barrierColor: Colors.black.withValues(alpha: 0.72),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => TrackedComponentsSheet(bikeId: bikeId),
    );
  }

  @override
  State<TrackedComponentsSheet> createState() => _TrackedComponentsSheetState();
}

class _TrackedComponentsSheetState extends State<TrackedComponentsSheet> {
  final TextEditingController _customNameController = TextEditingController();
  final TextEditingController _lifespanController =
      TextEditingController(text: '0');

  late String _bikeId;
  late String _bikeName;
  late List<BikeComponent> _items;

  bool get _canAddCustomPart =>
      _customNameController.text.trim().isNotEmpty &&
      _lifespanController.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    final bike = context.read<GarageProvider>().getBikeById(widget.bikeId);
    _bikeId = bike?.id ?? '';
    _bikeName = bike?.fullName ?? 'Trek Marlin 7';
    _items = List<BikeComponent>.from(bike?.components ?? const []);
    _customNameController.addListener(_onInputChanged);
    _lifespanController.addListener(_onInputChanged);
  }

  void _onInputChanged() {
    setState(() {});
  }

  @override
  void dispose() {
    _customNameController.removeListener(_onInputChanged);
    _lifespanController.removeListener(_onInputChanged);
    _customNameController.dispose();
    _lifespanController.dispose();
    super.dispose();
  }

  void _addCustomComponent() {
    final name = _customNameController.text.trim();
    if (name.isEmpty) return;

    final rawLimit = double.tryParse(
          _lifespanController.text.replaceAll(',', '').trim(),
        ) ??
        0;
    final effectiveLimit = rawLimit > 0 ? rawLimit : 2000.0;

    setState(() {
      _items.add(
        BikeComponent(
          id: 'comp-custom-${DateTime.now().microsecondsSinceEpoch}',
          name: name,
          shortName: name,
          icon: Icons.build_circle_outlined,
          currentUsage: 0,
          limit: effectiveLimit,
          defaultLimit: effectiveLimit,
          isTracked: true,
          isCustom: true,
        ),
      );
      _customNameController.clear();
      _lifespanController.text = '0';
    });
  }

  void _saveAndClose() {
    if (_bikeId.isNotEmpty) {
      context.read<GarageProvider>().updateTrackedComponents(
        bikeId: _bikeId,
        updatedComponents: _items,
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
                const Text(
                  'Tracked Components',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.3,
                  ),
                ),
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
            const SizedBox(height: 6),
            Text(
              'Select which parts to monitor on $_bikeName or add custom components.',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 16),
            _buildComponentsList(),
            const SizedBox(height: 18),
            const Text(
              'Add Custom Component',
              style: TextStyle(
                color: Colors.white,
                fontSize: 15.5,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            _buildCustomNameInput(),
            const SizedBox(height: 10),
            _buildLifespanInput(),
            const SizedBox(height: 14),
            _buildAddCustomPartButton(),
            const SizedBox(height: 12),
            PrimaryButton(
              text: 'Save & Update List',
              onPressed: _saveAndClose,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComponentsList() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF141915),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF232B25), width: 1.0),
      ),
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: _items.length,
        separatorBuilder: (_, _) => const Divider(
          height: 1,
          thickness: 1,
          color: Color(0xFF1E2620),
        ),
        itemBuilder: (context, i) {
          final item = _items[i];
          return InkWell(
            onTap: () {
              setState(() {
                _items[i] = item.copyWith(isTracked: !item.isTracked);
              });
            },
            borderRadius: BorderRadius.vertical(
              top: i == 0 ? const Radius.circular(18) : Radius.zero,
              bottom:
                  i == _items.length - 1 ? const Radius.circular(18) : Radius.zero,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 15,
                vertical: 11,
              ),
              child: Row(
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color:
                          item.isTracked ? AppColors.primary : Colors.transparent,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: item.isTracked
                            ? AppColors.primary
                            : const Color(0xFF5A655D),
                        width: 1.5,
                      ),
                    ),
                    child: item.isTracked
                        ? const Icon(
                            Icons.check_rounded,
                            color: Colors.black,
                            size: 16,
                          )
                        : null,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          item.isTracked ? 'Active' : 'Tap to track',
                          style: TextStyle(
                            color: item.isTracked
                                ? AppColors.primary
                                : AppColors.textSecondary,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (item.isCustom)
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: Color(0xFFFF5A5A),
                        size: 18,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () {
                        setState(() {
                          _items.removeAt(i);
                        });
                      },
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCustomNameInput() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: const Color(0xFF141915),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF242D26), width: 1.0),
      ),
      child: TextField(
        controller: _customNameController,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 14,
        ),
        cursorColor: AppColors.primary,
        decoration: const InputDecoration(
          isDense: true,
          contentPadding: EdgeInsets.zero,
          border: InputBorder.none,
          hintText: 'e.g. Dropper Post, Pedals, Handlebar tape',
          hintStyle: TextStyle(
            color: AppColors.textMuted,
            fontSize: 13.5,
          ),
        ),
      ),
    );
  }

  Widget _buildLifespanInput() {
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
          const Text(
            'Default lifespan (km)',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 3),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _lifespanController,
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
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAddCustomPartButton() {
    final enabled = _canAddCustomPart;
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: OutlinedButton.icon(
        onPressed: enabled ? _addCustomComponent : null,
        style: OutlinedButton.styleFrom(
          backgroundColor:
              enabled ? const Color(0xFF132217) : const Color(0xFF141815),
          disabledBackgroundColor: const Color(0xFF141815),
          foregroundColor: AppColors.primary,
          disabledForegroundColor: AppColors.textMuted,
          side: BorderSide(
            color: enabled
                ? const Color(0xFF2E5B39)
                : const Color(0xFF232B25),
            width: 1.1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
          ),
        ),
        icon: const Icon(Icons.add_rounded, size: 19),
        label: const Text(
          'Add Custom Part',
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
