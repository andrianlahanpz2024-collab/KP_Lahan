import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/media_storage_provider.dart';
import '../../services/offline_media_service.dart';
import '../theme/app_colors.dart';
import 'bike_image_display.dart';

/// Плитка фото або відео поїздки з кнопкою перегляду та опційним видаленням
class TripMediaThumbnailTile extends StatelessWidget {
  final String url;
  final double width;
  final double height;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  const TripMediaThumbnailTile({
    super.key,
    required this.url,
    this.width = 122,
    this.height = 82,
    this.onTap,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isVideo = MediaStorageProvider.isVideoUrlOrPath(url);
    final isLocalPending = OfflineMediaService.isLocalFilePath(url);

    return Stack(
      children: [
        Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap ?? () => showTripMediaPreviewDialog(context, url),
            child: SizedBox(
              width: width,
              height: height,
              child: isVideo
                  ? _VideoThumbnailBox(label: l10n.tr('VIDEO', 'ВІДЕО'))
                  : BikeImageDisplay(
                      imageUrl: url,
                      fallback: const ColoredBox(
                        color: Color(0xFF141815),
                        child: Icon(
                          Icons.broken_image_outlined,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
            ),
          ),
        ),
        if (isLocalPending)
          Positioned(
            right: 4,
            bottom: 4,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xCC121713),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF3E4C42), width: 0.8),
              ),
              child: const Icon(
                Icons.cloud_off_rounded,
                color: Color(0xFFF5A623),
                size: 12,
              ),
            ),
          ),
        if (onRemove != null)
          Positioned(
            top: 4,
            right: 4,
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: Color(0xBF000000),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.close_rounded,
                  color: Colors.white,
                  size: 14,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _VideoThumbnailBox extends StatelessWidget {
  final String label;

  const _VideoThumbnailBox({required this.label});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF19261D),
            Color(0xFF111813),
          ],
        ),
        border: Border.all(color: const Color(0xFF283A2E)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Color(0xD9FFFFFF),
                shape: BoxShape.circle,
              ),
              child: Padding(
                padding: EdgeInsets.all(6),
                child: Icon(
                  Icons.play_arrow_rounded,
                  color: Color(0xFF141A15),
                  size: 20,
                ),
              ),
            ),
          ),
          Positioned(
            left: 6,
            bottom: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xB30D120E),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.videocam_rounded,
                    color: AppColors.primary,
                    size: 11,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Відкриває повноекранний перегляд фото або відтворення відео поїздки
Future<void> showTripMediaPreviewDialog(BuildContext context, String url) {
  final isVideo = MediaStorageProvider.isVideoUrlOrPath(url);
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.88),
    builder: (ctx) => Dialog(
      backgroundColor: const Color(0xFF121713),
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xFF242E27)),
      ),
      clipBehavior: Clip.antiAlias,
      child: isVideo
          ? _TripVideoPlayerContent(url: url)
          : _TripPhotoViewerContent(url: url),
    ),
  );
}

class _TripPhotoViewerContent extends StatelessWidget {
  final String url;

  const _TripPhotoViewerContent({required this.url});

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.78;
    return Stack(
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: InteractiveViewer(
            child: BikeImageDisplay(
              imageUrl: url,
              fit: BoxFit.contain,
              fallback: const SizedBox(
                height: 240,
                child: Center(
                  child: Icon(
                    Icons.broken_image_outlined,
                    color: AppColors.textSecondary,
                    size: 40,
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: 8,
          right: 8,
          child: IconButton(
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xBF000000),
            ),
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, color: Colors.white),
          ),
        ),
      ],
    );
  }
}

class _TripVideoPlayerContent extends StatefulWidget {
  final String url;

  const _TripVideoPlayerContent({required this.url});

  @override
  State<_TripVideoPlayerContent> createState() =>
      _TripVideoPlayerContentState();
}

class _TripVideoPlayerContentState extends State<_TripVideoPlayerContent> {
  VideoPlayerController? _controller;
  bool _isInitialized = false;
  bool _hasError = false;
  bool _isDisposed = false;

