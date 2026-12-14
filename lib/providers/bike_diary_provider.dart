import 'dart:async';
import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../config/supabase_config.dart';
import '../core/theme/app_colors.dart';
import '../models/bike_diary_models.dart';
import '../repositories/auth_repository.dart';
import '../repositories/bike_diary_store.dart';
import '../repositories/markers_repository.dart';
import '../repositories/storage_repository.dart';
import '../repositories/trips_repository.dart';
import '../services/local_storage_service.dart';
import '../services/offline_media_service.dart';

/// Провайдер керування списковими структурами даних (поїздки, маркери) та CRUD-операціями
class BikeDiaryProvider extends ChangeNotifier {
  final BikeDiaryStore _store;
  final TripsRepository? _tripsRepoOverride;
  final MarkersRepository? _markersRepoOverride;
  final StorageRepository? _storageRepoOverride;
  final LocalStorageService _storage;
  final OfflineMediaService _offlineMedia;
  final AuthRepository _authRepo;
  final String? _explicitUserId;
  final bool enableRealtimeSync;

  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<List<TripModel>>? _tripsSubscription;
  StreamSubscription<List<MapMarkerModel>>? _markersSubscription;
  Timer? _offlineSyncTimer;
  String? _subscribedUserId;

  bool _isLoading = false;
  bool _isLoaded = true;
  bool _isSyncingOffline = false;
  String? _errorMessage;
  MutationStatus _mutationStatus = MutationStatus.idle;
  String? _mutationError;
  TripModel? _mapPreviewTrip;
  int _mapPreviewRequestId = 0;

  BikeDiaryProvider({
    BikeDiaryStore? store,
    TripsRepository? tripsRepository,
    MarkersRepository? markersRepository,
    StorageRepository? storageRepository,
    LocalStorageService? storage,
    OfflineMediaService? offlineMediaService,
    AuthRepository? authRepository,
    String? userId,
    this.enableRealtimeSync = true,
  })  : _store = store ?? BikeDiaryStore.instance,
        _tripsRepoOverride = tripsRepository,
        _markersRepoOverride = markersRepository,
        _storageRepoOverride = storageRepository,
        _storage = storage ?? LocalStorageService.instance,
        _offlineMedia = offlineMediaService ?? OfflineMediaService(),
        _authRepo = authRepository ?? AuthRepository(),
        _explicitUserId = userId {
    final cachedTrips = _storage.getCachedTrips();
    if (cachedTrips != null) {
      _store.setTripsAndMarkers(trips: cachedTrips);
    }
    if (hasPendingSync && enableRealtimeSync) {
      _scheduleOfflineRetryTimer();
    }
    if (Firebase.apps.isNotEmpty) {
      _authSubscription = _authRepo.authStateChanges.listen((user) {
        if (user == null) {
          _cancelCloudStreams();
        } else if (hasPendingSync) {
          unawaited(syncPendingOfflineData());
        }
      });
    }
  }

  bool get isLoading => _isLoading;
  bool get isLoaded => _isLoaded;
  bool get isSyncingOffline => _isSyncingOffline;
  String? get errorMessage => _errorMessage;
  MutationStatus get mutationStatus => _mutationStatus;
  bool get isSaving => _mutationStatus == MutationStatus.saving;
  String? get mutationError => _mutationError;
  String? get currentUserId => _currentUserId;
  int get pendingMediaCount => _storage.getPendingMediaQueue().length;
  int get pendingTripCount => _storage.getPendingTripIds().length;
  bool get hasPendingSync =>
      _storage.getPendingMediaQueue().isNotEmpty ||
      _storage.getPendingTripIds().isNotEmpty;

  bool get _hasFirebaseApp => Firebase.apps.isNotEmpty;
  String? get _currentUserId => _explicitUserId ?? _authRepo.currentUser?.uid;

  TripsRepository? get _effectiveTripsRepo =>
      _tripsRepoOverride ??
      (_hasFirebaseApp ? FirestoreTripsRepository() : null);

  MarkersRepository? get _effectiveMarkersRepo =>
      _markersRepoOverride ??
      (_hasFirebaseApp ? FirestoreMarkersRepository() : null);

  StorageRepository? get _effectiveStorageRepo =>
      _storageRepoOverride ??
      (SupabaseConfig.isConfigured ? SupabaseStorageRepository() : null);

