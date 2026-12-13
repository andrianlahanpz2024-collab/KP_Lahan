import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/sync_error_banner.dart';
import '../../l10n/app_localizations.dart';
import '../../models/bike_diary_models.dart';
import '../../providers/garage_provider.dart';
import '../../providers/profile_provider.dart';

/// Модальне вікно редагування сервісного інтервалу або видалення компонента
class ComponentServiceLimitSheet extends StatefulWidget {
  final String? bikeId;
  final String? componentId;
  final String componentTitle;
  final String componentSubtitle;
  final IconData componentIcon;
  final Color iconColor;
  final Color iconBgColor;

  const ComponentServiceLimitSheet({
    super.key,
    this.bikeId,
    this.componentId,
    this.componentTitle = 'Drive Chain',
    this.componentSubtitle = 'Current mileage: 140 km since lube',
    this.componentIcon = Icons.link_rounded,
    this.iconColor = AppColors.primary,
    this.iconBgColor = const Color(0xFF193621),
  });

  static Future<void> show(
    BuildContext context, {
    String? bikeId,
    String? componentId,
    String componentTitle = 'Drive Chain',
    String componentSubtitle = 'Current mileage: 140 km since lube',
    IconData componentIcon = Icons.link_rounded,
    Color iconColor = AppColors.primary,
    Color iconBgColor = const Color(0xFF193621),
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF121713),
      barrierColor: Colors.black.withValues(alpha: 0.7),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => ComponentServiceLimitSheet(
        bikeId: bikeId,
        componentId: componentId,
        componentTitle: componentTitle,
        componentSubtitle: componentSubtitle,
        componentIcon: componentIcon,
        iconColor: iconColor,
        iconBgColor: iconBgColor,
      ),
    );
  }

  @override
  State<ComponentServiceLimitSheet> createState() =>
      _ComponentServiceLimitSheetState();
}

