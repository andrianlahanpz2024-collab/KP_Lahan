import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';

import '../config/supabase_config.dart';

/// Медіа-помічник для гібридного офлайн-режиму: копіювання файлів у локальну папку застосунку (`path_provider`)
/// та перевірка мережевого з'єднання перед вивантаженням у хмару.
class OfflineMediaService {
  static const Set<String> videoExtensions = {
    'mp4',
    'mov',
    'm4v',
    'webm',
    'mkv',
    'avi',
    '3gp',
  };

  final Future<Directory> Function()? directoryProvider;
  final Future<bool> Function()? connectivityCheck;

  const OfflineMediaService({
    this.directoryProvider,
    this.connectivityCheck,
  });

  static bool isRemoteUrl(String pathOrUrl) {
    final lower = pathOrUrl.trim().toLowerCase();
    return lower.startsWith('http://') || lower.startsWith('https://');
  }

  static bool isLocalFilePath(String pathOrUrl) {
    final trimmed = pathOrUrl.trim();
    if (trimmed.isEmpty || isRemoteUrl(trimmed)) return false;
    return trimmed.startsWith('/') ||
        trimmed.startsWith('file://') ||
        RegExp(r'^[a-zA-Z]:[\\/]').hasMatch(trimmed);
  }

  static String normalizeLocalPath(String pathOrFileUri) {
    final trimmed = pathOrFileUri.trim();
    if (trimmed.startsWith('file://')) {
      return Uri.parse(trimmed).toFilePath();
    }
    return trimmed;
  }

  static bool isVideoUrlOrPath(String urlOrPath) {
    final cleaned = urlOrPath.split('?').first.split('#').first.trim();
    final dot = cleaned.lastIndexOf('.');
    if (dot == -1 || dot == cleaned.length - 1) return false;
    final ext = cleaned
        .substring(dot + 1)
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]'), '');
    return videoExtensions.contains(ext);
  }

  static String sanitizeExtension(
    String path, {
    required bool isVideo,
  }) {
    final fallback = isVideo ? 'mp4' : 'jpg';
    final cleaned = path.split('?').first.split('#').first;
    final dot = cleaned.lastIndexOf('.');
    if (dot == -1 || dot == cleaned.length - 1) return fallback;
    final ext = cleaned
        .substring(dot + 1)
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]'), '');
    if (ext.isEmpty) return fallback;
    if (isVideo && !videoExtensions.contains(ext)) return 'mp4';
    return ext;
  }

  static String contentTypeForExtension(
    String ext, {
    required bool isVideo,
  }) {
    if (!isVideo) {
      return switch (ext) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        'gif' => 'image/gif',
        _ => 'image/jpeg',
      };
    }
    return switch (ext) {
      'mov' => 'video/quicktime',
      'webm' => 'video/webm',
      'mkv' => 'video/x-matroska',
      '3gp' => 'video/3gpp',
      'avi' => 'video/x-msvideo',
      _ => 'video/mp4',
    };
  }

  static bool isNetworkException(Object error) {
    if (error is SocketException ||
        error is HttpException ||
        error is HandshakeException) {
      return true;
    }
    final msg = error.toString().toLowerCase();
    return msg.contains('socketexception') ||
        msg.contains('failed host lookup') ||
        msg.contains('network is unreachable') ||
        msg.contains('connection refused') ||
        msg.contains('connection reset') ||
        msg.contains('timed out') ||
        msg.contains('timeoutexception') ||
        msg.contains('unavailable') ||
        msg.contains('clientexception');
  }

  /// Перевіряє доступність мережі. У середовищі `FLUTTER_TEST` за замовчуванням повертає `true`,
  /// якщо не передано власний [connectivityCheck].
  Future<bool> hasInternetConnection() async {
    if (connectivityCheck != null) {
      return connectivityCheck!();
    }
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      return true;
    }
    if (kIsWeb) return true;
    try {
      final host = SupabaseConfig.isConfigured
          ? Uri.parse(SupabaseConfig.url).host
          : 'dns.google';
      final result = await InternetAddress.lookup(
        host.isNotEmpty ? host : 'dns.google',
      ).timeout(const Duration(seconds: 2));
      return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Копіює медіафайл у постійну директорію застосунку (`getApplicationDocumentsDirectory`),
  /// щоб він гарантовано зберігся в офлайні до появи інтернету.
  Future<String> persistToAppMediaDir({
    required File sourceFile,
    required String tripId,
    required bool isVideo,
  }) async {
    final baseDir = directoryProvider != null
        ? await directoryProvider!()
        : await getApplicationDocumentsDirectory();
    final safeTripId = tripId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final targetDir = Directory(
      '${baseDir.path}${Platform.pathSeparator}offline_trip_media'
      '${Platform.pathSeparator}$safeTripId',
    );
    if (!targetDir.existsSync()) {
      targetDir.createSync(recursive: true);
    }

    final ext = sanitizeExtension(sourceFile.path, isVideo: isVideo);
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final destPath =
        '${targetDir.path}${Platform.pathSeparator}media_$stamp.$ext';
    final copied = sourceFile.copySync(destPath);
    return copied.path;
  }

  /// Безпечно видаляє тимчасовий офлайн-файл після успішного завантаження в хмару.
  Future<void> deleteLocalFile(String path) async {
    if (!isLocalFilePath(path)) return;
    try {
      final file = File(normalizeLocalPath(path));
      if (file.existsSync()) {
        file.deleteSync();
      }
    } catch (_) {}
  }
}