  List<BikeModel> get bikes => _store.bikes;
  List<ServiceEntry> get allServiceEntries => _store.allServiceEntries;
  List<TripModel> get trips => _store.trips;
  List<MapMarkerModel> get markers => _store.markers;

  BikeModel? get activeBike => _store.activeBike;
  TripModel? get mapPreviewTrip => _mapPreviewTrip;
  int get mapPreviewRequestId => _mapPreviewRequestId;

  void showTripOnMap(TripModel trip) {
    _mapPreviewTrip = trip;
    _mapPreviewRequestId++;
    notifyListeners();
  }

  void clearMapPreviewTrip() {
    if (_mapPreviewTrip == null) return;
    _mapPreviewTrip = null;
    notifyListeners();
  }
  double get totalBikesMileage => _store.totalBikesMileage;
  double get totalTripsDistance => _store.totalTripsDistance;
  String get formattedTotalTripsDuration => _store.formattedTotalTripsDuration;

  BikeModel? getBikeById(String? id) => _store.getBikeById(id);
  TripModel? getTripById(String? id) => _store.getTripById(id);
  List<ServiceEntry> getServiceEntriesForBike(String bikeId) =>
      _store.getServiceEntriesForBike(bikeId);
  double getTotalServiceCostForBike(String bikeId) =>
      _store.getTotalServiceCostForBike(bikeId);

