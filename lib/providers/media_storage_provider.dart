import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../config/supabase_config.dart';
import '../repositories/auth_repository.dart';
import '../repositories/storage_repository.dart';
import '../services/local_storage_service.dart';
import '../services/offline_media_service.dart';

/// Статус завантаження медіафайлу в хмарне сховище
enum UploadStatus { idle, uploading, success, error }

/// Менеджер стану для завантаження зображень і медіафайлів у Supabase Storage
class MediaStorageProvider extends ChangeNotifier {
  final StorageRepository? _storageRepoOverride;
  final AuthRepository _authRepo;
  final String? _explicitUserId;
  final LocalStorageService _storage;
  final OfflineMediaService _offlineMedia;

  UploadStatus _status = UploadStatus.idle;
  double _progress = 0.0;
  String? _lastUploadedUrl;
  String? _errorMessage;
  bool _lastUploadWasOffline = false;

  MediaStorageProvider({
    StorageRepository? storageRepository,
    AuthRepository? authRepository,
    LocalStorageService? storage,
    OfflineMediaService? offlineMediaService,
    String? userId,
  })  : _storageRepoOverride = storageRepository,
        _authRepo = authRepository ?? AuthRepository(),
        _storage = storage ?? LocalStorageService.instance,
        _offlineMedia = offlineMediaService ?? OfflineMediaService(),
        _explicitUserId = userId;

  UploadStatus get status => _status;
  bool get isUploading => _status == UploadStatus.uploading;
  double get progress => _progress;
  String? get lastUploadedUrl => _lastUploadedUrl;
  String? get errorMessage => _errorMessage;
  bool get lastUploadWasOffline => _lastUploadWasOffline;

  StorageRepository? get _effectiveStorageRepo =>
      _storageRepoOverride ??
      (SupabaseConfig.isConfigured ? SupabaseStorageRepository() : null);

  String? get _currentUserId => _explicitUserId ?? _authRepo.currentUser?.uid;

  void resetState() {
    _status = UploadStatus.idle;
    _progress = 0.0;
    _errorMessage = null;
    _lastUploadWasOffline = false;
    notifyListeners();
  }

  /// Перевіряє, чи вказує URL або локальний шлях на відеофайл за розширенням
  static bool isVideoUrlOrPath(String urlOrPath) =>
      OfflineMediaService.isVideoUrlOrPath(urlOrPath);

  String _sanitizeExtension(String path, {String fallback = 'jpg'}) =>
      OfflineMediaService.sanitizeExtension(
        path,
        isVideo: fallback == 'mp4',
      );

  String _imageContentType(String ext) =>
      OfflineMediaService.contentTypeForExtension(ext, isVideo: false);

  String _mediaContentType(String ext, {required bool isVideo}) =>
      OfflineMediaService.contentTypeForExtension(ext, isVideo: isVideo);

  Future<String?> _performUpload({
    File? file,
    Uint8List? bytes,
    required String storagePath,
    required String contentType,
  }) async {
    final repo = _effectiveStorageRepo;
    final uid = _currentUserId;
    if (repo == null) {
      _status = UploadStatus.error;
      _errorMessage =
          'Supabase Storage is not configured. Set URL and anonKey in lib/config/supabase_config.dart.';
      notifyListeners();
      return null;
    }
    if (uid == null || uid.isEmpty) {
      _status = UploadStatus.error;
      _errorMessage = 'Please sign in to upload files.';
      notifyListeners();
      return null;
    }

    _status = UploadStatus.uploading;
    _progress = 0.0;
    _errorMessage = null;
    _lastUploadWasOffline = false;
    notifyListeners();

    try {
      void trackProgress(double value) {
        _progress = value;
        notifyListeners();
      }

      final url = file != null
          ? await repo
              .uploadFile(
                file: file,
                storagePath: storagePath,
                contentType: contentType,
                onProgress: trackProgress,
              )
              .timeout(const Duration(seconds: 25))
          : await repo
              .uploadBytes(
                data: bytes!,
                storagePath: storagePath,
                contentType: contentType,
                onProgress: trackProgress,
              )
              .timeout(const Duration(seconds: 25));

      _lastUploadedUrl = url;
      _progress = 1.0;
      _status = UploadStatus.success;
      notifyListeners();
      return url;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      _status = UploadStatus.error;
      notifyListeners();
      return null;
    }
  }

  /// Завантаження аватара користувача (`users/{userId}/avatar/...`)
  Future<String?> uploadAvatar({File? file, Uint8List? bytes, String? fileName}) {
    final uid = _currentUserId ?? '';
    final ext = _sanitizeExtension(file?.path ?? fileName ?? 'avatar.jpg');
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final path = SupabaseStorageRepository.userAvatarPath(
      uid,
      'avatar_$stamp.$ext',
    );
    return _performUpload(
      file: file,
      bytes: bytes,
      storagePath: path,
      contentType: _imageContentType(ext),
    );
  }

  /// Завантаження фотографії велосипеда (`users/{userId}/bikes/{bikeId}/...`)
  Future<String?> uploadBikePhoto({
    required String bikeId,
    File? file,
    Uint8List? bytes,
    String? fileName,
  }) {
    final uid = _currentUserId ?? '';
    final ext = _sanitizeExtension(file?.path ?? fileName ?? 'bike.jpg');
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final path = SupabaseStorageRepository.bikePhotoPath(
      uid,
      bikeId,
      'photo_$stamp.$ext',
    );
    return _performUpload(
      file: file,
      bytes: bytes,
      storagePath: path,
      contentType: _imageContentType(ext),
    );
  }

