import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/media_picker_sheet.dart';
import '../../core/widgets/sync_error_banner.dart';
import '../../core/widgets/trip_media_gallery.dart';
import '../../core/widgets/trip_route_map_preview.dart';
import '../../l10n/app_localizations.dart';
import '../../models/bike_diary_models.dart';
import '../../providers/bike_diary_provider.dart';
import '../../providers/garage_provider.dart';
import '../../providers/media_storage_provider.dart';
import '../../providers/profile_provider.dart';
import '../home/home_screen.dart';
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
          l10n.tr('Delete Trip?', 'Видалити поїздку?'),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          l10n.tr(
            'Are you sure you want to remove "${data.title}" from your Ride Diary?',
            'Ви впевнені, що хочете прибрати "${data.title}" зі щоденника поїздок?',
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

    if (confirmed == true && context.mounted) {
      final diaryProvider = context.read<BikeDiaryProvider>();
      final garageProvider = context.read<GarageProvider>();
      final ok = await diaryProvider.deleteTrip(data.id);
      if (!context.mounted) return;
      if (ok) {
        await garageProvider.applyTripDistance(
          bikeId: data.bikeId,
          bikeName: data.bikeName,
          distanceDeltaKm: -data.distanceKm,
        );
        if (context.mounted) _onGoBack(context);
      } else {
        showMutationErrorSnackBar(context, diaryProvider.mutationError);
      }
    }
  }

  Future<void> _editNotesDialog(BuildContext context, TripModel data) async {
    final l10n = context.l10nRead;
    final controller = TextEditingController(text: data.notes);
    final updatedNotes = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF151A16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFF28322B)),
        ),
        title: Text(
          l10n.tr('Edit Notes & Comments', 'Редагувати нотатки'),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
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
            child: Text(
              l10n.cancel,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: Text(
              l10n.save,
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    if (updatedNotes != null && context.mounted) {
      final diaryProvider = context.read<BikeDiaryProvider>();
      final ok = await diaryProvider
          .updateTrip(data.copyWith(notes: updatedNotes));
      if (context.mounted && !ok) {
        showMutationErrorSnackBar(context, diaryProvider.mutationError);
      }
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
            final l10n = context.l10n;
            final data = provider.getTripById(tripId);
            if (data == null) {
              return Scaffold(
                backgroundColor: AppColors.background,
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => _onGoBack(context),
                    child: Text(
                      l10n.tr('Back to Ride Diary', 'До щоденника поїздок'),
                    ),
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
                      Text(
                        l10n.tr('Ride statistics', 'Статистика поїздки'),
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 16.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildStatisticsGrid(context, data),
                      const SizedBox(height: 16),
                      _buildNotesCard(context, data),
                      const SizedBox(height: 18),
                      _buildMediaSection(context, data),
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
        Expanded(
          child: Text(
            context.l10n.tr('Trip Details', 'Деталі поїздки'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.bold,
              letterSpacing: -0.3,
            ),
          ),
        ),
      ],
    );
  }

  void _openRouteOnMap(BuildContext context, TripModel data) {
    if (data.routePoints.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF1F2721),
          content: Text(
            context.l10nRead.tr(
              'This trip has no saved GPS route points.',
              'Ця поїздка не має збереженого GPS-маршруту.',
            ),
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
      return;
    }

    context.read<BikeDiaryProvider>().showTripOnMap(data);
    final route = ModalRoute.of(context);
    if (route != null && !route.isFirst) {
      Navigator.of(context).popUntil((r) => r.isFirst);
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const HomeScreen()),
      );
    }
  }

  Widget _buildHeroPillButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: const Color(0xD9101612),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 11,
            vertical: 7,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                color: AppColors.primary,
                size: 15,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroMap(BuildContext context, TripModel data) {
    final l10n = context.l10n;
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
          TripRouteMapPreview(
            routePoints: data.routePoints,
            accentColor: data.accentColor,
            boundsPadding: const EdgeInsets.fromLTRB(28, 56, 28, 76),
            strokeWidth: 4.2,
            fallback: CustomPaint(
              painter: _TripDetailMapPainter(routeColor: data.accentColor),
            ),
          ),
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _buildHeroPillButton(
                      icon: Icons.map_outlined,
                      label: l10n.tr('On Map', 'На карті'),
                      onTap: () => _openRouteOnMap(context, data),
                    ),
                  ),
                ),
                Flexible(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: _buildHeroPillButton(
                          icon: Icons.edit_outlined,
                          label: l10n.edit,
                          onTap: () =>
                              TripFormSheet.show(context, existingTrip: data),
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
              ],
            ),
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xD9101612),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          data.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${l10n.tripDateTimeLabel(data)} · ${l10n.bikeDisplayLabel(data.bikeName)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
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
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatisticsGrid(BuildContext context, TripModel data) {
    final l10n = context.l10n;
    final profile = context.maybeWatchProfile();
    final distanceLabel =
        profile?.formatDistanceValue(data.distanceKm) ??
        data.distanceKm.toStringAsFixed(1);
    final distanceUnit = profile?.distanceUnit ?? 'km';
    final avgSpeed = profile?.convertSpeed(data.avgSpeedKmh) ?? data.avgSpeedKmh;
    final maxSpeed = profile?.convertSpeed(data.maxSpeedKmh) ?? data.maxSpeedKmh;
    final speedUnit = profile?.speedUnit ?? 'km/h';
    final elevation =
        (profile?.convertElevation(data.elevationGainM.toDouble()) ??
                data.elevationGainM.toDouble())
            .round();
    final elevationUnit = profile?.elevationUnit ?? 'm';

    final stats = <_StatCard>[
      _StatCard(
        icon: Icons.access_time_rounded,
        label: l10n.tr('TOTAL TIME', 'ЗАГАЛЬНИЙ ЧАС'),
        value: data.formattedDuration,
      ),
      _StatCard(
        icon: Icons.route_rounded,
        iconColor: AppColors.primary,
        label: l10n.tr('DISTANCE', 'ДИСТАНЦІЯ'),
        value: '$distanceLabel $distanceUnit',
        valueColor: AppColors.primary,
      ),
      _StatCard(
        icon: Icons.speed_rounded,
        label: l10n.tr('AVG SPEED', 'СЕР. ШВИДКІСТЬ'),
        value: '${avgSpeed.toStringAsFixed(1)} $speedUnit',
      ),
      _StatCard(
        icon: Icons.bolt_rounded,
        label: l10n.tr('MAX SPEED', 'МАКС. ШВИДКІСТЬ'),
        value: '${maxSpeed.toStringAsFixed(1)} $speedUnit',
      ),
      _StatCard(
        icon: Icons.terrain_outlined,
        label: l10n.tr('ELEVATION GAIN', 'НАБІР ВИСОТИ'),
        value: '$elevation $elevationUnit',
      ),
      _StatCard(
        icon: Icons.directions_bike_rounded,
        label: l10n.tr('BICYCLE', 'ВЕЛОСИПЕД'),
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
              Expanded(
                child: Text(
                  context.l10n.tr('Notes & Comments', 'Нотатки та коментарі'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => _editNotesDialog(context, data),
                child: Text(
                  context.l10n.edit,
                  style: const TextStyle(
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

  Future<void> _addTripMedia(BuildContext context, TripModel data) async {
    final picked = await pickPhotoOrVideo(
      context,
      title: context.l10nRead.tr(
        'Add Photo or Video',
        'Додати фото або відео',
      ),
    );
    if (picked == null || !context.mounted) return;

    final storage = context.read<MediaStorageProvider>();
    final diary = context.read<BikeDiaryProvider>();
    final uploadedUrl = await storage.uploadTripMedia(
      tripId: data.id,
      file: File(picked.file.path),
      isVideo: picked.isVideo,
    );
    if (!context.mounted) return;

    if (uploadedUrl == null) {
      showMutationErrorSnackBar(context, storage.errorMessage);
      return;
    }

    final ok = await diary.updateTrip(
      data.copyWith(mediaUrls: [...data.mediaUrls, uploadedUrl]),
    );
    if (context.mounted && !ok) {
      showMutationErrorSnackBar(context, diary.mutationError);
    }
  }

  Future<void> _removeTripPhoto(
    BuildContext context,
    TripModel data,
    String url,
  ) async {
    final diary = context.read<BikeDiaryProvider>();
    final storage = context.read<MediaStorageProvider>();
    final nextUrls = List<String>.from(data.mediaUrls)..remove(url);
    final ok = await diary.updateTrip(data.copyWith(mediaUrls: nextUrls));
    if (ok) {
      await storage.deleteFileByUrl(url, tripId: data.id);
    } else if (context.mounted) {
      showMutationErrorSnackBar(context, diary.mutationError);
    }
  }

  Widget _buildMediaSection(BuildContext context, TripModel data) {
    final mediaStorage = context.watch<MediaStorageProvider>();
    final diary = context.watch<BikeDiaryProvider>();
    final isUploading = mediaStorage.isUploading;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (diary.hasPendingSync)
          OfflinePendingSyncBanner(
            pendingCount: diary.pendingMediaCount + diary.pendingTripCount,
            isSyncing: diary.isSyncingOffline,
            onSyncPressed: diary.syncPendingOfflineData,
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                context.l10n.tr('Media & Photos', 'Медіа та фото'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 16.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: isUploading ? null : () => _addTripMedia(context, data),
              child: Text(
                isUploading
                    ? context.l10n.tr(
                        'Uploading ${(mediaStorage.progress * 100).round()}%',
                        'Завантаження ${(mediaStorage.progress * 100).round()}%',
                      )
                    : context.l10n.tr('+ Add', '+ Додати'),
                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (data.mediaUrls.isNotEmpty)
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: data.mediaUrls.map((url) {
              return TripMediaThumbnailTile(
                url: url,
                onRemove: () => _removeTripPhoto(context, data, url),
              );
            }).toList(),
          )
        else
          InkWell(
            onTap: isUploading ? null : () => _addTripMedia(context, data),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
              decoration: BoxDecoration(
                color: const Color(0xFF141815),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: const Color(0xFF222924),
                  width: 1.0,
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.perm_media_outlined,
                    color: AppColors.textSecondary,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      context.l10n.tr(
                        'No photos or videos added yet',
                        'Фото чи відео ще не додано',
                      ),
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ],
              ),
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
