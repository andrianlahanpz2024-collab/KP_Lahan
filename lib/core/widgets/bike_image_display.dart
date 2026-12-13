import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../services/offline_media_service.dart';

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
              child: CircularProgressIndicator(strokeWidth: 2),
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