  /// Завантаження фото або відео поїздки (`users/{userId}/trips/{tripId}/...`).
  /// У гібридному офлайн-режимі копіює файл у папку застосунку (`path_provider`) і ставить його в чергу.
  Future<String?> uploadTripMedia({
    required String tripId,
    File? file,
    Uint8List? bytes,
    String? fileName,
    bool? isVideo,
  }) async {
    final uid = _currentUserId ?? '';
    final sourcePath = file?.path ?? fileName ?? '';
    final effectiveIsVideo =
        isVideo ?? (sourcePath.isNotEmpty && isVideoUrlOrPath(sourcePath));
    final fallbackExt = effectiveIsVideo ? 'mp4' : 'jpg';
    final ext = OfflineMediaService.sanitizeExtension(
      sourcePath.isEmpty ? 'trip.$fallbackExt' : sourcePath,
      isVideo: effectiveIsVideo,
    );
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final path = SupabaseStorageRepository.tripMediaPath(
      uid,
      tripId,
      'media_$stamp.$ext',
    );
    final contentType = _mediaContentType(ext, isVideo: effectiveIsVideo);

    if (file != null) {
      final online = await _offlineMedia.hasInternetConnection();
      if (!online) {
        return _saveMediaOffline(
          tripId: tripId,
          file: file,
          isVideo: effectiveIsVideo,
        );
      }

      final repo = _effectiveStorageRepo;
      if (repo == null) {
        _status = UploadStatus.error;
        _errorMessage =
            'Supabase Storage is not configured. Set URL and anonKey in lib/config/supabase_config.dart.';
        notifyListeners();
        return null;
      }
      if (uid.isEmpty) {
        return _saveMediaOffline(
          tripId: tripId,
          file: file,
          isVideo: effectiveIsVideo,
        );
      }

      _status = UploadStatus.uploading;
      _progress = 0.0;
      _errorMessage = null;
      _lastUploadWasOffline = false;
      notifyListeners();

      try {
        final url = await repo
            .uploadFile(
              file: file,
              storagePath: path,
              contentType: contentType,
              onProgress: (value) {
                _progress = value;
                notifyListeners();
              },
            )
            .timeout(const Duration(seconds: 25));

        _lastUploadedUrl = url;
        _progress = 1.0;
        _status = UploadStatus.success;
        notifyListeners();
        return url;
      } catch (e) {
        if (OfflineMediaService.isNetworkException(e) ||
            e is TimeoutException) {
          return _saveMediaOffline(
            tripId: tripId,
            file: file,
            isVideo: effectiveIsVideo,
          );
        }
        _errorMessage = e.toString().replaceAll('Exception: ', '');
        _status = UploadStatus.error;
        notifyListeners();
        return null;
      }
    }

    return _performUpload(
      file: file,
      bytes: bytes,
      storagePath: path,
      contentType: contentType,
    );
  }

  Future<String?> _saveMediaOffline({
    required String tripId,
    required File file,
    required bool isVideo,
  }) async {
    _status = UploadStatus.uploading;
    _progress = 0.35;
    _errorMessage = null;
    _lastUploadWasOffline = false;
    notifyListeners();

    try {
      final localPath = await _offlineMedia.persistToAppMediaDir(
        sourceFile: file,
        tripId: tripId,
        isVideo: isVideo,
      );
      await _storage.enqueuePendingMedia(
        PendingOfflineMedia(
          tripId: tripId,
          localPath: localPath,
          isVideo: isVideo,
          createdAt: DateTime.now(),
        ),
      );
      _lastUploadedUrl = localPath;
      _lastUploadWasOffline = true;
      _progress = 1.0;
      _status = UploadStatus.success;
      notifyListeners();
      return localPath;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      _status = UploadStatus.error;
      notifyListeners();
      return null;
    }
  }

  /// Завантаження фото поїздки (`users/{userId}/trips/{tripId}/...`)
  Future<String?> uploadTripPhoto({
    required String tripId,
    File? file,
    Uint8List? bytes,
    String? fileName,
  }) {
    return uploadTripMedia(
      tripId: tripId,
      file: file,
      bytes: bytes,
      fileName: fileName,
      isVideo: false,
    );
  }

  /// Завантаження фото мітки на мапі (`users/{userId}/markers/{markerId}/...`)
  Future<String?> uploadMarkerPhoto({
    required String markerId,
    File? file,
    Uint8List? bytes,
    String? fileName,
  }) {
    final uid = _currentUserId ?? '';
    final ext = _sanitizeExtension(file?.path ?? fileName ?? 'marker.jpg');
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final path = SupabaseStorageRepository.markerPhotoPath(
      uid,
      markerId,
      'marker_$stamp.$ext',
    );
    return _performUpload(
      file: file,
      bytes: bytes,
      storagePath: path,
      contentType: _imageContentType(ext),
    );
  }

  Future<bool> deleteFileByUrl(String downloadUrl, {String? tripId}) async {
    if (downloadUrl.trim().isEmpty) return false;
    if (OfflineMediaService.isLocalFilePath(downloadUrl)) {
      if (tripId != null && tripId.isNotEmpty) {
        await _storage.removePendingMedia(
          tripId: tripId,
          localPath: downloadUrl,
        );
      }
      await _offlineMedia.deleteLocalFile(downloadUrl);
      return true;
    }
    final repo = _effectiveStorageRepo;
    if (repo == null) return false;
    try {
      await repo.deleteByUrl(downloadUrl);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }
}
