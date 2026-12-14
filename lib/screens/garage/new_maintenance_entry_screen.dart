import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/option_picker_sheet.dart';
import '../../core/widgets/sync_error_banner.dart';
import '../../l10n/app_localizations.dart';
import '../../models/bike_diary_models.dart';
import '../../providers/garage_provider.dart';
import '../../repositories/bike_diary_store.dart';

/// Екран створення та редагування запису обслуговування (список компонентів та вибір виду робіт)
class NewMaintenanceEntryScreen extends StatefulWidget {
  final String? bikeId;
  final String? initialComponent;
  final String? initialComponentId;
  final ServiceEntry? existingEntry;

  const NewMaintenanceEntryScreen({
    super.key,
    this.bikeId,
    this.initialComponent,
    this.initialComponentId,
    this.existingEntry,
  });

  @override
  State<NewMaintenanceEntryScreen> createState() =>
      _NewMaintenanceEntryScreenState();
}

class _NewMaintenanceEntryScreenState extends State<NewMaintenanceEntryScreen> {
  late final TextEditingController _costController;
  late final TextEditingController _notesController;
  late final TextEditingController _customWorkTypeController;
  final FocusNode _customWorkTypeFocusNode = FocusNode();

  late String _bikeId;
  late String _bikeName;
  late String _selectedComponent;
  String? _selectedComponentId;
  late String _selectedWorkType;
  late String _dateLabel;
  late bool _resetCounter;
  String? _customWorkTypeError;

  static const String _otherWorkType = 'Other';
  static const List<String> _standardWorkTypes = [
    'Cleaning & Lube',
    'Adjustment',
    'Part Replacement',
    'Complete Overhaul',
  ];

  static const List<String> _defaultComponents = [
    'Chain',
    'Brake Pads',
    'Cassette',
    'Tires',
    'Fork',
    'Other',
  ];

  bool get _isEditing => widget.existingEntry != null;

  @override
  void initState() {
    super.initState();
    final bike = context.read<GarageProvider>().getBikeById(
      widget.existingEntry?.bikeId ?? widget.bikeId,
    );
    _bikeId = bike?.id ?? '';
    _bikeName = bike?.fullName ?? 'Trek Marlin 7';

    final existing = widget.existingEntry;
    if (existing != null) {
      _selectedComponent = existing.componentShortName;
      _selectedComponentId = existing.componentId.isNotEmpty
          ? existing.componentId
          : BikeDiaryStore.resolveComponentInBike(
              bike,
              componentShortName: existing.componentShortName,
            )?.id;
      if (_standardWorkTypes.contains(existing.workType)) {
        _selectedWorkType = existing.workType;
        _customWorkTypeController = TextEditingController();
      } else {
        _selectedWorkType = _otherWorkType;
        _customWorkTypeController = TextEditingController(
          text: existing.workType == _otherWorkType ? '' : existing.workType,
        );
      }
      _dateLabel = existing.dateLabel;
      _resetCounter = existing.resetCounter;
      _costController =
          TextEditingController(text: '\$${existing.cost.toStringAsFixed(2)}');
      _notesController = TextEditingController(text: existing.notes);
    } else {
      _selectedComponent = widget.initialComponent ?? 'Chain';
      _selectedComponentId =
          (widget.initialComponentId != null &&
                  widget.initialComponentId!.isNotEmpty)
              ? widget.initialComponentId
              : BikeDiaryStore.resolveComponentInBike(
                  bike,
                  componentShortName: _selectedComponent,
                )?.id;
      _selectedWorkType = _standardWorkTypes.first;
      _customWorkTypeController = TextEditingController();
      _dateLabel = _formatDateLabel(DateTime.now());
      _resetCounter = true;
      _costController = TextEditingController();
      _notesController = TextEditingController();
    }
  }