  // 3.3 / 6 Завантаження та синхронізація спискових структур даних із Firestore
  Future<void> loadAllData({Duration delay = Duration.zero}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      if (delay > Duration.zero) {
        await Future<void>.delayed(delay);
      }

      final uid = _currentUserId;
      final tripsRepo = _effectiveTripsRepo;
      final markersRepo = _effectiveMarkersRepo;

      if (uid != null &&
          uid.isNotEmpty &&
          (tripsRepo != null || markersRepo != null)) {
        final online = await _offlineMedia.hasInternetConnection();
        if (online) {
          try {
            final remoteTrips = tripsRepo != null
                ? await tripsRepo.getTrips(uid).timeout(const Duration(seconds: 6))
                : null;
            final remoteMarkers = markersRepo != null
                ? await markersRepo
                    .getMarkers(uid)
                    .timeout(const Duration(seconds: 6))
                : null;
            _store.setTripsAndMarkers(
              trips: remoteTrips != null
                  ? _mergeRemoteWithPending(remoteTrips)
                  : null,
              markers: remoteMarkers,
            );
            await _storage.saveTrips(_store.trips);
          } catch (e) {
            if (!OfflineMediaService.isNetworkException(e) &&
                e is! TimeoutException) {
              rethrow;
            }
          }
        }
        if (enableRealtimeSync && _hasFirebaseApp) {
          _attachCloudStreams(uid, tripsRepo, markersRepo);
        }
        if (online && hasPendingSync) {
          unawaited(syncPendingOfflineData());
        }
      }
      _isLoaded = true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  List<TripModel> _mergeRemoteWithPending(List<TripModel> remoteTrips) {
    final pendingIds = _storage.getPendingTripIds().toSet();
    final pendingMedia = _storage.getPendingMediaQueue();
    final pendingMediaByTrip = <String, List<String>>{};
    for (final item in pendingMedia) {
      pendingMediaByTrip.putIfAbsent(item.tripId, () => []).add(item.localPath);
    }

    final merged = <String, TripModel>{
      for (final trip in remoteTrips) trip.id: trip,
    };

    for (final local in _store.trips) {
      final hasPendingTrip = pendingIds.contains(local.id);
      final localMedia = pendingMediaByTrip[local.id];
      if (!merged.containsKey(local.id) &&
          (hasPendingTrip || localMedia != null)) {
        merged[local.id] = local;
      } else if (merged.containsKey(local.id) && localMedia != null) {
        final remote = merged[local.id]!;
        final combinedUrls = <String>[
          ...remote.mediaUrls,
          for (final path in localMedia)
            if (!remote.mediaUrls.contains(path)) path,
        ];
        merged[local.id] = remote.copyWith(mediaUrls: combinedUrls);
      }
    }

    final list = merged.values.toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  void _attachCloudStreams(
    String uid,
    TripsRepository? tripsRepo,
    MarkersRepository? markersRepo,
  ) {
    if (_subscribedUserId == uid) return;
    _cancelCloudStreams();
    _subscribedUserId = uid;

    if (tripsRepo != null) {
      _tripsSubscription = tripsRepo.watchTrips(uid).listen(
        (trips) {
          final merged = _mergeRemoteWithPending(trips);
          _store.setTripsAndMarkers(trips: merged);
          unawaited(_storage.saveTrips(_store.trips));
          notifyListeners();
          if (hasPendingSync) {
            unawaited(syncPendingOfflineData());
          }
        },
        onError: (Object error) {
          _errorMessage = error.toString().replaceAll('Exception: ', '');
          notifyListeners();
        },
      );
    }

    if (markersRepo != null) {
      _markersSubscription = markersRepo.watchMarkers(uid).listen(
        (markers) {
          _store.setTripsAndMarkers(markers: markers);
          notifyListeners();
        },
        onError: (Object error) {
          _errorMessage = error.toString().replaceAll('Exception: ', '');
          notifyListeners();
        },
      );
    }
  }

  void _cancelCloudStreams() {
    _subscribedUserId = null;
    _tripsSubscription?.cancel();
    _tripsSubscription = null;
    _markersSubscription?.cancel();
    _markersSubscription = null;
  }

  void _scheduleOfflineRetryTimer() {
    if (!enableRealtimeSync) return;
    _offlineSyncTimer ??= Timer.periodic(const Duration(seconds: 12), (_) {
      if (!hasPendingSync) {
        _offlineSyncTimer?.cancel();
        _offlineSyncTimer = null;
        return;
      }
      unawaited(syncPendingOfflineData());
    });
  }

  /// Синхронізує відкладені офлайн-поїздки та локальні фото/відео у Supabase Storage і Firestore
  /// після відновлення інтернет-з'єднання.
  Future<bool> syncPendingOfflineData() async {
    if (_isSyncingOffline) return false;

    final initialMedia = _storage.getPendingMediaQueue();
    final initialTrips = _storage.getPendingTripIds();
    if (initialMedia.isEmpty && initialTrips.isEmpty) {
      _offlineSyncTimer?.cancel();
      _offlineSyncTimer = null;
      return true;
    }

    final uid = _currentUserId;
    final tripsRepo = _effectiveTripsRepo;
    final storageRepo = _effectiveStorageRepo;
    if (uid == null || uid.isEmpty) {
      return false;
    }
    final online = await _offlineMedia.hasInternetConnection();
    if (!online) {
      _scheduleOfflineRetryTimer();
      return false;
    }

    _isSyncingOffline = true;
    notifyListeners();

    try {
      for (final item in initialMedia) {
        final file = File(OfflineMediaService.normalizeLocalPath(item.localPath));
        if (!file.existsSync()) {
          await _storage.removePendingMedia(
            tripId: item.tripId,
            localPath: item.localPath,
          );
          continue;
        }
        if (storageRepo == null) continue;

        final ext = OfflineMediaService.sanitizeExtension(
          file.path,
          isVideo: item.isVideo,
        );
        final stamp = DateTime.now().millisecondsSinceEpoch;
        final storagePath = SupabaseStorageRepository.tripMediaPath(
          uid,
          item.tripId,
          'media_$stamp.$ext',
        );
        final contentType = OfflineMediaService.contentTypeForExtension(
          ext,
          isVideo: item.isVideo,
        );

        try {
          final cloudUrl = await storageRepo
              .uploadFile(
                file: file,
                storagePath: storagePath,
                contentType: contentType,
              )
              .timeout(const Duration(seconds: 30));

          final targetTrip = _store.trips
              .where((t) => t.id == item.tripId)
              .firstOrNull;
          if (targetTrip != null) {
            final replacedUrls = targetTrip.mediaUrls
                .map((u) => u == item.localPath ? cloudUrl : u)
                .toList();
            if (!replacedUrls.contains(cloudUrl)) {
              replacedUrls.add(cloudUrl);
            }
            final updatedTrip = targetTrip.copyWith(mediaUrls: replacedUrls);
            _store.insertTrip(updatedTrip);
            await _storage.saveTrips(_store.trips);
            await _storage.enqueuePendingTripId(updatedTrip.id);
          }

          await _storage.removePendingMedia(
            tripId: item.tripId,
            localPath: item.localPath,
          );
          await _offlineMedia.deleteLocalFile(item.localPath);
        } catch (_) {
          // Залишаємо файл у черзі для наступної спроби
        }
      }

      final remainingMediaTripIds = _storage
          .getPendingMediaQueue()
          .map((e) => e.tripId)
          .toSet();
      final tripsToPush = _storage.getPendingTripIds();

      for (final tripId in tripsToPush) {
        if (remainingMediaTripIds.contains(tripId)) {
          continue;
        }
        final trip = _store.trips.where((t) => t.id == tripId).firstOrNull;
        if (trip == null) {
          await _storage.removePendingTripId(tripId);
          continue;
        }
        if (tripsRepo == null) continue;

        try {
          final prepared = trip.copyWith(
            userId: trip.userId.isNotEmpty ? trip.userId : uid,
          );
          final saved = await tripsRepo
              .addTrip(uid, prepared)
              .timeout(const Duration(seconds: 8));
          _store.insertTrip(saved);
          await _storage.saveTrips(_store.trips);
          await _storage.removePendingTripId(tripId);
        } catch (_) {
          // Залишаємо поїздку в черзі до стабільного зв'язку
        }
      }

      if (!hasPendingSync) {
        _offlineSyncTimer?.cancel();
        _offlineSyncTimer = null;
      } else {
        _scheduleOfflineRetryTimer();
      }
      return !hasPendingSync;
    } finally {
      _isSyncingOffline = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _offlineSyncTimer?.cancel();
    _cancelCloudStreams();
    super.dispose();
  }

  void resetToInitialData() {
    _store.resetToInitialData();
    _mapPreviewTrip = null;
    _isLoading = false;
    _isLoaded = true;
    _errorMessage = null;
    notifyListeners();
  }

  // ===================== 3.4 BIKE CRUD =====================

  void setActiveBike(String bikeId) {
    _store.setActiveBike(bikeId);
    notifyListeners();
  }

  BikeModel addBike({
    required String brand,
    required String model,
    required String category,
    required double mileageKm,
    required double weightKg,
    required List<BikeComponent> components,
    bool makeActive = false,
  }) {
    final added = _store.addBike(
      brand: brand,
      model: model,
      category: category,
      mileageKm: mileageKm,
      weightKg: weightKg,
      components: components,
      makeActive: makeActive,
    );
    notifyListeners();
    return added;
  }

  void updateBike({
    required String bikeId,
    required String fullName,
    required String typeLabel,
    required double weightKg,
    required double mileageKm,
    bool? isActive,
  }) {
    _store.updateBike(
      bikeId: bikeId,
      fullName: fullName,
      typeLabel: typeLabel,
      weightKg: weightKg,
      mileageKm: mileageKm,
      isActive: isActive,
    );
    notifyListeners();
  }

  void deleteBike(String bikeId) {
    _store.deleteBike(bikeId);
    notifyListeners();
  }

  // ===================== 3.4 COMPONENT CRUD =====================

  void updateComponentLimit({
    required String bikeId,
    required String componentId,
    required double newLimit,
  }) {
    _store.updateComponentLimit(
      bikeId: bikeId,
      componentId: componentId,
      newLimit: newLimit,
    );
    notifyListeners();
  }

  void updateTrackedComponents({
    required String bikeId,
    required List<BikeComponent> updatedComponents,
  }) {
    _store.updateTrackedComponents(
      bikeId: bikeId,
      updatedComponents: updatedComponents,
    );
    notifyListeners();
  }

  // ===================== 3.4 SERVICE CRUD =====================

  void addServiceEntry({
    required String bikeId,
    required String componentShortName,
    required String workType,
    required double cost,
    required String notes,
    required bool resetWearCounter,
    String dateLabel = 'Oct 12, 2026',
  }) {
    _store.addServiceEntry(
      bikeId: bikeId,
      componentShortName: componentShortName,
      workType: workType,
      cost: cost,
      notes: notes,
      resetWearCounter: resetWearCounter,
      dateLabel: dateLabel,
    );
    notifyListeners();
  }

  void updateServiceEntry({
    required String entryId,
    required String componentShortName,
    required String workType,
    required double cost,
    required String notes,
    required bool resetWearCounter,
  }) {
    _store.updateServiceEntry(
      entryId: entryId,
      componentShortName: componentShortName,
      workType: workType,
      cost: cost,
      notes: notes,
      resetWearCounter: resetWearCounter,
    );
    notifyListeners();
  }

  void deleteServiceEntry(String entryId) {
    _store.deleteServiceEntry(entryId);
    notifyListeners();
  }

  // ===================== ХМАРНИЙ TRIP ТА MARKER CRUD =====================

  Future<bool> _runMutation(Future<void> Function() action) async {
    _mutationStatus = MutationStatus.saving;
    _mutationError = null;
    notifyListeners();

    try {
      await action();
      _mutationStatus = MutationStatus.success;
      notifyListeners();
      return true;
    } catch (e) {
      _mutationError = e.toString().replaceAll('Exception: ', '');
      _mutationStatus = MutationStatus.error;
      notifyListeners();
      return false;
    }
  }

  Future<TripModel?> addTrip({
    String? tripId,
    required String title,
    required String location,
    required String bikeName,
    String bikeId = '',
    required double distanceKm,
    required int durationMinutes,
    required double avgSpeedKmh,
    required double maxSpeedKmh,
    required int elevationGainM,
    required String notes,
    List<RoutePoint> routePoints = const [],
    List<String> mediaUrls = const [],
    DateTime? startedAt,
    DateTime? endedAt,
  }) async {
    TripModel? result;
    final ok = await _runMutation(() async {
      final uid = _currentUserId;
      final tripsRepo = _effectiveTripsRepo;
      final now = DateTime.now();
      final effectiveEndedAt = endedAt ?? now;
      final effectiveStartedAt = startedAt ??
          effectiveEndedAt.subtract(Duration(minutes: durationMinutes));
      final matchedBike = _store.findBikeByIdOrName(
        bikeId: bikeId,
        bikeName: bikeName,
      );
      final resolvedTripId = (tripId != null && tripId.trim().isNotEmpty)
          ? tripId.trim()
          : 'trip-${now.microsecondsSinceEpoch}';
      final candidate = TripModel(
        id: resolvedTripId,
        userId: uid ?? '',
        bikeId: bikeId.isNotEmpty ? bikeId : (matchedBike?.id ?? ''),
        title: title.trim(),
        location: location.trim(),
        date: effectiveStartedAt,
        startedAt: effectiveStartedAt,
        endedAt: effectiveEndedAt,
        createdAt: now,
        dateTimeLabel: TripModel.formatAddedDateTime(now),
        bikeName: bikeName,
        distanceKm: distanceKm,
        durationMinutes: durationMinutes,
        avgSpeedKmh: avgSpeedKmh,
        maxSpeedKmh: maxSpeedKmh,
        elevationGainM: elevationGainM,
        routePoints: routePoints,
        notes: notes.trim(),
        mediaUrls: mediaUrls,
        accentColor: AppColors.primary,
      );

      _store.insertTrip(candidate);
      await _storage.saveTrips(_store.trips);

      final hasLocalMedia = candidate.mediaUrls.any(
        OfflineMediaService.isLocalFilePath,
      );

      if (uid != null && uid.isNotEmpty && tripsRepo != null) {
        final online = await _offlineMedia.hasInternetConnection();
        if (!online || hasLocalMedia) {
          await _storage.enqueuePendingTripId(candidate.id);
          _scheduleOfflineRetryTimer();
          result = candidate;
        } else {
          try {
            final saved = await tripsRepo
                .addTrip(uid, candidate)
                .timeout(const Duration(seconds: 6));
            _store.insertTrip(saved);
            await _storage.saveTrips(_store.trips);
            result = saved;
          } catch (e) {
            if (OfflineMediaService.isNetworkException(e) ||
                e is TimeoutException) {
              await _storage.enqueuePendingTripId(candidate.id);
              _scheduleOfflineRetryTimer();
              result = candidate;
            } else {
              rethrow;
            }
          }
        }
      } else {
        if (hasLocalMedia) {
          await _storage.enqueuePendingTripId(candidate.id);
          _scheduleOfflineRetryTimer();
        }
        result = candidate;
      }
    });
    return ok ? result : null;
  }

  Future<bool> updateTrip(TripModel updatedTrip) {
    return _runMutation(() async {
      final uid = _currentUserId;
      final tripsRepo = _effectiveTripsRepo;
      final prepared = updatedTrip.copyWith(
        userId: updatedTrip.userId.isNotEmpty
            ? updatedTrip.userId
            : (uid ?? ''),
      );
      _store.updateTrip(prepared);
      if (_mapPreviewTrip?.id == prepared.id) {
        _mapPreviewTrip = prepared;
      }
      await _storage.saveTrips(_store.trips);

      final hasLocalMedia = prepared.mediaUrls.any(
        OfflineMediaService.isLocalFilePath,
      );
      if (uid != null && uid.isNotEmpty && tripsRepo != null) {
        final online = await _offlineMedia.hasInternetConnection();
        if (!online || hasLocalMedia) {
          await _storage.enqueuePendingTripId(prepared.id);
          _scheduleOfflineRetryTimer();
        } else {
          try {
            await tripsRepo
                .updateTrip(uid, prepared)
                .timeout(const Duration(seconds: 6));
          } catch (e) {
            if (OfflineMediaService.isNetworkException(e) ||
                e is TimeoutException) {
              await _storage.enqueuePendingTripId(prepared.id);
              _scheduleOfflineRetryTimer();
            } else {
              rethrow;
            }
          }
        }
      } else if (hasLocalMedia) {
        await _storage.enqueuePendingTripId(prepared.id);
        _scheduleOfflineRetryTimer();
      }
    });
  }

  Future<bool> deleteTrip(String tripId) {
    return _runMutation(() async {
      final uid = _currentUserId;
      final tripsRepo = _effectiveTripsRepo;
      if (uid != null && uid.isNotEmpty && tripsRepo != null) {
        final online = await _offlineMedia.hasInternetConnection();
        if (online) {
          await tripsRepo
              .deleteTrip(uid, tripId)
              .timeout(const Duration(seconds: 6));
        }
      }
      final queuedForTrip = _storage
          .getPendingMediaQueue()
          .where((item) => item.tripId == tripId)
          .toList();
      for (final item in queuedForTrip) {
        await _storage.removePendingMedia(
          tripId: tripId,
          localPath: item.localPath,
        );
        await _offlineMedia.deleteLocalFile(item.localPath);
      }
      await _storage.removePendingTripId(tripId);
      _store.deleteTrip(tripId);
      if (_mapPreviewTrip?.id == tripId) {
        _mapPreviewTrip = null;
      }
      await _storage.saveTrips(_store.trips);
    });
  }

  Future<MapMarkerModel?> addMarker({
    required String title,
    required MapMarkerType type,
    required double xFraction,
    required double yFraction,
    required double distanceKm,
    String notes = '',
    double latitude = 0.0,
    double longitude = 0.0,
    String? photoUrl,
    MarkerVisibility visibility = MarkerVisibility.public,
  }) async {
    MapMarkerModel? result;
    final ok = await _runMutation(() async {
      final uid = _currentUserId;
      final markersRepo = _effectiveMarkersRepo;
      final candidate = MapMarkerModel(
        id: 'marker-${DateTime.now().microsecondsSinceEpoch}',
        userId: uid ?? '',
        title: title.trim(),
        type: type,
        latitude: latitude,
        longitude: longitude,
        xFraction: xFraction,
        yFraction: yFraction,
        distanceKm: distanceKm,
        notes: notes.trim(),
        photoUrl: photoUrl,
        visibility: visibility,
        createdAt: DateTime.now(),
      );

      if (uid != null && uid.isNotEmpty && markersRepo != null) {
        final saved = await markersRepo.addMarker(candidate);
        _store.insertMarker(saved);
        result = saved;
      } else {
        _store.insertMarker(candidate);
        result = candidate;
      }
    });
    return ok ? result : null;
  }

  Future<bool> updateMarker(MapMarkerModel updatedMarker) {
    return _runMutation(() async {
      final uid = _currentUserId;
      final markersRepo = _effectiveMarkersRepo;
      final prepared = updatedMarker.copyWith(
        userId: updatedMarker.userId.isNotEmpty
            ? updatedMarker.userId
            : (uid ?? ''),
      );
      if (uid != null && uid.isNotEmpty && markersRepo != null) {
        await markersRepo.updateMarker(prepared);
      }
      _store.updateMarker(prepared);
    });
  }

  Future<bool> deleteMarker(String markerId) {
    return _runMutation(() async {
      final uid = _currentUserId;
      final markersRepo = _effectiveMarkersRepo;
      if (uid != null && uid.isNotEmpty && markersRepo != null) {
        await markersRepo.deleteMarker(markerId);
      }
      _store.deleteMarker(markerId);
    });
  }
}
