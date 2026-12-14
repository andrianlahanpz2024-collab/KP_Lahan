import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/bike_image_display.dart';
import '../../core/widgets/option_picker_sheet.dart';
import '../../core/widgets/sync_error_banner.dart';
import '../../l10n/app_localizations.dart';
import '../../models/bike_diary_models.dart';
import '../../providers/garage_provider.dart';
import '../../providers/profile_provider.dart';
import 'component_service_limit_sheet.dart';
import 'edit_bike_screen.dart';
import 'new_maintenance_entry_screen.dart';
import 'service_log_screen.dart';
import 'tracked_components_sheet.dart';

/// Екран стану компонентів та характеристик велосипеда з CustomScrollView і SliverList
class BikeHealthScreen extends StatefulWidget {
  final String? bikeId;
  final String? initialComponentId;

  const BikeHealthScreen({
    super.key,
    this.bikeId,
    this.initialComponentId,
  });

  @override
  State<BikeHealthScreen> createState() => _BikeHealthScreenState();
}

class _BikeHealthScreenState extends State<BikeHealthScreen> {
  bool _openedInitialComponent = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialComponentId != null &&
        widget.initialComponentId!.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _openInitialComponentSheet();
      });
    }
  }

  void _openInitialComponentSheet() {
    if (!mounted || _openedInitialComponent) return;
    final targetId = widget.initialComponentId;
    if (targetId == null || targetId.isEmpty) return;

    final provider = context.read<GarageProvider>();
    final bike = provider.getBikeById(widget.bikeId);
    if (bike == null) return;
    final comp = bike.components.where((c) => c.id == targetId).firstOrNull;
    if (comp == null) return;

    _openedInitialComponent = true;
    _openComponentLimitSheet(context, bike.id, comp);
  }

  void _openComponentLimitSheet(
    BuildContext context,
    String bikeId,
    BikeComponent component,
  ) {
    final p = context.maybeReadProfile();
    final usage = (p?.convertComponentValue(
              component.currentUsage,
              component.unit,
            ) ??
            component.currentUsage)
        .round();
    final limit = (p?.convertComponentValue(
              component.limit,
              component.unit,
            ) ??
            component.limit)
        .round();
    final unit = p?.formatComponentUnit(component.unit) ?? component.unit;
    ComponentServiceLimitSheet.show(
      context,
      bikeId: bikeId,
      componentId: component.id,
      componentTitle: component.name,
      componentSubtitle: '${_formatNum(usage)} $unit / ${_formatNum(limit)} $unit',
      componentIcon: component.icon,
      iconColor: component.accentColor,
      iconBgColor: component.iconBgColor,
    );
  }

  void _onGoBack(BuildContext context) {
    if (Navigator.canPop(context)) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _onGoBack(context);
      },
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              _onGoBack(context),
          const SingleActivator(LogicalKeyboardKey.goBack): () =>
              _onGoBack(context),
        },
        child: Consumer2<GarageProvider, ProfileProvider>(
          builder: (context, provider, profile, _) {
            final l10n = context.l10n;
            final bike = provider.getBikeById(widget.bikeId);
            if (bike == null) {
              return Scaffold(
                backgroundColor: AppColors.background,
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => _onGoBack(context),
                    child: Text(l10n.tr('Back to Garage', 'До гаража')),
                  ),
                ),
              );
            }

            final tracked = bike.trackedComponents;
            final visibleComponents = provider.filteredComponentsForBike(bike.id);

            return Scaffold(
              backgroundColor: AppColors.background,
              bottomNavigationBar: _buildBottomBar(context, bike.id),
              body: SafeArea(
                child: RefreshIndicator(
                  color: AppColors.primary,
                  backgroundColor: const Color(0xFF141815),
                  onRefresh: () => provider.refreshBikeComponents(bike.id),
                  child: CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (provider.errorMessage != null)
                              SyncErrorBanner(
                                message: provider.errorMessage!,
                                onRetry: () =>
                                    provider.refreshBikeComponents(bike.id),
                              ),
                            _buildHeader(context, bike),
                            const SizedBox(height: 16),
                            _buildHeroCard(context, bike, profile),
                            const SizedBox(height: 16),
                            _buildHealthMapCard(context, bike, tracked),
                            const SizedBox(height: 20),
                            _buildComponentsHeader(context, bike.id, provider),
                          ],
                        ),
                      ),
                    ),
                    if (visibleComponents.isEmpty)
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        sliver: SliverToBoxAdapter(
                          child: Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: const Color(0xFF141815),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: const Color(0xFF232B25)),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  l10n.tr(
                                    'No components with status "${provider.componentFilter.label}"',
                                    'Немає компонентів зі статусом "${l10n.componentFilterLabel(provider.componentFilter)}"',
                                  ),
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 13.5,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                OutlinedButton(
                                  onPressed: () => provider.setComponentFilter(
                                    ComponentStatusFilter.all,
                                  ),
                                  child: Text(
                                    l10n.tr('Show All', 'Показати все'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        sliver: SliverList.separated(
                          itemCount: visibleComponents.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final comp = visibleComponents[index];
                          return _ComponentWearCard(
                            component: comp,
                            onAvatarTap: () =>
                                _openComponentLimitSheet(context, bike.id, comp),
                            onResetTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => NewMaintenanceEntryScreen(
                                    bikeId: bike.id,
                                    initialComponent: comp.shortName,
                                    initialComponentId: comp.id,
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _pickComponentStatusFilter(
    BuildContext context,
    GarageProvider provider,
  ) async {
    final l10n = context.l10nRead;
    final chosen = await showOptionPickerSheet<ComponentStatusFilter>(
      context: context,
      title: l10n.tr('Filter Components', 'Фільтр компонентів'),
      selectedValue: provider.componentFilter,
      items: ComponentStatusFilter.values
          .map(
            (filter) => OptionPickerItem<ComponentStatusFilter>(
              value: filter,
              label: l10n.componentFilterLabel(filter),
              icon: Icons.filter_list_rounded,
            ),
          )
          .toList(),
    );
    if (chosen != null) {
      provider.setComponentFilter(chosen);
    }
  }

  Widget _buildHeader(BuildContext context, BikeModel bike) {
    return Row(
      children: [
        Material(
          color: AppColors.surfaceInput,
          shape: const CircleBorder(),
          child: InkWell(
            onTap: () => _onGoBack(context),
            customBorder: const CircleBorder(),
            child: const SizedBox(
              width: 40,
              height: 40,
              child: Icon(
                Icons.arrow_back_rounded,
                color: AppColors.textPrimary,
                size: 20,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            context.l10n.tr(
              'Bike Health & Specs',
              'Стан і характеристики',
            ),
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 18.5,
              fontWeight: FontWeight.bold,
              letterSpacing: -0.3,
            ),
          ),
        ),
        Material(
          color: const Color(0xFF171E19),
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            onTap: () async {
              final deleted = await Navigator.push<bool>(
                context,
                MaterialPageRoute(
                  builder: (_) => EditBikeScreen(bikeId: bike.id),
                ),
              );
              if (deleted == true && context.mounted) {
                _onGoBack(context);
              }
            },
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFF28332B), width: 1.0),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.manage_accounts_outlined,
                    color: AppColors.textSecondary,
                    size: 15,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    context.l10n.tr('Edit Bike', 'Редагувати'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeroCard(
    BuildContext context,
    BikeModel bike,
    ProfileProvider profile,
  ) {
    final l10n = context.l10n;
    final condPct = bike.conditionPercent;
    final condColor =
        condPct >= 50 ? AppColors.primary : const Color(0xFFE68A35);
    final entries =
        context.read<GarageProvider>().getServiceEntriesForBike(bike.id);
    final lastServiceText = entries.isNotEmpty
        ? entries.first.dateLabel
        : l10n.tr('No logs yet', 'Немає записів');

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF26452E), width: 1.0),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          if ((bike.imageUrl != null && bike.imageUrl!.startsWith('http')) ||
              bike.imageAsset != null)
            Positioned.fill(
              child: BikeImageDisplay(
                imageUrl: bike.imageUrl,
                imageAsset: bike.imageAsset,
                fallback: const ColoredBox(color: Color(0xFF162019)),
              ),
            )
          else
            const Positioned.fill(
              child: ColoredBox(color: Color(0xFF162019)),
            ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xB30E1A12),
                    Color(0xE00E1610),
                    Color(0xFA0E1410),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xB3152A1B),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        bike.typeLabel.toUpperCase(),
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xCC15311C),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: const Color(0xFF285533),
                          width: 0.9,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.circle,
                            size: 7,
                            color: condColor,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            condPct >= 50
                                ? l10n.tr(
                                    'Good Condition ($condPct%)',
                                    'Добрий стан ($condPct%)',
                                  )
                                : l10n.tr(
                                    'Needs Service ($condPct%)',
                                    'Потребує ТО ($condPct%)',
                                  ),
                            style: TextStyle(
                              color: condColor,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  '${bike.fullName} — ${bike.typeLabel}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  bike.description,
                  style: const TextStyle(
                    color: Color(0xFFB3BEB5),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _HeroMetric(
                        label: l10n.tr('TOTAL MILEAGE', 'ЗАГАЛЬНИЙ ПРОБІГ'),
                        value:
                            '${_formatNum(profile.convertDistance(bike.mileageKm).round())} ${profile.distanceUnit}',
                      ),
                    ),
                    Expanded(
                      child: _HeroMetric(
                        label: l10n.tr('LAST SERVICE', 'ОСТАННЄ ТО'),
                        value: lastServiceText,
                      ),
                    ),
                    Expanded(
                      child: _HeroMetric(
                        label: l10n.tr('WEIGHT', 'ВАГА'),
                        value:
                            '${profile.convertWeight(bike.weightKg).toStringAsFixed(1)} ${profile.weightUnit}',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHealthMapCard(
    BuildContext context,
    BikeModel bike,
    List<BikeComponent> tracked,
  ) {
    final spots = <_HotspotAnchor>[
      const _HotspotAnchor(leftFactor: 0.45, topFactor: 0.50),
      const _HotspotAnchor(leftFactor: 0.21, topFactor: 0.48),
      const _HotspotAnchor(leftFactor: 0.73, topFactor: 0.50),
      const _HotspotAnchor(leftFactor: 0.58, topFactor: 0.45),
      const _HotspotAnchor(leftFactor: 0.62, topFactor: 0.14),
    ];

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFF141815),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF232B25), width: 1.0),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.tr(
                        'Component health map',
                        'Мапа стану компонентів',
                      ),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.l10n.tr(
                        'Tap a component hotspot to inspect',
                        'Натисніть на точку компонента',
                      ),
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _LegendRow(
                    color: AppColors.primary,
                    text: context.l10n.tr(
                      'Safe · >30% remaining',
                      'Норма · >30% ресурсу',
                    ),
                  ),
                  const SizedBox(height: 2),
                  _LegendRow(
                    color: const Color(0xFFE68A35),
                    text: context.l10n.tr(
                      'Warning · 10–30% remaining',
                      'Увага · 10–30% ресурсу',
                    ),
                  ),
                  const SizedBox(height: 2),
                  _LegendRow(
                    color: const Color(0xFFFF5252),
                    text: context.l10n.tr(
                      'Critical · <10% / overdue',
                      'Критично · <10% / прострочено',
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 112,
            width: double.infinity,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final w = constraints.maxWidth;
                final h = constraints.maxHeight;
                final count = tracked.length < spots.length
                    ? tracked.length
                    : spots.length;

                return Stack(
                  children: [
                    const Positioned.fill(
                      child: CustomPaint(painter: _HealthBikeDiagramPainter()),
                    ),
                    for (int i = 0; i < count; i++)
                      _buildHotspot(
                        context,
                        left: w * spots[i].leftFactor,
                        top: h * spots[i].topFactor,
                        bikeId: bike.id,
                        component: tracked[i],
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHotspot(
    BuildContext context, {
    required double left,
    required double top,
    required String bikeId,
    required BikeComponent component,
  }) {
    return Positioned(
      left: left,
      top: top,
      child: GestureDetector(
        onTap: () => _openComponentLimitSheet(context, bikeId, component),
        child: Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: component.iconBgColor.withValues(alpha: 0.92),
            shape: BoxShape.circle,
            border: Border.all(color: component.accentColor, width: 1.5),
          ),
          alignment: Alignment.center,
          child: Icon(
            component.icon,
            color: component.accentColor,
            size: 14,
          ),
        ),
      ),
    );
  }

  Widget _buildComponentsHeader(
    BuildContext context,
    String bikeId,
    GarageProvider provider,
  ) {
    final l10n = context.l10n;
    return Row(
      children: [
        Expanded(
          child: Text(
            l10n.tr('Components & wear', 'Компоненти та знос'),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        Material(
          color: const Color(0xFF151C17),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: () => _pickComponentStatusFilter(context, provider),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: provider.componentFilter == ComponentStatusFilter.all
                      ? const Color(0xFF242F27)
                      : AppColors.primary,
                  width: 1.0,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.filter_list_rounded,
                    size: 14,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    l10n.componentFilterLabel(provider.componentFilter),
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Material(
          color: const Color(0xFF16271A),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: () => TrackedComponentsSheet.show(context, bikeId: bikeId),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: const Color(0xFF284B30),
                  width: 1.0,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.add_rounded, size: 15, color: AppColors.primary),
                  const SizedBox(width: 4),
                  Text(
                    l10n.add,
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBottomBar(BuildContext context, String bikeId) {
    return Container(
      color: AppColors.background,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Material(
              color: const Color(0xFF141A15),
              borderRadius: BorderRadius.circular(24),
              child: InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ServiceLogScreen(bikeId: bikeId),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(24),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: const Color(0xFF28322B),
                      width: 1.0,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.history_rounded,
                        color: AppColors.primary,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.l10n.tr('Service History', 'Історія ТО'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            context.l10n.tr('Log', 'Журнал'),
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            NewMaintenanceEntryScreen(bikeId: bikeId),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.black,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(26),
                    ),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(
                    context.l10n.tr('Log New Maintenance', 'Додати запис ТО'),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HotspotAnchor {
  final double leftFactor;
  final double topFactor;

  const _HotspotAnchor({
    required this.leftFactor,
    required this.topFactor,
  });
}

String _formatNum(int value) {
  final str = value.toString();
  final buf = StringBuffer();
  for (int i = 0; i < str.length; i++) {
    final posFromRight = str.length - i;
    if (i > 0 && posFromRight % 3 == 0) buf.write(',');
    buf.write(str[i]);
  }
  return buf.toString();
}

class _HeroMetric extends StatelessWidget {
  final String label;
  final String value;

  const _HeroMetric({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 9.5,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

class _LegendRow extends StatelessWidget {
  final Color color;
  final String text;

  const _LegendRow({
    required this.color,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.circle, size: 6.5, color: color),
        const SizedBox(width: 5),
        Text(
          text,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 9.5,
          ),
        ),
      ],
    );
  }
}

class _ComponentWearCard extends StatelessWidget {
  final BikeComponent component;
  final VoidCallback onAvatarTap;
  final VoidCallback onResetTap;

  const _ComponentWearCard({
    required this.component,
    required this.onAvatarTap,
    required this.onResetTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final profile = context.maybeWatchProfile();
    final usage = (profile?.convertComponentValue(
              component.currentUsage,
              component.unit,
            ) ??
            component.currentUsage)
        .round();
    final limit = (profile?.convertComponentValue(
              component.limit,
              component.unit,
            ) ??
            component.limit)
        .round();
    final rem = (profile?.convertComponentValue(
              component.remaining,
              component.unit,
            ) ??
            component.remaining)
        .round();
    final unit =
        profile?.formatComponentUnit(component.unit) ?? component.unit;
    final subtitle = '${_formatNum(usage)} / ${_formatNum(limit)} $unit';
    final remaining = l10n.tr(
      '${_formatNum(rem)} $unit remaining',
      'залишилось ${_formatNum(rem)} $unit',
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      decoration: BoxDecoration(
        color: const Color(0xFF141815),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: component.cardBorderColor, width: 1.0),
      ),
      child: Row(
        children: [
          Material(
            color: component.iconBgColor,
            borderRadius: BorderRadius.circular(11),
            child: InkWell(
              onTap: onAvatarTap,
              borderRadius: BorderRadius.circular(11),
              child: SizedBox(
                width: 38,
                height: 38,
                child: Icon(
                  component.icon,
                  color: component.accentColor,
                  size: 20,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        component.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: component.badgeBgColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        l10n.componentStatusLabel(component.statusLabel),
                        style: TextStyle(
                          color: component.accentColor,
                          fontSize: 9.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        subtitle,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      l10n.tr(
                        '${component.healthPercent}% health',
                        '${component.healthPercent}% ресурсу',
                      ),
                      style: TextStyle(
                        color: component.accentColor,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: component.healthFraction,
                          minHeight: 4.5,
                          backgroundColor: const Color(0xFF232B25),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            component.accentColor,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      remaining,
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Material(
            color: const Color(0xFF1A211C),
            shape: const CircleBorder(
              side: BorderSide(color: Color(0xFF28322B), width: 1.0),
            ),
            child: InkWell(
              onTap: onResetTap,
              customBorder: const CircleBorder(),
              child: SizedBox(
                width: 44,
                height: 44,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.refresh_rounded,
                      color: AppColors.textSecondary,
                      size: 15,
                    ),
                    const SizedBox(height: 1),
                    Text(
                      l10n.tr('Reset', 'Скинути'),
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HealthBikeDiagramPainter extends CustomPainter {
  const _HealthBikeDiagramPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.50, h * 0.56),
        width: w * 0.48,
        height: h * 0.72,
      ),
      Paint()..color = const Color(0xFF18241B),
    );

    final groundY = h * 0.85;
    canvas.drawLine(
      Offset(w * 0.14, groundY),
      Offset(w * 0.86, groundY),
      Paint()
        ..color = const Color(0xFF29322B)
        ..strokeWidth = 1.2,
    );

    final wheelPaint = Paint()
      ..color = const Color(0xFF7D857E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.31, groundY - 16),
        width: 64,
        height: 30,
      ),
      wheelPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.66, groundY - 16),
        width: 64,
        height: 30,
      ),
      wheelPaint,
    );

    final framePaint = Paint()
      ..color = const Color(0xFFDDE3DE)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final framePath = Path()
      ..moveTo(w * 0.41, groundY - 36)
      ..lineTo(w * 0.50, groundY - 48)
      ..lineTo(w * 0.58, groundY - 38)
      ..moveTo(w * 0.48, groundY - 46)
      ..lineTo(w * 0.44, groundY - 26)
      ..lineTo(w * 0.54, groundY - 24);
    canvas.drawPath(framePath, framePaint);

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.57, groundY - 64),
        width: 22,
        height: 11,
      ),
      framePaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