  String _formatDateLabel(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[date.month - 1]} ${date.day.toString().padLeft(2, '0')}, ${date.year}';
  }

  @override
  void dispose() {
    _costController.dispose();
    _notesController.dispose();
    _customWorkTypeController.dispose();
    _customWorkTypeFocusNode.dispose();
    super.dispose();
  }

  void _onGoBack() {
    if (Navigator.canPop(context)) {
      Navigator.of(context).pop();
    }
  }

  List<OptionPickerItem<String>> _buildComponentOptions() {
    final bike = context.read<GarageProvider>().getBikeById(_bikeId);
    final ordered = <String>{
      if (bike != null) ...bike.components.map((c) => c.shortName),
      ..._defaultComponents,
      _selectedComponent,
    };

    return ordered.map((name) {
      IconData icon;
      switch (name) {
        case 'Chain':
          icon = Icons.link_rounded;
        case 'Brake Pads':
          icon = Icons.album_outlined;
        case 'Cassette':
          icon = Icons.settings_outlined;
        case 'Tires':
          icon = Icons.trip_origin_rounded;
        case 'Fork':
          icon = Icons.swap_vert_rounded;
        default:
          icon = Icons.build_circle_outlined;
      }
      return OptionPickerItem<String>(
        value: name,
        label: name,
        icon: icon,
      );
    }).toList();
  }

  Future<void> _pickComponent() async {
    final l10n = context.l10nRead;
    final chosen = await showOptionPickerSheet<String>(
      context: context,
      title: l10n.tr('Select Component', 'Оберіть компонент'),
      items: _buildComponentOptions(),
      selectedValue: _selectedComponent,
    );
    if (chosen != null && mounted) {
      final bike = context.read<GarageProvider>().getBikeById(_bikeId);
      setState(() {
        _selectedComponent = chosen;
        _selectedComponentId = BikeDiaryStore.resolveComponentInBike(
          bike,
          componentShortName: chosen,
        )?.id;
      });
    }
  }

  Future<void> _pickServiceDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(2026, 10, 12),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null && mounted) {
      const months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];
      setState(() {
        _dateLabel =
            '${months[picked.month - 1]} ${picked.day.toString().padLeft(2, '0')}, ${picked.year}';
      });
    }
  }

  Future<void> _onSave() async {
    final resolvedWorkType = _selectedWorkType == _otherWorkType
        ? _customWorkTypeController.text.trim()
        : _selectedWorkType;
    if (resolvedWorkType.isEmpty) {
      setState(() {
        _customWorkTypeError = context.l10nRead.tr(
          'Please enter custom work type',
          'Введіть свій тип робіт',
        );
      });
      _customWorkTypeFocusNode.requestFocus();
      return;
    }

    final cleanedCost =
        _costController.text.replaceAll(RegExp(r'[^0-9.]'), '');
    final cost = double.tryParse(cleanedCost) ?? 0.0;

    final provider = context.read<GarageProvider>();
    bool ok = true;
    if (_isEditing) {
      ok = await provider.updateServiceLog(
        entryId: widget.existingEntry!.id,
        componentShortName: _selectedComponent,
        componentId: _selectedComponentId,
        workType: resolvedWorkType,
        cost: cost,
        notes: _notesController.text,
        resetWearCounter: _resetCounter,
      );
    } else if (_bikeId.isNotEmpty) {
      ok = await provider.addServiceLog(
        bikeId: _bikeId,
        componentShortName: _selectedComponent,
        componentId: _selectedComponentId,
        workType: resolvedWorkType,
        cost: cost,
        notes: _notesController.text,
        resetWearCounter: _resetCounter,
        dateLabel: _dateLabel,
      );
    }
    if (!mounted) return;
    if (ok) {
      _onGoBack();
    } else {
      showMutationErrorSnackBar(context, provider.mutationError);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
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
                        const SizedBox(height: 18),
                        Text(
                          l10n.tr('Service $_bikeName', 'ТО: $_bikeName'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.tr(
                            'Record work performed and keep component wear accurate.',
                            'Запишіть виконані роботи для точного обліку зносу.',
                          ),
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _buildComponentSelector(l10n),
                        const SizedBox(height: 18),
                        Text(
                          l10n.tr('WORK TYPE', 'ТИП РОБІТ'),
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [..._standardWorkTypes, _otherWorkType]
                              .map((type) {
                            final isSelected = type == _selectedWorkType;
                            return GestureDetector(
                              onTap: () {
                                setState(() {
                                  _selectedWorkType = type;
                                  _customWorkTypeError = null;
                                });
                                if (type == _otherWorkType) {
                                  _customWorkTypeFocusNode.requestFocus();
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? const Color(0xFF142D1A)
                                      : const Color(0xFF151916),
                                  borderRadius: BorderRadius.circular(22),
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.primary
                                        : const Color(0xFF252D27),
                                    width: isSelected ? 1.3 : 1.0,
                                  ),
                                ),
                                child: Text(
                                  l10n.workTypeLabel(type),
                                  style: TextStyle(
                                    color: isSelected
                                        ? AppColors.primary
                                        : const Color(0xFFA7B1A9),
                                    fontSize: 13,
                                    fontWeight: isSelected
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        if (_selectedWorkType == _otherWorkType) ...[
                          const SizedBox(height: 12),
                          _buildCustomWorkTypeField(l10n),
                        ],
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(child: _buildDateCard(l10n)),
                            const SizedBox(width: 12),
                            Expanded(child: _buildCostCard(l10n)),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _buildResetToggleCard(l10n),
                        const SizedBox(height: 16),
                        _buildNotesField(l10n),
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF141815),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: const Color(0xFF222A24),
                              width: 1.0,
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.check_rounded,
                                color: AppColors.primary,
                                size: 17,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  _resetCounter
                                      ? l10n.tr(
                                          'This entry will be added to Service Log and the $_selectedComponent counter will restart.',
                                          'Запис буде додано до журналу ТО, а лічильник "$_selectedComponent" обнулиться.',
                                        )
                                      : l10n.tr(
                                          'This entry will be saved in Service Log.',
                                          'Запис буде збережено у журналі обслуговування.',
                                        ),
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 12,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
                  child: SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton.icon(
                      onPressed: context.watch<GarageProvider>().isSaving
                          ? null
                          : _onSave,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.black,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                      ),
                      icon: const Icon(Icons.check_rounded, size: 20),
                      label: Text(
                        _isEditing
                            ? l10n.tr(
                                'Update Service Entry',
                                'Оновити запис ТО',
                              )
                            : l10n.tr(
                                'Save & Reset Wear',
                                'Зберегти та скинути знос',
                              ),
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                        ),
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
                Icons.close_rounded,
                color: AppColors.textPrimary,
                size: 20,
              ),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            _isEditing
                ? l10n.tr('Edit Maintenance Entry', 'Редагувати запис ТО')
                : l10n.tr('New Maintenance Entry', 'Новий запис ТО'),
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 21,
              fontWeight: FontWeight.bold,
              letterSpacing: -0.3,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildComponentSelector(AppLocalizations l10n) {
    return Material(
      color: const Color(0xFF141815),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: _pickComponent,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF232B25), width: 1.0),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.tr('SELECT COMPONENT', 'ОБЕРІТЬ КОМПОНЕНТ'),
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      _selectedComponent,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      l10n.tr(
                        'Tap to choose from component list',
                        'Натисніть, щоб вибрати зі списку',
                      ),
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                color: AppColors.textSecondary,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDateCard(AppLocalizations l10n) {
    return GestureDetector(
      onTap: _pickServiceDate,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF141815),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF232B25), width: 1.0),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.tr('SERVICE DATE', 'ДАТА ТО'),
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 10,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    _dateLabel,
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
              Icons.calendar_today_outlined,
              color: AppColors.textSecondary,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCostCard(AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF141815),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF232B25), width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.tr('COST / EXPENSE', 'ВАРТІСТЬ / ВИТРАТИ'),
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 10,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 3),
          TextField(
            controller: _costController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14.5,
              fontWeight: FontWeight.w500,
            ),
            cursorColor: AppColors.primary,
            decoration: const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.symmetric(vertical: 2),
              border: InputBorder.none,
              hintText: r'$0.00',
              hintStyle: TextStyle(
                color: AppColors.textMuted,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResetToggleCard(AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF132217),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF26452E), width: 1.0),
      ),
      child: Row(
        children: [
          Switch(
            value: _resetCounter,
            onChanged: (val) {
              setState(() {
                _resetCounter = val;
              });
            },
            activeThumbColor: const Color(0xFF0E1610),
            activeTrackColor: AppColors.primary,
            inactiveThumbColor: AppColors.textSecondary,
            inactiveTrackColor: const Color(0xFF253027),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l10n.tr(
                'Reset component wear counter to 100%',
                'Скинути лічильник зносу компонента до 100%',
              ),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomWorkTypeField(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF141815),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _customWorkTypeError != null
                  ? const Color(0xFFFF5A5A)
                  : const Color(0xFF2B5536),
              width: 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.tr('CUSTOM WORK TYPE', 'ВЛАСНИЙ ТИП РОБІТ'),
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10.5,
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _customWorkTypeController,
                focusNode: _customWorkTypeFocusNode,
                onChanged: (_) {
                  if (_customWorkTypeError != null) {
                    setState(() => _customWorkTypeError = null);
                  }
                },
                style: const TextStyle(color: Colors.white, fontSize: 14),
                cursorColor: AppColors.primary,
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                  border: InputBorder.none,
                  hintText: l10n.tr(
                    'e.g. Wheel Truing, Chain Waxing',
                    'напр.: Правка колеса, Воскування ланцюга',
                  ),
                  hintStyle: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_customWorkTypeError != null) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              _customWorkTypeError!,
              style: const TextStyle(
                color: Color(0xFFFF5A5A),
                fontSize: 11.5,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildNotesField(AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF141815),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF232B25), width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.tr('MECHANIC / WORKSHOP NOTES', 'НОТАТКИ МАЙСТРА / СЕРВІСУ'),
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 10.5,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _notesController,
            maxLines: 3,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              height: 1.4,
            ),
            cursorColor: AppColors.primary,
            decoration: InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.zero,
              border: InputBorder.none,
              hintText: l10n.tr(
                'Optional maintenance or workshop notes',
                'Необов’язкові нотатки про ТО',
              ),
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
