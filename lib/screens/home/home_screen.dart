import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_bottom_nav.dart';
import '../../core/widgets/option_picker_sheet.dart';
import '../../models/bike_diary_models.dart';
import '../../providers/bike_diary_provider.dart';
import '../../providers/garage_provider.dart';
import '../diary/trip_form_sheet.dart';
import 'marker_form_sheet.dart';

enum _MarkerVisibilityMode {
  all,
  markersOnly,
  hidden,
}

/// Головний екран (Home / Map Screen)
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Timer? _trackingTimer;
  bool _isTracking = false;
  int _elapsedSeconds = 0;
  bool _isPlacingMarker = false;
  _MarkerVisibilityMode _markerVisibility = _MarkerVisibilityMode.all;

  @override
  void dispose() {
    _trackingTimer?.cancel();
    super.dispose();
  }

  String _formatDuration(int totalSeconds) {
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      final hh = hours.toString().padLeft(2, '0');
      return '$hh:$mm:$ss';
    }
    return '$mm:$ss';
  }

  void _startTracking() {
    _trackingTimer?.cancel();
    setState(() {
      _isTracking = true;
      _elapsedSeconds = 0;
    });
    _trackingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _elapsedSeconds += 1;
      });
    });
  }

  Future<void> _stopTracking() async {
    _trackingTimer?.cancel();
    _trackingTimer = null;
    final recordedSeconds = _elapsedSeconds;
    setState(() {
      _isTracking = false;
      _elapsedSeconds = 0;
    });

    final durationMinutes = math.max(1, (recordedSeconds / 60).ceil());
    final estimatedDistance = double.parse(
      math.max(0.2, recordedSeconds * 0.006).toStringAsFixed(1),
    );
    final activeBikeName =
        context.read<GarageProvider>().activeBike?.fullName ??
        'Trek Marlin 7';

    final savedTitle = await TripFormSheet.show(
      context,
      initialBikeName: activeBikeName,
      initialLocation: 'Lake Union Loop, Seattle',
      initialDurationMinutes: durationMinutes,
      initialDistanceKm: estimatedDistance,
      recordedDurationLabel: _formatDuration(recordedSeconds),
      autofocusTitle: true,
    );

    if (savedTitle != null && savedTitle.isNotEmpty && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF193822),
          content: Text(
            'Trip "$savedTitle" saved to Ride Diary',
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
    }
  }

  Future<void> _pickMarkerVisibility() async {
    final chosen = await showOptionPickerSheet<_MarkerVisibilityMode>(
      context: context,
      title: 'Marker Visibility',
      selectedValue: _markerVisibility,
      items: const [
        OptionPickerItem<_MarkerVisibilityMode>(
          value: _MarkerVisibilityMode.all,
          label: 'Show All',
          subtitle: 'Map markers, chips & Add Marker button',
          icon: Icons.layers_rounded,
        ),
        OptionPickerItem<_MarkerVisibilityMode>(
          value: _MarkerVisibilityMode.markersOnly,
          label: 'Markers Only',
          subtitle: 'Keep pins on map, hide chips & Add Marker',
          icon: Icons.place_outlined,
        ),
        OptionPickerItem<_MarkerVisibilityMode>(
          value: _MarkerVisibilityMode.hidden,
          label: 'Hide All',
          subtitle: 'Hide all markers and marker controls',
          icon: Icons.layers_clear_outlined,
        ),
      ],
    );

    if (chosen != null && mounted) {
      setState(() {
        _markerVisibility = chosen;
        if (chosen != _MarkerVisibilityMode.all) {
          _isPlacingMarker = false;
        }
      });
    }
  }

  Future<void> _onMapTapToPlace(
    TapDownDetails details,
    double width,
    double height,
  ) async {
    if (!_isPlacingMarker || width <= 0 || height <= 0) return;

    final x = (details.localPosition.dx / width).clamp(0.08, 0.92);
    final y = (details.localPosition.dy / height).clamp(0.14, 0.62);
    final dist =
        (math.sqrt(math.pow(x - 0.48, 2) + math.pow(y - 0.305, 2)) * 4.5)
            .clamp(0.1, 15.0);

    setState(() {
      _isPlacingMarker = false;
    });

    await MarkerFormSheet.show(
      context,
      initialX: x,
      initialY: y,
      initialDistanceKm: double.parse(dist.toStringAsFixed(1)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showPins = _markerVisibility != _MarkerVisibilityMode.hidden;
    final showMarkerHud = _markerVisibility == _MarkerVisibilityMode.all;

    return Scaffold(
      backgroundColor: const Color(0xFF142017),
      bottomNavigationBar: const AppBottomNav(currentIndex: 1),
      body: SizedBox.expand(
        child: Consumer<BikeDiaryProvider>(
          builder: (context, provider, _) {
            final markers = provider.markers;

            return Stack(
              fit: StackFit.expand,
              children: [
                // Шар мапи та інтерактивних маркерів
                LayoutBuilder(
                  builder: (context, constraints) {
                    final w = constraints.maxWidth;
                    final h = constraints.maxHeight;

                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        Positioned.fill(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTapDown: _isPlacingMarker
                                ? (details) => _onMapTapToPlace(details, w, h)
                                : null,
                            child: const CustomPaint(
                              painter: _MapBackgroundPainter(),
                            ),
                          ),
                        ),

                        // Маркер: Поточна позиція користувача (біле кільце + зелена точка)
                        Positioned(
                          top: h * 0.305,
                          left: w * 0.48,
                          child: IgnorePointer(
                            child: Container(
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color:
                                        AppColors.primary.withValues(alpha: 0.6),
                                    blurRadius: 10,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                              child: Center(
                                child: Container(
                                  width: 10,
                                  height: 10,
                                  decoration: const BoxDecoration(
                                    color: AppColors.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                        // Користувацькі та стандартні маркери на мапі
                        if (showPins)
                          ...markers.map((marker) {
                            final left =
                                (marker.xFraction * w - 16).clamp(8.0, w - 40.0);
                            final top =
                                (marker.yFraction * h - 16).clamp(8.0, h - 40.0);
                            return Positioned(
                              left: left,
                              top: top,
                              child: IgnorePointer(
                                ignoring: _isPlacingMarker,
                                child: GestureDetector(
                                  onTap: () => MarkerFormSheet.show(
                                    context,
                                    existingMarker: marker,
                                  ),
                                  child: _buildMapMarker(
                                    icon: marker.type.icon,
                                    bgColor: marker.type.color,
                                    iconColor: Colors.black,
                                  ),
                                ),
                              ),
                            );
                          }),
                      ],
                    );
                  },
                ),

                // Основний шар інтерфейсу користувача
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14.0,
                      vertical: 10.0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // ВЕРХНІЙ РЯД: Ready to ride + круглі кнопки праворуч
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _buildReadyToRideChip(),
                                if (_isPlacingMarker) ...[
                                  const SizedBox(height: 8),
                                  _buildPlacementBanner(),
                                ],
                              ],
                            ),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _buildCircularControl(
                                  icon: Icons.filter_center_focus_rounded,
                                ),
                                const SizedBox(height: 10),
                                _buildCircularControl(
                                  icon: Icons.layers_rounded,
                                  onTap: _pickMarkerVisibility,
                                  borderColor: switch (_markerVisibility) {
                                    _MarkerVisibilityMode.all =>
                                      const Color(0xFF26382A),
                                    _MarkerVisibilityMode.markersOnly =>
                                      AppColors.primary,
                                    _MarkerVisibilityMode.hidden =>
                                      AppColors.textSecondary,
                                  },
                                  iconColor: switch (_markerVisibility) {
                                    _MarkerVisibilityMode.all => Colors.white,
                                    _MarkerVisibilityMode.markersOnly =>
                                      AppColors.primary,
                                    _MarkerVisibilityMode.hidden =>
                                      AppColors.textSecondary,
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),

                        // Відштовхує елементи вниз
                        const Spacer(),

                        // СЕРЕДНІЙ РЯД: Плашки відстаней ліворуч та Add Marker праворуч
                        if (showMarkerHud) ...[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxHeight: 112),
                                  child: SingleChildScrollView(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        for (int i = 0;
                                            i < markers.length;
                                            i++) ...[
                                          if (i > 0) const SizedBox(height: 6),
                                          GestureDetector(
                                            onTap: () => MarkerFormSheet.show(
                                              context,
                                              existingMarker: markers[i],
                                            ),
                                            child: _buildDistanceChip(
                                              icon: markers[i].type.icon,
                                              iconColor: markers[i].type.color,
                                              title: markers[i].chipLabel,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              _buildAddMarkerButton(),
                            ],
                          ),
                          const SizedBox(height: 14),
                        ],

                        // КАРТКА ACTIVE BIKE
                        _buildActiveBikeCard(context),

                        if (_isTracking) ...[
                          const SizedBox(height: 10),
                          _buildLiveTrackingBanner(),
                        ],

                        const SizedBox(height: 12),

                        // ГОЛОВНА КНОПКА START / STOP TRACKING
                        _buildTrackingButton(),

                        const SizedBox(height: 6),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildReadyToRideChip() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF142017),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: _isTracking ? AppColors.primary : const Color(0xFF26382A),
          width: 1.0,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 8,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_isTracking)
            Container(
              width: 9,
              height: 9,
              decoration: const BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
              ),
            )
          else
            Transform.rotate(
              angle: -math.pi / 4,
              child: const Icon(
                Icons.navigation_rounded,
                color: AppColors.primary,
                size: 16,
              ),
            ),
          const SizedBox(width: 8),
          Text(
            _isTracking ? 'Recording ride' : 'Ready to ride',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlacementBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF142D1B),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.primary, width: 1.0),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.touch_app_rounded,
            color: AppColors.primary,
            size: 16,
          ),
          const SizedBox(width: 6),
          const Text(
            'Tap map to place marker',
            style: TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => setState(() => _isPlacingMarker = false),
            child: const Text(
              'Cancel',
              style: TextStyle(
                color: AppColors.primary,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCircularControl({
    required IconData icon,
    VoidCallback? onTap,
    Color borderColor = const Color(0xFF26382A),
    Color iconColor = Colors.white,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: const Color(0xFF142017),
          shape: BoxShape.circle,
          border: Border.all(
            color: borderColor,
            width: 1.0,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x40000000),
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Center(
          child: Icon(
            icon,
            color: iconColor,
            size: 20,
          ),
        ),
      ),
    );
  }

  Widget _buildDistanceChip({
    required IconData icon,
    required Color iconColor,
    required String title,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF142017),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF26382A),
          width: 1.0,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 6,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: iconColor, size: 13),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddMarkerButton() {
    return GestureDetector(
      onTap: () {
        setState(() {
          _isPlacingMarker = !_isPlacingMarker;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 9,
        ),
        decoration: BoxDecoration(
          color: _isPlacingMarker
              ? const Color(0xFF142D1B)
              : const Color(0xFF142017),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: _isPlacingMarker
                ? AppColors.primary
                : const Color(0xFF26382A),
            width: 1.0,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x40000000),
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _isPlacingMarker
                  ? Icons.close_rounded
                  : Icons.add_location_alt_outlined,
              color: AppColors.primary,
              size: 16,
            ),
            const SizedBox(width: 5),
            Text(
              _isPlacingMarker ? 'Cancel Place' : 'Add Marker',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickActiveBike(BuildContext context) async {
    final garage = context.read<GarageProvider>();
    if (garage.bikes.isEmpty) return;

    final selectedId = await showOptionPickerSheet<String>(
      context: context,
      title: 'Select Active Bike',
      selectedValue: garage.activeBike?.id,
      items: garage.bikes
          .map(
            (b) => OptionPickerItem<String>(
              value: b.id,
              label: b.fullName,
              subtitle: '${b.typeLabel} · ${b.mileageKm.round()} km',
              icon: Icons.directions_bike_rounded,
            ),
          )
          .toList(),
    );

    if (selectedId != null && mounted) {
      garage.setActiveBike(selectedId);
    }
  }

  Widget _buildActiveBikeCard(BuildContext context) {
    return GestureDetector(
      onTap: () => _pickActiveBike(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF142017),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFF26382A),
            width: 1.0,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x40000000),
              blurRadius: 10,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Мініатюра велосипеда
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: const Color(0xFF0F1712),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFF243628),
                  width: 1.0,
                ),
              ),
              child: const Center(
                child: Icon(
                  Icons.directions_bike_rounded,
                  color: Color(0xFF5AC8FA),
                  size: 22,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'ACTIVE BIKE',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Consumer<GarageProvider>(
                  builder: (context, garage, _) {
                    final activeName =
                        garage.activeBike?.fullName ?? 'Trek Marlin 7';
                    return Text(
                      activeName,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(width: 10),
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

  Widget _buildLiveTrackingBanner() {
    final distanceLabel = (_elapsedSeconds * 0.006).toStringAsFixed(1);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF142017),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.55)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              const Icon(
                Icons.timer_outlined,
                color: AppColors.primary,
                size: 20,
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'ELAPSED TIME',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _formatDuration(_elapsedSeconds),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Text(
                'EST. DISTANCE',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '$distanceLabel km',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTrackingButton() {
    final bgColor =
        _isTracking ? const Color(0xFFE85A45) : AppColors.primary;
    final fgColor = _isTracking ? Colors.white : Colors.black;
    final icon = _isTracking
        ? Icons.stop_circle_outlined
        : Icons.play_circle_outline_rounded;
    final label = _isTracking ? 'Stop Tracking' : 'Start Tracking';

    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: _isTracking ? _stopTracking : _startTracking,
        style: ElevatedButton.styleFrom(
          backgroundColor: bgColor,
          foregroundColor: fgColor,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: fgColor, size: 24),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.2,
                color: fgColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMapMarker({
    required IconData icon,
    required Color bgColor,
    required Color iconColor,
  }) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: bgColor,
        shape: BoxShape.circle,
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Center(
        child: Icon(
          icon,
          color: iconColor,
          size: 17,
        ),
      ),
    );
  }
}

/// Малювальник векторної стилізованої мапи у темних тонах
class _MapBackgroundPainter extends CustomPainter {
  const _MapBackgroundPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Фонове заповнення
    final bgPaint = Paint()..color = const Color(0xFF142017);
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), bgPaint);

    // Міські квартали / парки (заокруглені полігони)
    final blockPaint1 = Paint()..color = const Color(0xFF1D2E23);
    final blockPaint2 = Paint()..color = const Color(0xFF18261C);

    // Верхній лівий квартал
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.12, h * 0.08, w * 0.28, h * 0.14),
        const Radius.circular(24),
      ),
      blockPaint1,
    );

    // Верхній правий квартал
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.55, h * 0.07, w * 0.36, h * 0.13),
        const Radius.circular(24),
      ),
      blockPaint2,
    );

    // Середній лівий квартал
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.12, h * 0.34, w * 0.30, h * 0.14),
        const Radius.circular(24),
      ),
      blockPaint2,
    );

    // Середній правий квартал
    canvas.save();
    canvas.translate(w * 0.72, h * 0.38);
    canvas.rotate(0.12);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset.zero,
          width: w * 0.34,
          height: h * 0.18,
        ),
        const Radius.circular(28),
      ),
      blockPaint1,
    );
    canvas.restore();

    // Сітка доріг
    final roadPaint = Paint()
      ..color = const Color(0xFF2C3E31)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // Головна діагональна дорога зліва направо
    roadPaint.strokeWidth = 20;
    final path1 = Path()
      ..moveTo(-20, h * 0.24)
      ..lineTo(w * 0.44, h * 0.19)
      ..lineTo(w + 20, h * 0.14);
    canvas.drawPath(path1, roadPaint);

    // Вертикальна дорога
    roadPaint.strokeWidth = 24;
    final path2 = Path()
      ..moveTo(w * 0.48, -20)
      ..lineTo(w * 0.40, h * 0.35)
      ..lineTo(w * 0.32, h + 20);
    canvas.drawPath(path2, roadPaint);

    // З'єднувальна дорога через центр
    roadPaint.strokeWidth = 14;
    final path3 = Path()
      ..moveTo(w * 0.36, h * 0.42)
      ..lineTo(w * 0.75, h * 0.54);
    canvas.drawPath(path3, roadPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
