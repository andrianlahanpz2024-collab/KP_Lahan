import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../models/bike_diary_models.dart';
import '../../services/offline_media_service.dart';
import '../theme/app_colors.dart';

/// Універсальне відображення медіа: пріоритетно URL із хмари, далі локальний файл (офлайн-режим), asset або fallback
class BikeImageDisplay extends StatelessWidget {
  final String? imageUrl;
  final String? imageAsset;
  final Widget fallback;
  final BoxFit fit;

  const BikeImageDisplay({
    super.key,
    this.imageUrl,
    this.imageAsset,
    required this.fallback,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim();
    if (url != null && url.isNotEmpty) {
      if (OfflineMediaService.isRemoteUrl(url)) {
        return Image.network(
          url,
          fit: fit,
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return const Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            );
          },
          errorBuilder: (_, _, _) => _assetOrFallback(),
        );
      }
      if (!kIsWeb && OfflineMediaService.isLocalFilePath(url)) {
        final localFile = File(OfflineMediaService.normalizeLocalPath(url));
        if (localFile.existsSync()) {
          return Image.file(
            localFile,
            fit: fit,
            errorBuilder: (_, _, _) => _assetOrFallback(),
          );
        }
      }
    }
    return _assetOrFallback();
  }

  Widget _assetOrFallback() {
    if (imageAsset != null && imageAsset!.isNotEmpty) {
      return Image.asset(
        imageAsset!,
        fit: fit,
        errorBuilder: (_, _, _) => fallback,
      );
    }
    return fallback;
  }
}

/// Компактна мініатюра фото велосипеда для карток і списків вибору з фолбеком на іконку
class BikePhotoThumbnail extends StatelessWidget {
  final BikeModel? bike;
  final bool isNoBike;
  final double size;
  final double borderRadius;
  final bool isSelected;
  final double fallbackIconSize;
  final Color? fallbackIconColor;

  const BikePhotoThumbnail({
    super.key,
    required this.bike,
    this.isNoBike = false,
    this.size = 42,
    this.borderRadius = 12,
    this.isSelected = false,
    this.fallbackIconSize = 22,
    this.fallbackIconColor,
  });

  @override
  Widget build(BuildContext context) {
    final target = bike;
    final hasPhoto = target != null &&
        ((target.imageUrl?.trim().isNotEmpty ?? false) ||
            (target.imageAsset?.trim().isNotEmpty ?? false));
    final resolvedIconColor = fallbackIconColor ??
        (isSelected ? AppColors.primary : AppColors.textSecondary);
    final fallback = Center(
      child: Icon(
        isNoBike
            ? Icons.do_not_disturb_on_outlined
            : Icons.directions_bike_rounded,
        color: resolvedIconColor,
        size: fallbackIconSize,
      ),
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: isSelected ? const Color(0xFF142D1B) : const Color(0xFF0F1712),
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: isSelected
              ? AppColors.primary.withValues(alpha: 0.65)
              : const Color(0xFF243628),
          width: 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: hasPhoto
          ? BikeImageDisplay(
              imageUrl: target.imageUrl,
              imageAsset: target.imageAsset,
              fallback: fallback,
            )
          : fallback,
    );
  }
}
