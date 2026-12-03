import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_bottom_nav.dart';
import '../../models/bike_diary_models.dart';
import '../../providers/garage_provider.dart';
import '../../providers/profile_provider.dart';
import '../home/home_screen.dart';
import 'add_bike_screen.dart';
import 'bike_health_screen.dart';

enum _BikeSortMode { activeFirst, mileageDesc, nameAsc }

/// Екран гаража з велосипедами користувача (My Bikes) із CustomScrollView, фільтрацією та сортуванням
class GarageScreen extends StatefulWidget {
  const GarageScreen({super.key});

  @override
  State<GarageScreen> createState() => _GarageScreenState();
}

class _GarageScreenState extends State<GarageScreen> {
  String _selectedCategory = 'All';
  _BikeSortMode _sortMode = _BikeSortMode.activeFirst;

  static const List<String> _categories = [
    'All',
    'MTB',
    'Gravel',
    'Road',
    'City',
  ];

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
      _sortMode = _BikeSortMode
          .values[(_sortMode.index + 1) % _BikeSortMode.values.length];
    });
  }

  String get _sortLabel {
    switch (_sortMode) {
      case _BikeSortMode.activeFirst:
        return 'Active';
      case _BikeSortMode.mileageDesc:
        return 'Mileage';
      case _BikeSortMode.nameAsc:
        return 'Name';
    }
  }

  List<BikeModel> _filteredAndSortedBikes(List<BikeModel> source) {
    final list = _selectedCategory == 'All'
        ? List<BikeModel>.from(source)
        : source.where((b) => b.category == _selectedCategory).toList();

    switch (_sortMode) {
      case _BikeSortMode.activeFirst:
        list.sort((a, b) {
          if (a.isActive == b.isActive) return b.mileageKm.compareTo(a.mileageKm);
          return a.isActive ? -1 : 1;
        });
      case _BikeSortMode.mileageDesc:
        list.sort((a, b) => b.mileageKm.compareTo(a.mileageKm));
      case _BikeSortMode.nameAsc:
        list.sort((a, b) => a.fullName.compareTo(b.fullName));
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
          bottomNavigationBar: const AppBottomNav(currentIndex: 0),
          body: SafeArea(
            child: Consumer2<GarageProvider, ProfileProvider>(
              builder: (context, provider, profile, _) {
                if (provider.isLoading) {
                  return const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  );
                }
                final allBikes = provider.bikes;
                final visibleBikes = _filteredAndSortedBikes(allBikes);
                final totalDist =
                    profile.convertDistance(provider.totalBikesMileage).round();
                final totalKm = _formatNumber(totalDist);
                final bikeWord = allBikes.length == 1 ? 'bike' : 'bikes';

                return RefreshIndicator(
                  color: AppColors.primary,
                  backgroundColor: const Color(0xFF141815),
                  onRefresh: () => context
                      .read<GarageProvider>()
                      .loadGarageData(delay: const Duration(milliseconds: 250)),
                  child: CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildHeader(
                              subtitle:
                                  '${allBikes.length} $bikeWord · $totalKm ${profile.distanceUnit} total',
                            ),
                            const SizedBox(height: 22),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Your garage',
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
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
                                          'Sort: $_sortLabel',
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
                                children: _categories.map((cat) {
                                  final selected = cat == _selectedCategory;
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: GestureDetector(
                                      onTap: () {
                                        setState(() {
                                          _selectedCategory = cat;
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
                                          cat,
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
                    if (visibleBikes.isEmpty)
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 20,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: const Color(0xFF141915),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: const Color(0xFF232B25),
                              ),
                            ),
                            child: const Column(
                              children: [
                                Icon(
                                  Icons.directions_bike_rounded,
                                  size: 36,
                                  color: AppColors.textSecondary,
                                ),
                                SizedBox(height: 10),
                                Text(
                                  'No bicycles match this filter',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'Tap "+ Add Bike" or select "All" to see your garage.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(18, 2, 18, 20),
                        sliver: SliverList.separated(
                          itemCount: visibleBikes.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 16),
                          itemBuilder: (context, index) {
                            final bike = visibleBikes[index];
                            return _BikeCard(
                              bike: bike,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        BikeHealthScreen(bikeId: bike.id),
                                  ),
                                );
                              },
                            );
                          },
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

  Widget _buildHeader({required String subtitle}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'My Bikes',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Material(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(26),
          child: InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AddBikeScreen()),
              );
            },
            borderRadius: BorderRadius.circular(26),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 18, vertical: 11),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.add_rounded,
                    color: Colors.black,
                    size: 19,
                  ),
                  SizedBox(width: 6),
                  Text(
                    'Add Bike',
                    style: TextStyle(
                      color: Colors.black,
                      fontSize: 14.5,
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
}

String _formatNumber(int value) {
  final str = value.toString();
  final buffer = StringBuffer();
  for (int i = 0; i < str.length; i++) {
    final posFromRight = str.length - i;
    if (i > 0 && posFromRight % 3 == 0) {
      buffer.write(',');
    }
    buffer.write(str[i]);
  }
  return buffer.toString();
}

class _BikeCard extends StatelessWidget {
  final BikeModel bike;
  final VoidCallback onTap;

  const _BikeCard({
    required this.bike,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color cardBg =
        bike.isActive ? const Color(0xFF132217) : const Color(0xFF151916);
    final Color cardBorder =
        bike.isActive ? const Color(0xFF26452E) : const Color(0xFF232A25);

    final bool needsAttention = bike.needsAttention;
    final Color statusBg =
        needsAttention ? const Color(0xFF442A15) : const Color(0xFF1D4025);
    final Color statusFg =
        needsAttention ? const Color(0xFFE68A35) : AppColors.primary;
    final IconData statusIcon = needsAttention
        ? Icons.build_outlined
        : Icons.check_circle_outline_rounded;
    final String statusLabel =
        needsAttention ? 'NEEDS ATTENTION' : 'READY TO RIDE';
    final String serviceNote =
        _resolveServiceNote(bike, needsAttention: needsAttention);

    return Material(
      color: cardBg,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: cardBorder, width: 1.0),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildBanner(),
              const SizedBox(height: 14),
              _buildDetailsRow(),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: statusBg,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(statusIcon, color: statusFg, size: 13.5),
                        const SizedBox(width: 6),
                        Text(
                          statusLabel,
                          style: TextStyle(
                            color: statusFg,
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      serviceNote,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _resolveServiceNote(
    BikeModel bike, {
    required bool needsAttention,
  }) {
    final tracked = bike.trackedComponents;
    if (tracked.isEmpty) return 'No components tracked';
    BikeComponent lowest = tracked.first;
    for (final c in tracked) {
      if (c.healthFraction < lowest.healthFraction) lowest = c;
    }
    if (needsAttention) {
      return 'Check ${lowest.shortName.toLowerCase()}';
    }
    return 'Service in ${_formatNumber(lowest.remaining.round())} ${lowest.unit}';
  }

  Widget _buildBanner() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        height: 132,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (bike.imageAsset != null) ...[
              Image.asset(
                bike.imageAsset!,
                fit: BoxFit.cover,
              ),
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Colors.black.withValues(alpha: 0.45),
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.35),
                    ],
                  ),
                ),
              ),
            ] else
              const CustomPaint(
                painter: _GravelBikeBannerPainter(),
                child: SizedBox.expand(),
              ),
            Positioned(
              top: 10,
              left: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 4.5,
                ),
                decoration: BoxDecoration(
                  color: bike.isActive
                      ? const Color(0xB8182C1E)
                      : const Color(0xCC0E100E),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  bike.category,
                  style: TextStyle(
                    color: bike.isActive
                        ? const Color(0xFFD6E6D8)
                        : const Color(0xFFD0D4D0),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailsRow() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      bike.fullName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (bike.isActive) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1B3D24),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFF2B643A),
                          width: 0.8,
                        ),
                      ),
                      child: const Text(
                        'ACTIVE',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 3),
              Text(
                '${bike.year} · ${bike.colorName}',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${_formatNumber(bike.mileageKm.round())} km',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15.5,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),
            const Text(
              'TOTAL',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 10,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.8,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Векторний банер для велосипеда без фото
class _GravelBikeBannerPainter extends CustomPainter {
  const _GravelBikeBannerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          Color(0xFF1F2220),
          Color(0xFF282A24),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), bgPaint);

    final circlePaint = Paint()..color = const Color(0x386F582F);
    canvas.drawCircle(
      Offset(w * 0.88, h * 0.45),
      h * 0.56,
      circlePaint,
    );

    final groundY = h * 0.81;
    final linePaint = Paint()
      ..color = const Color(0x22FFFFFF)
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(w * 0.08, groundY),
      Offset(w * 0.92, groundY),
      linePaint,
    );

    final cx = w * 0.50;
    final iconPaint = Paint()
      ..color = const Color(0xFFD9822B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx - 26, groundY - 14),
        width: 28,
        height: 18,
      ),
      iconPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + 26, groundY - 14),
        width: 28,
        height: 18,
      ),
      iconPaint,
    );

    canvas.drawCircle(
      Offset(cx + 12, groundY - 56),
      5.5,
      iconPaint,
    );

    final riderPath = Path()
      ..moveTo(cx + 6, groundY - 45)
      ..lineTo(cx - 10, groundY - 35)
      ..lineTo(cx + 3, groundY - 26)
      ..lineTo(cx - 3, groundY - 18);
    canvas.drawPath(riderPath, iconPaint);

    final armPath = Path()
      ..moveTo(cx + 4, groundY - 43)
      ..lineTo(cx + 17, groundY - 33);
    canvas.drawPath(armPath, iconPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