  @override
  void initState() {
    super.initState();
    _initController();
  }

  Future<void> _initController() async {
    final controller = OfflineMediaService.isLocalFilePath(widget.url)
        ? VideoPlayerController.file(
            File(OfflineMediaService.normalizeLocalPath(widget.url)),
          )
        : VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _controller = controller;
    controller.addListener(_handleControllerUpdate);
    try {
      await controller.initialize();
      if (_isDisposed || !mounted) {
        controller.removeListener(_handleControllerUpdate);
        await controller.dispose();
        return;
      }
      setState(() => _isInitialized = true);
      await controller.play();
    } catch (_) {
      if (_isDisposed || !mounted) return;
      setState(() => _hasError = true);
    }
  }

  void _handleControllerUpdate() {
    final controller = _controller;
    if (_isDisposed || !mounted || controller == null) return;
    if (controller.value.hasError && !_hasError) {
      setState(() => _hasError = true);
    }
  }

  Future<void> _togglePlayPause() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (controller.value.isPlaying) {
      await controller.pause();
    } else {
      final duration = controller.value.duration;
      if (duration > Duration.zero && controller.value.position >= duration) {
        await controller.seekTo(Duration.zero);
      }
      await controller.play();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    final controller = _controller;
    _controller = null;
    if (controller != null) {
      controller.removeListener(_handleControllerUpdate);
      controller.dispose();
    }
    super.dispose();
  }

  String _formatClipDuration(Duration d) {
    final totalSecs = d.inSeconds;
    final mins = (totalSecs ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSecs % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final controller = _controller;
    final maxDialogHeight = MediaQuery.of(context).size.height * 0.78;
    final ratio =
        (controller != null && controller.value.aspectRatio > 0)
            ? controller.value.aspectRatio
            : 16 / 9;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxDialogHeight),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  l10n.tr('Ride Video', 'Відео поїздки'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_hasError)
              _buildErrorView(l10n)
            else if (!_isInitialized || controller == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 60),
                child: CircularProgressIndicator(color: AppColors.primary),
              )
            else ...[
              Flexible(
                child: Center(
                  heightFactor: 1.0,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: AspectRatio(
                      aspectRatio: ratio,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _togglePlayPause,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            VideoPlayer(controller),
                            ValueListenableBuilder<VideoPlayerValue>(
                              valueListenable: controller,
                              builder: (_, value, _) {
                                if (value.isBuffering) {
                                  return const Center(
                                    child: CircularProgressIndicator(
                                      color: AppColors.primary,
                                      strokeWidth: 2.5,
                                    ),
                                  );
                                }
                                if (!value.isPlaying) {
                                  return Center(
                                    child: Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: const BoxDecoration(
                                        color: Color(0x99000000),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.play_arrow_rounded,
                                        color: Colors.white,
                                        size: 32,
                                      ),
                                    ),
                                  );
                                }
                                return const SizedBox.shrink();
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              VideoProgressIndicator(
                controller,
                allowScrubbing: true,
                colors: const VideoProgressColors(
                  playedColor: AppColors.primary,
                  bufferedColor: Color(0xFF2B3A30),
                  backgroundColor: Color(0xFF1A221D),
                ),
              ),
              const SizedBox(height: 8),
              ValueListenableBuilder<VideoPlayerValue>(
                valueListenable: controller,
                builder: (_, value, _) {
                  final playing = value.isPlaying;
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${_formatClipDuration(value.position)} / '
                        '${_formatClipDuration(value.duration)}',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      IconButton(
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFF1B2B1F),
                        ),
                        onPressed: _togglePlayPause,
                        icon: Icon(
                          playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          color: AppColors.primary,
                          size: 28,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildErrorView(AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.videocam_off_outlined,
            color: AppColors.textSecondary,
            size: 40,
          ),
          const SizedBox(height: 10),
          Text(
            l10n.tr('Unable to play video', 'Не вдалося відтворити відео'),
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