class _ComponentServiceLimitSheetState
    extends State<ComponentServiceLimitSheet> {
  late final TextEditingController _limitController;
  BikeComponent? _component;
  String? _resolvedBikeId;

  @override
  void initState() {
    super.initState();
    final bike = context.read<GarageProvider>().getBikeById(widget.bikeId);
    _resolvedBikeId = bike?.id;
    if (bike != null && widget.componentId != null) {
      for (final c in bike.components) {
        if (c.id == widget.componentId) {
          _component = c;
          break;
        }
      }
    }
    final profile = context.maybeReadProfile();
    final rawLimit = _component?.limit ?? 2000;
    final rawUnit = _component?.unit ?? 'km';
    final displayLimit =
        profile?.convertComponentValue(rawLimit, rawUnit) ?? rawLimit;
    final initialText = _formatNumber(displayLimit.round());
    _limitController = TextEditingController(text: initialText);
    _limitController.addListener(_onLimitChanged);
  }

  void _onLimitChanged() {
    setState(() {});
  }

  @override
  void dispose() {
    _limitController.removeListener(_onLimitChanged);
    _limitController.dispose();
    super.dispose();
  }

  double get _rawCurrentUsage => _component?.currentUsage ?? 140;
  double get _rawOldLimit => _component?.limit ?? 1500;
  double get _rawDefaultLimit => _component?.defaultLimit ?? 1500;
  String get _rawUnit => _component?.unit ?? 'km';

  double _displayCurrentUsage(ProfileProvider? profile) =>
      profile?.convertComponentValue(_rawCurrentUsage, _rawUnit) ??
      _rawCurrentUsage;

  double _displayOldLimit(ProfileProvider? profile) =>
      profile?.convertComponentValue(_rawOldLimit, _rawUnit) ?? _rawOldLimit;

  double _displayDefaultLimit(ProfileProvider? profile) =>
      profile?.convertComponentValue(_rawDefaultLimit, _rawUnit) ??
      _rawDefaultLimit;

  String _displayUnit(ProfileProvider? profile) =>
      profile?.formatComponentUnit(_rawUnit) ?? _rawUnit;

  double _parsedDisplayLimit(ProfileProvider? profile) {
    final cleaned = _limitController.text.replaceAll(',', '').trim();
    final val = double.tryParse(cleaned);
    if (val == null || val <= 0) return _displayOldLimit(profile);
    return val;
  }

  int _remainingPct(double usage, double limit) {
    if (limit <= 0) return 100;
    final rem = math.max(0.0, limit - usage);
    return ((rem / limit) * 100).round().clamp(0, 100);
  }

  String _formatNumber(int value) {
    final str = value.toString();
    final buf = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      final posFromRight = str.length - i;
      if (i > 0 && posFromRight % 3 == 0) buf.write(',');
      buf.write(str[i]);
    }
    return buf.toString();
  }

  Future<void> _saveLimit() async {
    if (_resolvedBikeId != null && _component != null) {
      final profile = context.maybeReadProfile();
      final displayLimit = _parsedDisplayLimit(profile);
      final metricLimit =
          profile?.toMetricComponentValue(displayLimit, _rawUnit) ??
              displayLimit;
      final provider = context.read<GarageProvider>();
      final ok = await provider.updateComponent(
        bikeId: _resolvedBikeId!,
        updatedComponent: _component!.copyWith(limit: metricLimit),
      );
      if (!mounted) return;
      if (!ok) {
        showMutationErrorSnackBar(context, provider.mutationError);
        return;
      }
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _deleteComponent() async {
    if (_resolvedBikeId == null || _component == null) return;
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
          l10n.tr('Delete Component?', 'Видалити компонент?'),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          l10n.tr(
            'Remove "${_component!.name}" from tracked components?',
            'Прибрати "${_component!.name}" зі списку відстежуваних компонентів?',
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
      final provider = context.read<GarageProvider>();
      final ok = await provider.deleteComponent(
        bikeId: _resolvedBikeId!,
        componentId: _component!.id,
      );
      if (!mounted) return;
      if (!ok) {
        showMutationErrorSnackBar(context, provider.mutationError);
        return;
      }
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final profile = context.maybeWatchProfile();
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final currentUsage = _displayCurrentUsage(profile);
    final oldLimit = _displayOldLimit(profile);
    final defaultLimit = _displayDefaultLimit(profile);
    final newLimit = _parsedDisplayLimit(profile);
    final unit = _displayUnit(profile);
    final currentPct = _remainingPct(currentUsage, oldLimit);
    final newPct = _remainingPct(currentUsage, newLimit);
    final title = _component?.name ?? widget.componentTitle;
    final subtitle = _component != null
        ? l10n.tr(
            'Current usage: ${_formatNumber(currentUsage.round())} $unit',
            'Поточний пробіг: ${_formatNumber(currentUsage.round())} $unit',
          )
        : widget.componentSubtitle;
    final icon = _component?.icon ?? widget.componentIcon;
    final iconColor = _component?.accentColor ?? widget.iconColor;
    final iconBgColor = _component?.iconBgColor ?? widget.iconBgColor;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(18, 12, 18, bottomInset + 22),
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
              GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                behavior: HitTestBehavior.opaque,
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(
                    Icons.close_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                l10n.tr('Component Service Limit', 'Сервісний інтервал компонента'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF171C18),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFF252E27),
                width: 1.0,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: iconBgColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    color: iconColor,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            l10n.tr(
              'Service Interval / Lifespan ($unit)',
              'Інтервал обслуговування / ресурс ($unit)',
            ),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF0E130F),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.primary,
                width: 1.4,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _limitController,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 25,
                      fontWeight: FontWeight.bold,
                    ),
                    cursorColor: AppColors.primary,
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 2),
                      border: InputBorder.none,
                    ),
                  ),
                ),
                Text(
                  unit,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            l10n.tr(
              'Standard limit is ${_formatNumber(defaultLimit.round())} $unit. Adjust based on manufacturer specifications or riding style.',
              'Стандартний ліміт становить ${_formatNumber(defaultLimit.round())} $unit. Скоригуйте під характеристики виробника або стиль їзди.',
            ),
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: const Color(0xFF101F14),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFF23422B),
                width: 1.0,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.tr('Wear Preview after update', 'Прогноз зносу після оновлення'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  l10n.tr(
                    'Current: ${_formatNumber(currentUsage.round())} / ${_formatNumber(oldLimit.round())} $unit ($currentPct% life remaining)',
                    'Зараз: ${_formatNumber(currentUsage.round())} / ${_formatNumber(oldLimit.round())} $unit ($currentPct% ресурсу)',
                  ),
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.tr(
                    'New: ${_formatNumber(currentUsage.round())} / ${_formatNumber(newLimit.round())} $unit ($newPct% life remaining)',
                    'Новий: ${_formatNumber(currentUsage.round())} / ${_formatNumber(newLimit.round())} $unit ($newPct% ресурсу)',
                  ),
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: newPct / 100.0,
                    minHeight: 7,
                    backgroundColor: const Color(0xFF253228),
                    valueColor:
                        const AlwaysStoppedAnimation<Color>(AppColors.primary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Center(
            child: OutlinedButton(
              onPressed: () {
                final p = context.maybeReadProfile();
                _limitController.text =
                    _formatNumber(_displayDefaultLimit(p).round());
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                backgroundColor: const Color(0xFF132418),
                side: const BorderSide(
                  color: Color(0xFF285433),
                  width: 1.0,
                ),
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
              ),
              child: Text(
                l10n.tr(
                  'Reset to ${_formatNumber(defaultLimit.round())} $unit default',
                  'Скинути до стандартних ${_formatNumber(defaultLimit.round())} $unit',
                ),
                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          PrimaryButton(
            text: l10n.tr('Save Limit', 'Зберегти ліміт'),
            isLoading: context.watch<GarageProvider>().isSaving,
            onPressed: _saveLimit,
          ),
          if (_resolvedBikeId != null && _component != null) ...[
            const SizedBox(height: 10),
            Center(
              child: TextButton.icon(
                onPressed: _deleteComponent,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: Color(0xFFE85A45),
                  size: 18,
                ),
                label: Text(
                  l10n.tr('Remove Component', 'Видалити компонент'),
                  style: const TextStyle(
                    color: Color(0xFFE85A45),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
