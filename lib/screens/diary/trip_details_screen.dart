import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../models/bike_diary_models.dart';
import '../../providers/bike_diary_provider.dart';
import 'ride_diary_screen.dart';
import 'trip_form_sheet.dart';

/// Екран перегляду та редагування деталей поїздки (Read / Update / Delete Trip, з GridView для статистики)
class TripDetailsScreen extends StatelessWidget {
  final String? tripId;

  const TripDetailsScreen({
    super.key,
    this.tripId,
  });

  void _onGoBack(BuildContext context) {
    final route = ModalRoute.of(context);
    if (route != null && !route.isFirst) {
      Navigator.of(context).pop();
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const RideDiaryScreen()),
      );
    }
  }

  Future<void> _confirmDeleteTrip(BuildContext context, TripModel data) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF151A16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFF28322B)),
        ),
        title: const Text(
          'Delete Trip?',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Are you sure you want to remove "${data.title}" from your Ride Diary?',
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13.5),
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
                color: Color(0xFFFF5A5A),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      context.read<BikeDiaryProvider>().deleteTrip(data.id);
      _onGoBack(context);
    }
  }

  Future<void> _editNotesDialog(BuildContext context, TripModel data) async {
    final controller = TextEditingController(text: data.notes);
    final updatedNotes = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF151A16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFF28322B)),
        ),
        title: const Text(
          'Edit Notes & Comments',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: TextField(
          controller: controller,
          maxLines: 4,
          style: const TextStyle(color: Colors.white, fontSize: 14),
          cursorColor: AppColors.primary,
          decoration: InputDecoration(
            filled: true,
            fillColor: AppColors.surfaceInput,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.border),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text(
              'Save',
              style: TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    if (updatedNotes != null && context.mounted) {
      context
          .read<BikeDiaryProvider>()
          .updateTrip(data.copyWith(notes: updatedNotes));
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
        child: Consumer<BikeDiaryProvider>(
          builder: (context, provider, _) {
            final data = provider.getTripById(tripId);
            if (data == null) {
              return Scaffold(
                backgroundColor: AppColors.background,
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => _onGoBack(context),
                    child: const Text('Back to Ride Diary'),
                  ),
                ),
              );
            }

            return Scaffold(
              backgroundColor: AppColors.background,
              body: SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18.0,
                    vertical: 12.0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildHeader(context),
                      const SizedBox(height: 16),
                      _buildHeroMap(context, data),
                      const SizedBox(height: 20),
                      const Text(
                        'Ride statistics',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 16.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildStatisticsGrid(data),
                      const SizedBox(height: 16),
                      _buildNotesCard(context, data),
                      const SizedBox(height: 18),
                      _buildMediaSection(),
                      const SizedBox(height: 20),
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

  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        Material(
          color: AppColors.surfaceInput,
          shape: const CircleBorder(),
          child: InkWell(
            onTap: () => _onGoBack(context),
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
          'Trip Details',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 22,
            fontWeight: FontWeight.bold,
            letterSpacing: -0.3,
          ),
        ),
      ],
    );
  }

  Widget _buildHeroMap(BuildContext context, TripModel data) {
    return Container(
      height: 218,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF222E25),
          width: 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: _TripDetailMapPainter(routeColor: data.accentColor),
          ),
          Positioned(
            top: 12,
            right: 12,
            child: Row(
              children: [
                Material(
                  color: const Color(0xD9101612),
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    onTap: () => TripFormSheet.show(context, existingTrip: data),
                    borderRadius: BorderRadius.circular(20),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 7,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.edit_outlined,
                            color: AppColors.primary,
                            size: 15,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'Edit',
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
                const SizedBox(width: 8),
                Material(
                  color: const Color(0xCC3B1816),
                  shape: const CircleBorder(
                    side: BorderSide(color: Color(0x886A2824), width: 1.0),
                  ),
                  child: InkWell(
                    onTap: () => _confirmDeleteTrip(context, data),
                    customBorder: const CircleBorder(),
                    child: const SizedBox(
                      width: 36,
                      height: 36,
                      child: Icon(
                        Icons.delete_outline_rounded,
                        color: Color(0xFFFF5A5A),
                        size: 18,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 12,
            bottom: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xD9101612),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    data.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${data.dateTimeLabel} · ${data.bikeName}',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 12,
            bottom: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xD9101612),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'BIKE DIARY MAPS',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatisticsGrid(TripModel data) {
    final stats = <_StatCard>[
      _StatCard(
        icon: Icons.access_time_rounded,
        label: 'TOTAL TIME',
        value: data.formattedDuration,
      ),
      _StatCard(
        icon: Icons.route_rounded,
        iconColor: AppColors.primary,
        label: 'DISTANCE',
        value: '${data.distanceKm.toStringAsFixed(1)} km',
        valueColor: AppColors.primary,
      ),
      _StatCard(
        icon: Icons.speed_rounded,
        label: 'AVG SPEED',
        value: '${data.avgSpeedKmh.toStringAsFixed(1)} km/h',
      ),
      _StatCard(
        icon: Icons.bolt_rounded,
        label: 'MAX SPEED',
        value: '${data.maxSpeedKmh.toStringAsFixed(1)} km/h',
      ),
      _StatCard(
        icon: Icons.terrain_outlined,
        label: 'ELEVATION GAIN',
        value: '${data.elevationGainM} m',
      ),
      _StatCard(
        icon: Icons.directions_bike_rounded,
        label: 'BICYCLE',
        value: data.bikeName,
      ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: stats.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        mainAxisExtent: 82,
      ),
      itemBuilder: (_, index) => stats[index],
    );
  }

  Widget _buildNotesCard(BuildContext context, TripModel data) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF141815),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFF222924),
          width: 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Notes & Comments',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              GestureDetector(
                onTap: () => _editNotesDialog(context, data),
                child: const Text(
                  'Edit',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            data.notes,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMediaSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Media & Photos',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16.5,
                fontWeight: FontWeight.bold,
              ),
            ),
            GestureDetector(
              onTap: () {},
              child: const Text(
                '+ Add',
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: 122,
            height: 82,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const CustomPaint(painter: _RideClipThumbnailPainter()),
                Center(
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: const BoxDecoration(
                      color: Color(0xCCFFFFFF),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.pause_rounded,
                      color: Color(0xFF202522),
                      size: 16,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: const SizedBox(
            width: 122,
            height: 82,
            child: CustomPaint(painter: _SunriseThumbnailPainter()),
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final Color valueColor;

  const _StatCard({
    required this.icon,
    this.iconColor = AppColors.textSecondary,
    required this.label,
    required this.value,
    this.valueColor = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
      decoration: BoxDecoration(
        color: const Color(0xFF141815),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF222924),
          width: 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(icon, size: 13.5, color: iconColor),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: valueColor,
              fontSize: 16.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _TripDetailMapPainter extends CustomPainter {
  final Color routeColor;

  const _TripDetailMapPainter({required this.routeColor});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..color = const Color(0xFF18221A),
    );

    final parkPaint1 = Paint()..color = const Color(0xFF213425);
    final parkPaint2 = Paint()..color = const Color(0xFF1D2B20);

    canvas.save();
    canvas.translate(w * 0.25, h * 0.34);
    canvas.rotate(0.14);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: w * 0.28, height: h * 0.46),
        const Radius.circular(20),
      ),
      parkPaint1,
    );
    canvas.restore();

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.59, h * 0.08, w * 0.34, h * 0.48),
        const Radius.circular(20),
      ),
      parkPaint2,
    );

    final roadPaint = Paint()
      ..color = const Color(0xFF333E36)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    roadPaint.strokeWidth = 14;
    canvas.drawLine(
      Offset(-10, h * 0.72),
      Offset(w + 10, h * 0.45),
      roadPaint,
    );

    roadPaint.strokeWidth = 16;
    canvas.drawLine(
      Offset(w * 0.48, -10),
      Offset(w * 0.38, h + 10),
      roadPaint,
    );

    final routePaint = Paint()
      ..color = routeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path1 = Path()
      ..moveTo(w * 0.19, h * 0.75)
      ..lineTo(w * 0.31, h * 0.53)
      ..lineTo(w * 0.54, h * 0.76);
    canvas.drawPath(path1, routePaint);

    final path2 = Path()
      ..moveTo(w * 0.53, h * 0.65)
      ..lineTo(w * 0.66, h * 0.34)
      ..lineTo(w * 0.81, h * 0.44);
    canvas.drawPath(path2, routePaint);

    final dotCenter = Offset(w * 0.54, h * 0.99);
    canvas.drawCircle(
      dotCenter,
      20,
      Paint()..color = routeColor.withValues(alpha: 0.25),
    );
    canvas.drawCircle(
      dotCenter,
      11,
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      dotCenter,
      6.5,
      Paint()..color = routeColor,
    );
  }

  @override
  bool shouldRepaint(covariant _TripDetailMapPainter oldDelegate) {
    return oldDelegate.routeColor != routeColor;
  }
}

class _RideClipThumbnailPainter extends CustomPainter {
  const _RideClipThumbnailPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF474636),
            Color(0xFF8B8472),
            Color(0xFFA69F8F),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h * 0.28),
      Paint()..color = const Color(0x66272B1F),
    );

    final framePaint = Paint()
      ..color = const Color(0xFFECECE8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    final tirePaint = Paint()
      ..color = const Color(0xFF282A27)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;

    canvas.drawCircle(Offset(w * 0.34, h * 0.56), 14, tirePaint);
    canvas.drawCircle(Offset(w * 0.72, h * 0.58), 15, tirePaint);

    canvas.drawLine(
      Offset(w * 0.34, h * 0.56),
      Offset(w * 0.68, h * 0.26),
      framePaint,
    );
    canvas.drawLine(
      Offset(w * 0.52, h * 0.54),
      Offset(w * 0.72, h * 0.58),
      framePaint,
    );

    canvas.drawLine(
      Offset(w * 0.96, h * 0.64),
      Offset(w * 0.80, h * 0.35),
      Paint()
        ..color = const Color(0xFF1D2024)
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _SunriseThumbnailPainter extends CustomPainter {
  const _SunriseThumbnailPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF42546A),
            Color(0xFFD99452),
            Color(0xFFF6C873),
            Color(0xFF534822),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    final sunCenter = Offset(w * 0.32, h * 0.42);
    canvas.drawCircle(
      sunCenter,
      24,
      Paint()..color = const Color(0x55FFF2B2),
    );
    canvas.drawCircle(
      sunCenter,
      6,
      Paint()..color = const Color(0xFFFFFBE6),
    );

    final hillPath = Path()
      ..moveTo(0, h * 0.72)
      ..quadraticBezierTo(w * 0.42, h * 0.58, w * 0.80, h * 0.66)
      ..lineTo(w, h * 0.62)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    canvas.drawPath(
      hillPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF4A4E24),
            Color(0xFF282D18),
          ],
        ).createShader(Rect.fromLTWH(0, h * 0.55, w, h * 0.45)),
    );

    final treePaint = Paint()..color = const Color(0xFF1F2217);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.85, h * 0.54), width: 14, height: 22),
      treePaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.50, h * 0.62), width: 10, height: 15),
      treePaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
