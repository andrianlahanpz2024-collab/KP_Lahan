import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_bottom_nav.dart';
import '../../core/widgets/sync_error_banner.dart';
import '../../core/widgets/trip_route_map_preview.dart';
import '../../l10n/app_localizations.dart';
import '../../models/bike_diary_models.dart';
import '../../providers/bike_diary_provider.dart';
import '../../providers/profile_provider.dart';
import '../../repositories/bike_diary_store.dart';
import '../home/home_screen.dart';
import 'trip_details_screen.dart';

enum _TripSortMode { newestFirst, distanceDesc, speedDesc }

/// Екран щоденника поїздок (Ride Diary) із CustomScrollView, фільтрацією, сортуванням та CRUD
class RideDiaryScreen extends StatefulWidget {
  const RideDiaryScreen({super.key});

  @override
  State<RideDiaryScreen> createState() => _RideDiaryScreenState();
}

class _RideDiaryScreenState extends State<RideDiaryScreen> {
  String _selectedBikeFilter = 'All';
  _TripSortMode _sortMode = _TripSortMode.newestFirst;

  void _onGoBack() {
    final route = ModalRoute.of(context);
    if (route != null && !route.isFirst) {
      Navigator.of(context).pop();
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const HomeScreen()),
      );
    }
  }

  void _cycleSortMode() {
    setState(() {
      _sortMode = _TripSortMode
          .values[(_sortMode.index + 1) % _TripSortMode.values.length];
    });
  }

  String _sortLabel(AppLocalizations l10n) {
    switch (_sortMode) {
      case _TripSortMode.newestFirst:
        return l10n.tr('Newest', 'Найновіші');
      case _TripSortMode.distanceDesc:
        return l10n.tr('Distance', 'Дистанція');
      case _TripSortMode.speedDesc:
        return l10n.tr('Avg Speed', 'Сер. швидкість');
    }
  }

  List<TripModel> _filteredAndSortedTrips(List<TripModel> source) {
    final list = _selectedBikeFilter == 'All'
        ? List<TripModel>.from(source)
        : source.where((t) {
            if (_selectedBikeFilter == BikeDiaryStore.noBikeName) {
              return BikeDiaryStore.isNoBikeName(t.bikeName);
            }
            return t.bikeName == _selectedBikeFilter;
          }).toList();

    switch (_sortMode) {
      case _TripSortMode.newestFirst:
        list.sort((a, b) => b.date.compareTo(a.date));
      case _TripSortMode.distanceDesc:
        list.sort((a, b) => b.distanceKm.compareTo(a.distanceKm));
      case _TripSortMode.speedDesc:
        list.sort((a, b) => b.avgSpeedKmh.compareTo(a.avgSpeedKmh));
    }
    return list;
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
          bottomNavigationBar: const AppBottomNav(currentIndex: 2),
          body: SafeArea(
            child: Consumer<BikeDiaryProvider>(
              builder: (context, provider, _) {
                final l10n = context.l10n;
                if (provider.isLoading) {
                  return const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  );
                }
                final allTrips = provider.trips;
                final visibleTrips = _filteredAndSortedTrips(allTrips);
                final profile = context.maybeWatchProfile();

                final bikeFilterOptions = <String>{
                  'All',
                  ...allTrips.map(
                    (t) => BikeDiaryStore.isNoBikeName(t.bikeName)
                        ? BikeDiaryStore.noBikeName
                        : t.bikeName,
                  ),
                }.toList();

                final ridesLabel = l10n.ridesCountLabel(allTrips.length);

                return RefreshIndicator(
                  color: AppColors.primary,
                  backgroundColor: const Color(0xFF141815),
                  onRefresh: () => context
                      .read<BikeDiaryProvider>()
                      .loadAllData(delay: const Duration(milliseconds: 250)),
                  child: CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (provider.errorMessage != null)
                              SyncErrorBanner(
                                message: provider.errorMessage!,
                                onRetry: () => context
                                    .read<BikeDiaryProvider>()
                                    .loadAllData(),
                              ),
                            if (provider.hasPendingSync)
                              OfflinePendingSyncBanner(
                                pendingCount: provider.pendingMediaCount +
                                    provider.pendingTripCount,
                                isSyncing: provider.isSyncingOffline,
                                onSyncPressed: provider.syncPendingOfflineData,
                              ),
                            Text(
                              l10n.tr('Ride Diary', 'Щоденник поїздок'),
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                                letterSpacing: -0.5,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              l10n.tr(
                                'September 2026 · $ridesLabel',
                                'Вересень 2026 · $ridesLabel',
                              ),
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 20),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    l10n.tr('Recent trips', 'Останні поїздки'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 17.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                GestureDetector(
                                  onTap: _cycleSortMode,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF151C17),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: const Color(0xFF242F27),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.sort_rounded,
                                          size: 14,
                                          color: AppColors.primary,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          l10n.tr(
                                            'Sort: ${_sortLabel(l10n)}',
                                            'Сорт.: ${_sortLabel(l10n)}',
                                          ),
                                          style: const TextStyle(
                                            color: AppColors.textSecondary,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: bikeFilterOptions.map((option) {
                                  final selected =
                                      option == _selectedBikeFilter;
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: GestureDetector(
                                      onTap: () {
                                        setState(() {
                                          _selectedBikeFilter = option;
                                        });
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 13,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: selected
                                              ? const Color(0xFF142D1B)
                                              : const Color(0xFF151916),
                                          borderRadius:
                                              BorderRadius.circular(18),
                                          border: Border.all(
                                            color: selected
                                                ? AppColors.primary
                                                : const Color(0xFF242D26),
                                          ),
                                        ),
                                        child: Text(
                                          option == 'All'
                                              ? l10n.tr('All', 'Усі')
                                              : l10n.bikeDisplayLabel(option),
                                          style: TextStyle(
                                            color: selected
                                                ? AppColors.primary
                                                : AppColors.textSecondary,
                                            fontSize: 12,
                                            fontWeight: selected
                                                ? FontWeight.bold
                                                : FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (visibleTrips.isEmpty)
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 16,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: Container(
                            padding: const EdgeInsets.all(22),
                            decoration: BoxDecoration(
                              color: const Color(0xFF141815),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: const Color(0xFF222924),
                              ),
                            ),
                            child: Center(
                              child: Text(
                                l10n.tr(
                                  'No recorded trips found.',
                                  'Записаних поїздок не знайдено.',
                                ),
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        sliver: SliverList.separated(
                          itemCount: visibleTrips.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 14),
                          itemBuilder: (context, index) {
                            final trip = visibleTrips[index];
                            return _TripCard(
                              trip: trip,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        TripDetailsScreen(tripId: trip.id),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
                      sliver: SliverToBoxAdapter(
                        child: _buildMonthlySummaryCard(
                          l10n: l10n,
                          distanceLabel: profile?.formatDistanceValue(
                                provider.totalTripsDistance,
                              ) ??
                              provider.totalTripsDistance.toStringAsFixed(1),
                          distanceUnit: profile?.distanceUnit ?? 'km',
                          totalDuration: provider.formattedTotalTripsDuration,
                        ),
                      ),
                    ),
                  ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMonthlySummaryCard({
    required AppLocalizations l10n,
    required String distanceLabel,
    required String distanceUnit,
    required String totalDuration,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Color(0xFF142D1B),
            Color(0xFF1B3C23),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFF285533),
          width: 1.0,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.tr('SEPTEMBER TOTAL', 'УСЬОГО ЗА ВЕРЕСЕНЬ'),
                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.7,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$distanceLabel $distanceUnit · $totalDuration',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const Icon(
            Icons.trending_up_rounded,
            color: AppColors.primary,
            size: 22,
          ),
        ],
      ),
    );
  }
}

class _TripCard extends StatelessWidget {
  final TripModel trip;
  final VoidCallback onTap;

  const _TripCard({
    required this.trip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final profile = context.maybeWatchProfile();
    final distanceLabel =
        profile?.formatDistanceValue(trip.distanceKm) ??
        trip.distanceKm.toStringAsFixed(1);
    final distanceUnit = profile?.distanceUnit ?? 'km';
    final avgSpeed = profile?.convertSpeed(trip.avgSpeedKmh) ?? trip.avgSpeedKmh;
    return Material(
      color: const Color(0xFF141815),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: const Color(0xFF222924),
              width: 1.0,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildMiniMap(),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trip.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 14,
                          color: trip.accentColor,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            trip.location,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      l10n.tripDateTimeLabel(trip),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11.5,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _TripMetricColumn(
                            value: '$distanceLabel $distanceUnit',
                            label: l10n.tr('DISTANCE', 'ДИСТАНЦІЯ'),
                          ),
                        ),
                        Expanded(
                          child: _TripMetricColumn(
                            value: trip.formattedDuration,
                            label: l10n.tr('TIME', 'ЧАС'),
                          ),
                        ),
                        _TripMetricColumn(
                          value: avgSpeed.toStringAsFixed(1),
                          label: l10n.tr('AVG.', 'СЕР.'),
                          valueColor: trip.accentColor,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMiniMap() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        width: 106,
        height: 112,
        child: TripRouteMapPreview(
          routePoints: trip.routePoints,
          accentColor: trip.accentColor,
          boundsPadding: const EdgeInsets.all(14),
          strokeWidth: 3.2,
          fallback: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(
                painter: _TripMiniMapPainter(accentColor: trip.accentColor),
              ),
              Positioned(
                left: 8,
                bottom: 8,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: const Color(0x992D362F),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  alignment: Alignment.center,
                  child: const Text(
                    'B',
                    style: TextStyle(
                      color: Color(0xFFB7C2B9),
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TripMetricColumn extends StatelessWidget {
  final String value;
  final String label;
  final Color valueColor;

  const _TripMetricColumn({
    required this.value,
    required this.label,
    this.valueColor = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontSize: 13.5,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF707B73),
            fontSize: 9.5,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.4,
          ),
        ),
      ],
    );
  }
}

class _TripMiniMapPainter extends CustomPainter {
  final Color accentColor;

  const _TripMiniMapPainter({required this.accentColor});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final bgPaint = Paint()..color = const Color(0xFF1C211E);
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), bgPaint);

    final blockPaint = Paint()..color = const Color(0xFF243427);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.22, h * 0.22, w * 0.90, h * 0.90),
        const Radius.circular(18),
      ),
      blockPaint,
    );

    final routePaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path1 = Path()
      ..moveTo(w * 0.16, h * 0.72)
      ..lineTo(w * 0.40, h * 0.47)
      ..lineTo(w * 0.72, h * 0.62);
    canvas.drawPath(path1, routePaint);

    final path2 = Path()
      ..moveTo(w * 0.67, h * 0.56)
      ..lineTo(w * 0.87, h * 0.34);
    canvas.drawPath(path2, routePaint);
  }

  @override
  bool shouldRepaint(covariant _TripMiniMapPainter oldDelegate) {
    return oldDelegate.accentColor != accentColor;
  }
}
