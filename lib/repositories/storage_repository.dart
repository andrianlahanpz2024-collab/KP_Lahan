import 'dart:io';
import 'dart:typed_data';
import 'package:supabase/supabase.dart';
import '../config/supabase_config.dart';

/// Контракт репозиторію для завантаження та видалення файлів у хмарному сховищі
abstract class StorageRepository {
  Future<String> uploadFile({
    required File file,
    required String storagePath,
    String? contentType,
    void Function(double progress)? onProgress,
  });

  Future<String> uploadBytes({
    required Uint8List data,
    required String storagePath,
    String? contentType,
    void Function(double progress)? onProgress,
  });

  Future<void> deleteByUrl(String downloadUrl);
}

/// Supabase Storage реалізація репозиторію хмарного файлового сховища
class SupabaseStorageRepository implements StorageRepository {
  final SupabaseClient? _clientOverride;
  final String _bucket;

  SupabaseStorageRepository({
    SupabaseClient? client,
    String? bucket,
  })  : _clientOverride = client,
        _bucket = (bucket != null && bucket.trim().isNotEmpty)
            ? bucket.trim()
            : SupabaseConfig.storageBucket;

  SupabaseClient get _client {
    if (_clientOverride != null) return _clientOverride;
    if (!SupabaseConfig.isConfigured) {
      throw StateError(
        'Supabase is not configured. Set SupabaseConfig.url and SupabaseConfig.anonKey.',
      );
    }
    var baseUrl = SupabaseConfig.url.trim().replaceAll(RegExp(r'/+$'), '');
    if (baseUrl.endsWith('/rest/v1')) {
      baseUrl = baseUrl.substring(0, baseUrl.length - '/rest/v1'.length);
    }
    return SupabaseClient(baseUrl, SupabaseConfig.anonKey.trim());
  }

  /// Допоміжні методи формування вкладених шляхів усередині bucket
  static String userAvatarPath(String userId, String fileName) =>
      'users/$userId/avatar/$fileName';

  static String bikePhotoPath(String userId, String bikeId, String fileName) =>
      'users/$userId/bikes/$bikeId/$fileName';

  static String tripMediaPath(String userId, String tripId, String fileName) =>
      'users/$userId/trips/$tripId/$fileName';

  static String markerPhotoPath(
    String userId,
    String markerId,
    String fileName,
  ) =>
      'users/$userId/markers/$markerId/$fileName';

  String _normalizeNestedPath(String storagePath) {
    final normalized = storagePath.trim().replaceFirst(RegExp(r'^/+'), '');
    if (normalized.isEmpty || !normalized.contains('/')) {
      throw ArgumentError(
        'Storage path must point to a nested folder inside the bucket: "$storagePath"',
      );
    }
    return normalized;
  }

  /// Витягує відносний шлях об’єкта в bucket із публічного URL Supabase Storage
  String? extractObjectPathFromUrl(String publicUrl) {
    final marker = '/object/public/$_bucket/';
    final index = publicUrl.indexOf(marker);
    if (index == -1) return null;
    final rawPath = publicUrl.substring(index + marker.length).split('?').first;
    if (rawPath.isEmpty) return null;
    return Uri.decodeFull(rawPath);
  }

  @override
  Future<String> uploadFile({
    required File file,
    required String storagePath,
    String? contentType,
    void Function(double progress)? onProgress,
  }) async {
    final path = _normalizeNestedPath(storagePath);
    onProgress?.call(0.25);
    try {
      final bucketApi = _client.storage.from(_bucket);
      await bucketApi.upload(
        path,
        file,
        fileOptions: FileOptions(
          contentType: contentType,
          upsert: true,
        ),
      );
      onProgress?.call(1.0);
      return bucketApi.getPublicUrl(path);
    } on StorageException catch (e) {
      throw Exception('Supabase Storage upload failed: ${e.message}');
    }
  }

  @override
  Future<String> uploadBytes({
    required Uint8List data,
    required String storagePath,
    String? contentType,
    void Function(double progress)? onProgress,
  }) async {
    final path = _normalizeNestedPath(storagePath);
    onProgress?.call(0.25);
    try {
      final bucketApi = _client.storage.from(_bucket);
      await bucketApi.uploadBinary(
        path,
        data,
        fileOptions: FileOptions(
          contentType: contentType,
          upsert: true,
        ),
      );
      onProgress?.call(1.0);
      return bucketApi.getPublicUrl(path);
    } on StorageException catch (e) {
      throw Exception('Supabase Storage upload failed: ${e.message}');
    }
  }

  @override
  Future<void> deleteByUrl(String downloadUrl) async {
    if (downloadUrl.trim().isEmpty) return;
    final path = extractObjectPathFromUrl(downloadUrl);
    if (path == null) return;
    try {
      await _client.storage.from(_bucket).remove([path]);
    } on StorageException catch (e) {
      throw Exception('Failed to delete file from Supabase: ${e.message}');
    }
  }
}
