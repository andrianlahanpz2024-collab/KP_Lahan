import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../models/bike_diary_models.dart';
import '../repositories/auth_repository.dart';
import '../repositories/bike_diary_store.dart';
import '../repositories/bikes_repository.dart';
import '../repositories/notifications_repository.dart';
import '../repositories/service_entries_repository.dart';
import '../services/local_storage_service.dart';
import '../services/offline_media_service.dart';
import '../services/wear_alert_service.dart';

/// Провайдер гаража, компонентів та журналу обслуговування з хмарною синхронізацією та локальним кешем
class GarageProvider extends ChangeNotifier {
  final BikeDiaryStore _store;
  final LocalStorageService _storage;
  final OfflineMediaService _offlineMedia;
  final BikesRepository? _bikesRepoOverride;
  final ServiceEntriesRepository? _serviceRepoOverride;
  final NotificationsRepository? _notificationsRepoOverride;
  final LocalPushDispatcher _pushDispatcher;
  final WearEmailSender _emailSender;
  final AuthRepository _authRepo;
  final String? _explicitUserId;
  final bool enableRealtimeSync;

  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<List<BikeModel>>? _bikesSubscription;
  StreamSubscription<List<ServiceEntry>>? _serviceSubscription;
  StreamSubscription<List<AppNotificationModel>>? _notificationsSubscription;
  Timer? _offlineSyncTimer;
  String? _subscribedUserId;

  bool _isLoading = false;
  bool _hasLoadedInitialData = false;
  bool _isSyncingPendingGarage = false;
  int _inFlightBikeWrites = 0;
  String? _errorMessage;
  MutationStatus _mutationStatus = MutationStatus.idle;
  String? _mutationError;
  ComponentStatusFilter _componentFilter = ComponentStatusFilter.all;
  bool _sortNewestFirst = true;

  final List<AppNotificationModel> _notifications = [];
  bool _maintenanceAlerts = true;
  bool _emailNotifications = false;
  String _recipientEmail = '';
  String _riderName = 'Rider';
  String _localeCode = 'en';
  MeasurementUnitSystem _unitSystem = MeasurementUnitSystem.metricKm;
  bool _isEvaluatingWearAlerts = false;

  GarageProvider({
    BikeDiaryStore? store,
    LocalStorageService? storage,
    OfflineMediaService? offlineMediaService,
    BikesRepository? bikesRepository,
    ServiceEntriesRepository? serviceEntriesRepository,
    NotificationsRepository? notificationsRepository,
    LocalPushDispatcher? localPushDispatcher,
    WearEmailSender? wearEmailSender,
    AuthRepository? authRepository,
    String? userId,
    this.enableRealtimeSync = true,
  })  : _store = store ?? BikeDiaryStore.instance,
        _storage = storage ?? LocalStorageService.instance,
        _offlineMedia = offlineMediaService ?? const OfflineMediaService(),
        _bikesRepoOverride = bikesRepository,
        _serviceRepoOverride = serviceEntriesRepository,
        _notificationsRepoOverride = notificationsRepository,
        _pushDispatcher = localPushDispatcher ?? FlutterLocalPushDispatcher(),
        _emailSender = wearEmailSender ?? HttpWearEmailSender(),
        _authRepo = authRepository ?? AuthRepository(),
        _explicitUserId = userId {
    final cachedBikes = _storage.getCachedBikes();
    final cachedLogs = _storage.getCachedServiceLogs();
    if (cachedBikes != null || cachedLogs != null) {
      _store.loadFromStorage(bikes: cachedBikes, serviceLogs: cachedLogs);
    }
    _notifications.addAll(_storage.getCachedNotifications());
    _maintenanceAlerts = _storage.maintenanceAlerts;
    _emailNotifications = _storage.emailNotifications;
    _localeCode = _storage.localeCode;
    _unitSystem = _storage.unitSystem;
    if (hasPendingGarageSync && enableRealtimeSync) {
      _scheduleOfflineRetryTimer();
    }
    if (Firebase.apps.isNotEmpty) {
      _authSubscription = _authRepo.authStateChanges.listen((user) {
        if (user == null) {
          _cancelCloudStreams();
        } else if (_hasLoadedInitialData &&
            _subscribedUserId != user.uid &&
            !_isLoading) {
          unawaited(loadGarageData());
        } else if (hasPendingGarageSync) {
          unawaited(syncPendingGarageData());
        }
      });
    }
  }

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  MutationStatus get mutationStatus => _mutationStatus;
  bool get isSaving => _mutationStatus == MutationStatus.saving;
  String? get mutationError => _mutationError;
  bool get hasPendingGarageSync =>
      _storage.getPendingBikeIds().isNotEmpty ||
      _storage.getPendingServiceIds().isNotEmpty;
  ComponentStatusFilter get componentFilter => _componentFilter;
  bool get sortNewestFirst => _sortNewestFirst;

  bool get _hasFirebaseApp => Firebase.apps.isNotEmpty;
  String? get _currentUserId => _explicitUserId ?? _authRepo.currentUser?.uid;

  BikesRepository? get _effectiveBikesRepo =>
      _bikesRepoOverride ??
      (_hasFirebaseApp ? FirestoreBikesRepository() : null);

  ServiceEntriesRepository? get _effectiveServiceRepo =>
      _serviceRepoOverride ??
      (_hasFirebaseApp ? FirestoreServiceEntriesRepository() : null);

  NotificationsRepository? get _effectiveNotificationsRepo =>
      _notificationsRepoOverride ??
      (_hasFirebaseApp ? FirestoreNotificationsRepository() : null);

  List<BikeModel> get bikes => _store.bikes;
  List<ServiceEntry> get serviceLogs => _store.allServiceEntries;
  BikeModel? get activeBike => _store.activeBike;
  double get totalBikesMileage => _store.totalBikesMileage;
  List<AppNotificationModel> get notifications =>
      List.unmodifiable(_notifications);
  int get unreadNotificationsCount =>
      _notifications.where((n) => !n.isRead).length;
  bool get maintenanceAlertsEnabled => _maintenanceAlerts;
  bool get emailNotificationsEnabled => _emailNotifications;
  String get recipientEmail => _recipientEmail;

  /// Найактуальніше непрочитане попередження про знос для банера на екрані Гаража (FR-21).
  AppNotificationModel? get activeWearBannerNotification {
    AppNotificationModel? warningCandidate;
    for (final notif in _notifications) {
      if (notif.isRead) continue;
      if (notif.type != 'wear_critical' && notif.type != 'wear_warning') {
        continue;
      }
      final bike = _findBikeOrNull(notif.bikeId);
      final comp = _findComponentOrNull(bike, notif.componentId);
      if (bike == null || comp == null || !comp.isTracked) continue;
      if (comp.status == ComponentStatus.safe) continue;
      if (notif.type == 'wear_critical') {
        return notif;
      }
      warningCandidate ??= notif;
    }
    return warningCandidate;
  }

  BikeModel? _findBikeOrNull(String? bikeId) {
    if (bikeId == null || bikeId.isEmpty) return null;
    for (final b in _store.bikes) {
      if (b.id == bikeId) return b;
    }
    return null;
  }

  BikeComponent? _findComponentOrNull(BikeModel? bike, String? componentId) {
    if (bike == null || componentId == null || componentId.isEmpty) return null;
    for (final c in bike.components) {
      if (c.id == componentId) return c;
    }
    return null;
  }

  BikeModel? getBikeById(String? id) => _store.getBikeById(id);

  List<ServiceEntry> getServiceEntriesForBike(String bikeId) =>
      _store.getServiceEntriesForBike(bikeId);

  double getTotalServiceCostForBike(String bikeId) =>
      _store.getTotalServiceCostForBike(bikeId);

  // ===================== READ, FILTER & SORT =====================

  void setComponentFilter(ComponentStatusFilter filter) {
    _componentFilter = filter;
    notifyListeners();
  }

  List<BikeComponent> get filteredComponents {
    final active = activeBike;
    if (active == null) return const [];
    return filteredComponentsForBike(active.id);
  }

  List<BikeComponent> filteredComponentsForBike(String bikeId) {
    final bike = getBikeById(bikeId);
    if (bike == null) return const [];
    final tracked = bike.trackedComponents;
    switch (_componentFilter) {
      case ComponentStatusFilter.all:
        return tracked;
      case ComponentStatusFilter.safe:
        return tracked.where((c) => c.status == ComponentStatus.safe).toList();
      case ComponentStatusFilter.warning:
        return tracked
            .where((c) => c.status == ComponentStatus.warning)
            .toList();
      case ComponentStatusFilter.critical:
        return tracked
            .where((c) => c.status == ComponentStatus.critical)
            .toList();
    }
  }

  void setServiceSortNewestFirst(bool newestFirst) {
    _sortNewestFirst = newestFirst;
    notifyListeners();
  }

  void toggleServiceSortOrder() {
    _sortNewestFirst = !_sortNewestFirst;
    notifyListeners();
  }

  List<ServiceEntry> get sortedServiceLogs {
    final list = List<ServiceEntry>.from(_store.allServiceEntries);
    list.sort(
      (a, b) =>
          _sortNewestFirst ? b.date.compareTo(a.date) : a.date.compareTo(b.date),
    );
    return list;
  }

  List<ServiceEntry> sortedServiceLogsForBike(
    String bikeId, {
    String categoryFilter = 'All',
  }) {
    final source = _store.getServiceEntriesForBike(bikeId);
    final list = categoryFilter == 'All'
        ? List<ServiceEntry>.from(source)
        : source.where((e) => e.filterCategory == categoryFilter).toList();
    list.sort(
      (a, b) =>
          _sortNewestFirst ? b.date.compareTo(a.date) : a.date.compareTo(b.date),
    );
    return list;
  }

  // ===================== LOAD & PERSIST =====================

  Future<void> loadGarageData({Duration delay = Duration.zero}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      if (delay > Duration.zero) {
        await Future<void>.delayed(delay);
      }

      final uid = _currentUserId;
      final bikesRepo = _effectiveBikesRepo;
      final serviceRepo = _effectiveServiceRepo;
      final notificationsRepo = _effectiveNotificationsRepo;

      if (uid != null &&
          uid.isNotEmpty &&
          (bikesRepo != null ||
              serviceRepo != null ||
              notificationsRepo != null)) {
        await syncPendingGarageData();
        final remoteBikes =
            bikesRepo != null ? await bikesRepo.getBikes(uid) : null;
        final remoteLogs = serviceRepo != null
            ? await serviceRepo.getServiceEntries(uid)
            : null;
        if (notificationsRepo != null) {
          final remoteNotifications =
              await notificationsRepo.getNotifications(uid);
          _replaceNotifications(remoteNotifications);
        }
        final mergedBikes = remoteBikes != null
            ? _mergeRemoteBikesWithPending(remoteBikes)
            : null;
        final mergedLogs = remoteLogs != null
            ? _mergeRemoteServiceLogsWithPending(remoteLogs)
            : null;
        _store.setBikesAndServiceLogs(
          bikes: mergedBikes,
          serviceLogs: mergedLogs,
        );
        await _persistAsync();
        if (enableRealtimeSync && _hasFirebaseApp) {
          _attachCloudStreams(uid, bikesRepo, serviceRepo, notificationsRepo);
        }
      } else {
        await _loadFromLocalCache();
      }
      _hasLoadedInitialData = true;
      await evaluateWearAlerts();
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      await _loadFromLocalCache();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Перезавантаження списку компонентів вибраного велосипеда з підколекції Firestore
  Future<void> refreshBikeComponents(String bikeId) async {
    final uid = _currentUserId;
    final bikesRepo = _effectiveBikesRepo;
    _errorMessage = null;
    if (uid == null || uid.isEmpty || bikesRepo == null) {
      notifyListeners();
      return;
    }
    try {
      await syncPendingGarageData();
      if (_storage.getPendingBikeIds().contains(bikeId)) {
        await _persistAsync();
        notifyListeners();
        return;
      }
      final remoteComponents = await bikesRepo
          .getComponents(uid, bikeId)
          .timeout(const Duration(seconds: 8));
      final existingBike = _store.getBikeById(bikeId);
      final ordered = existingBike != null
          ? _preserveComponentOrder(existingBike.components, remoteComponents)
          : remoteComponents;
      _store.updateTrackedComponents(
        bikeId: bikeId,
        updatedComponents: ordered,
      );
      await _persistAsync();
      notifyListeners();
      await evaluateWearAlerts();
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
    }
  }

  Future<void> _loadFromLocalCache() async {
    final savedBikes = await _storage.loadBikes();
    final savedLogs = await _storage.loadServiceLogs();
    final savedNotifications = await _storage.loadNotifications();
    if (savedBikes != null || savedLogs != null) {
      _store.loadFromStorage(bikes: savedBikes, serviceLogs: savedLogs);
    }
    if (savedNotifications.isNotEmpty) {
      _replaceNotifications(savedNotifications);
    }
  }

  void _attachCloudStreams(
    String uid,
    BikesRepository? bikesRepo,
    ServiceEntriesRepository? serviceRepo,
    NotificationsRepository? notificationsRepo,
  ) {
    if (_subscribedUserId == uid) return;
    _cancelCloudStreams();
    _subscribedUserId = uid;

    if (bikesRepo != null) {
      _bikesSubscription = bikesRepo.watchBikes(uid).listen(
        (bikes) {
          if (_inFlightBikeWrites > 0) return;
          final merged = _mergeRemoteBikesWithPending(bikes);
          _store.setBikesAndServiceLogs(bikes: merged);
          unawaited(_storage.saveBikes(_store.bikes));
          notifyListeners();
          if (hasPendingGarageSync) {
            unawaited(syncPendingGarageData());
          }
        },
        onError: (Object error) {
          _errorMessage = error.toString().replaceAll('Exception: ', '');
          notifyListeners();
        },
      );
    }

    if (serviceRepo != null) {
      _serviceSubscription = serviceRepo.watchServiceEntries(uid).listen(
        (logs) {
          final merged = _mergeRemoteServiceLogsWithPending(logs);
          _store.setBikesAndServiceLogs(serviceLogs: merged);
          unawaited(_storage.saveServiceLogs(_store.allServiceEntries));
          notifyListeners();
          if (hasPendingGarageSync) {
            unawaited(syncPendingGarageData());
          }
        },
        onError: (Object error) {
          _errorMessage = error.toString().replaceAll('Exception: ', '');
          notifyListeners();
        },
      );
    }

    if (notificationsRepo != null) {
      _notificationsSubscription =
          notificationsRepo.watchNotifications(uid).listen(
        (items) {
          _replaceNotifications(items);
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
    _bikesSubscription?.cancel();
    _bikesSubscription = null;
    _serviceSubscription?.cancel();
    _serviceSubscription = null;
    _notificationsSubscription?.cancel();
    _notificationsSubscription = null;
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _offlineSyncTimer?.cancel();
    _cancelCloudStreams();
    super.dispose();
  }

  Future<void> _persistAsync() async {
    await _storage.saveBikes(_store.bikes);
    await _storage.saveServiceLogs(_store.allServiceEntries);
  }

  bool _isTransientSyncError(Object error) {
    return error is TimeoutException ||
        OfflineMediaService.isNetworkException(error);
  }

  List<BikeComponent> _preserveComponentOrder(
    List<BikeComponent> existing,
    List<BikeComponent> incoming,
  ) {
    if (existing.isEmpty) return incoming;
    final byId = <String, BikeComponent>{
      for (final c in incoming) c.id: c,
    };
    final ordered = <BikeComponent>[];
    for (final prev in existing) {
      final match = byId.remove(prev.id);
      if (match != null) ordered.add(match);
    }
    ordered.addAll(byId.values);
    return ordered;
  }

  List<BikeModel> _mergeRemoteBikesWithPending(List<BikeModel> remoteBikes) {
    final pendingBikeIds = _storage.getPendingBikeIds().toSet();
    final localById = <String, BikeModel>{
      for (final b in _store.bikes) b.id: b,
    };
    final merged = <String, BikeModel>{};
    for (final remote in remoteBikes) {
      if (pendingBikeIds.contains(remote.id) && localById.containsKey(remote.id)) {
        merged[remote.id] = localById[remote.id]!;
      } else {
        final local = localById[remote.id];
        merged[remote.id] = local == null
            ? remote
            : remote.copyWith(
                components: _preserveComponentOrder(
                  local.components,
                  remote.components,
                ),
              );
      }
    }
    for (final id in pendingBikeIds) {
      if (!merged.containsKey(id) && localById.containsKey(id)) {
        merged[id] = localById[id]!;
      }
    }
    return merged.values.toList();
  }

  List<ServiceEntry> _mergeRemoteServiceLogsWithPending(
    List<ServiceEntry> remoteLogs,
  ) {
    final pendingIds = _storage.getPendingServiceIds().toSet();
    final merged = <String, ServiceEntry>{
      for (final entry in remoteLogs) entry.id: entry,
    };
    for (final local in _store.allServiceEntries) {
      if (pendingIds.contains(local.id) && !merged.containsKey(local.id)) {
        merged[local.id] = local;
      }
    }
    final list = merged.values.toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  void _scheduleOfflineRetryTimer() {
    if (!enableRealtimeSync) return;
    _offlineSyncTimer ??= Timer.periodic(const Duration(seconds: 12), (_) {
      if (!hasPendingGarageSync) {
        _offlineSyncTimer?.cancel();
        _offlineSyncTimer = null;
        return;
      }
      unawaited(syncPendingGarageData());
    });
  }

  Future<void> _pushBikeSnapshotToRepo(
    String uid,
    BikesRepository repo,
    BikeModel bike,
  ) async {
    _inFlightBikeWrites++;
    try {
      if (repo is FirestoreBikesRepository) {
        await repo
            .updateBikeWithComponents(uid, bike)
            .timeout(const Duration(seconds: 8));
      } else {
        await repo
            .saveComponents(uid, bike.id, bike.components)
            .timeout(const Duration(seconds: 8));
        await repo.updateBike(uid, bike).timeout(const Duration(seconds: 8));
      }
    } finally {
      _inFlightBikeWrites--;
    }
  }

  /// Досинхронізує відкладені зміни пробігу велосипедів, компонентів та записів ТО у Firestore.
  Future<bool> syncPendingGarageData() async {
    if (_isSyncingPendingGarage) return false;
    final pendingServices = _storage.getPendingServiceIds();
    final pendingBikes = _storage.getPendingBikeIds();
    if (pendingServices.isEmpty && pendingBikes.isEmpty) {
      _offlineSyncTimer?.cancel();
      _offlineSyncTimer = null;
      return true;
    }

    final uid = _currentUserId;
    if (uid == null || uid.isEmpty) return false;

    final online = await _offlineMedia.hasInternetConnection();
    if (!online) {
      _scheduleOfflineRetryTimer();
      return false;
    }

    final serviceRepo = _effectiveServiceRepo;
    final bikesRepo = _effectiveBikesRepo;
    _isSyncingPendingGarage = true;
    try {
      for (final entryId in pendingServices) {
        final entry = _store.getServiceEntryById(entryId);
        if (entry == null) {
          await _storage.removePendingServiceId(entryId);
          continue;
        }
        if (serviceRepo == null) continue;
        try {
          await serviceRepo
              .addServiceEntry(uid, entry)
              .timeout(const Duration(seconds: 8));
          await _storage.removePendingServiceId(entryId);
        } catch (_) {}
      }

      for (final bikeId in pendingBikes) {
        BikeModel? localBike;
        for (final b in _store.bikes) {
          if (b.id == bikeId) {
            localBike = b;
            break;
          }
        }
        if (localBike == null) {
          await _storage.removePendingBikeId(bikeId);
          continue;
        }
        if (bikesRepo == null) continue;
        try {
          await _pushBikeSnapshotToRepo(uid, bikesRepo, localBike);
          await _storage.removePendingBikeId(bikeId);
        } catch (_) {}
      }

      if (!hasPendingGarageSync) {
        _offlineSyncTimer?.cancel();
        _offlineSyncTimer = null;
      } else {
        _scheduleOfflineRetryTimer();
      }
      return !hasPendingGarageSync;
    } finally {
      _isSyncingPendingGarage = false;
    }
  }

  // ===================== FULL CRUD (ХМАРНА СИНХРОНІЗАЦІЯ + СТАН МУТАЦІЙ) =====================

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

  Future<bool> setActiveBike(String bikeId) {
    return _runMutation(() async {
      final prevBikes = List<BikeModel>.from(_store.bikes);
      _store.setActiveBike(bikeId);
      try {
        final uid = _currentUserId;
        final bikesRepo = _effectiveBikesRepo;
        if (uid != null && uid.isNotEmpty && bikesRepo != null) {
          await bikesRepo.setActiveBike(uid, bikeId);
        }
        await _persistAsync();
      } catch (e) {
        _store.setBikesAndServiceLogs(bikes: prevBikes);
        rethrow;
      }
    });
  }

  Future<BikeModel?> addBike({
    String? bikeId,
    required String brand,
    required String model,
    required String category,
    required double mileageKm,
    required double weightKg,
    required List<BikeComponent> components,
    bool makeActive = false,
    String? imageUrl,
  }) async {
    BikeModel? result;
    final ok = await _runMutation(() async {
      final uid = _currentUserId;
      final bikesRepo = _effectiveBikesRepo;
      final stamp = DateTime.now().microsecondsSinceEpoch;
      final resolvedBikeId =
          (bikeId != null && bikeId.isNotEmpty) ? bikeId : 'bike-$stamp';
      final isFirst = _store.bikes.isEmpty;
      final candidate = BikeModel(
        id: resolvedBikeId,
        userId: uid ?? '',
        brand: brand.trim(),
        model: model.trim(),
        category: category,
        typeLabel: category == 'MTB' ? 'Hardtail MTB' : category,
        year: DateTime.now().year,
        colorName: 'Matte Emerald',
        weightKg: weightKg,
        initialMileageKm: mileageKm,
        mileageKm: mileageKm,
        isActive: makeActive || isFirst,
        description: 'Custom bicycle added to Bike Diary garage.',
        imageUrl: imageUrl,
        components: components
            .map((c) => c.copyWith(bikeId: resolvedBikeId))
            .toList(),
      );

      if (uid != null && uid.isNotEmpty && bikesRepo != null) {
        final saved = await bikesRepo.addBike(uid, candidate);
        _store.insertBike(saved);
        result = saved;
      } else {
        _store.insertBike(candidate);
        result = candidate;
      }
      await _persistAsync();
    });
    return ok ? result : null;
  }

  Future<bool> updateBike({
    required String bikeId,
    required String fullName,
    required String typeLabel,
    required double weightKg,
    required double mileageKm,
    String? description,
    bool? isActive,
    String? imageUrl,
  }) {
    return _runMutation(() async {
      final prevBikes = List<BikeModel>.from(_store.bikes);
      _store.updateBike(
        bikeId: bikeId,
        fullName: fullName,
        typeLabel: typeLabel,
        weightKg: weightKg,
        mileageKm: mileageKm,
        description: description,
        isActive: isActive,
        imageUrl: imageUrl,
      );
      try {
        final uid = _currentUserId;
        final bikesRepo = _effectiveBikesRepo;
        final updated = _store.getBikeById(bikeId);
        if (uid != null &&
            uid.isNotEmpty &&
            bikesRepo != null &&
            updated != null) {
          _inFlightBikeWrites++;
          try {
            await bikesRepo
                .updateBike(uid, updated)
                .timeout(const Duration(seconds: 8));
          } finally {
            _inFlightBikeWrites--;
          }
        }
        await _persistAsync();
      } catch (e) {
        if (_isTransientSyncError(e)) {
          await _storage.enqueuePendingBikeId(bikeId);
          _scheduleOfflineRetryTimer();
          await _persistAsync();
          return;
        }
        _store.setBikesAndServiceLogs(bikes: prevBikes);
        rethrow;
      }
    });
  }

  Future<bool> deleteBike(String bikeId) {
    return _runMutation(() async {
      final uid = _currentUserId;
      final bikesRepo = _effectiveBikesRepo;
      final serviceRepo = _effectiveServiceRepo;
      final linkedEntries = _store.getServiceEntriesForBike(bikeId);

      if (uid != null && uid.isNotEmpty) {
        if (bikesRepo != null) {
          await bikesRepo.deleteBike(uid, bikeId);
        }
        if (serviceRepo != null && linkedEntries.isNotEmpty) {
          await Future.wait(
            linkedEntries.map((e) => serviceRepo.deleteServiceEntry(uid, e.id)),
          );
        }
      }
      await _storage.removePendingBikeId(bikeId);
      for (final e in linkedEntries) {
        await _storage.removePendingServiceId(e.id);
      }
      _store.deleteBike(bikeId);
      await _persistAsync();
    });
  }

  Future<bool> updateComponent({
    required String bikeId,
    required BikeComponent updatedComponent,
  }) {
    return _runMutation(() async {
      final prevBikes = List<BikeModel>.from(_store.bikes);
      final uid = _currentUserId;
      final bikesRepo = _effectiveBikesRepo;
      final prepared = updatedComponent.copyWith(
        bikeId: bikeId,
        updatedAt: DateTime.now(),
      );
      _store.updateComponent(bikeId: bikeId, updatedComponent: prepared);
      try {
        if (uid != null && uid.isNotEmpty && bikesRepo != null) {
          final online = await _offlineMedia.hasInternetConnection();
          if (!online) {
            await _storage.enqueuePendingBikeId(bikeId);
            _scheduleOfflineRetryTimer();
          } else {
            _inFlightBikeWrites++;
            try {
              await bikesRepo
                  .updateComponent(uid, bikeId, prepared)
                  .timeout(const Duration(seconds: 8));
            } finally {
              _inFlightBikeWrites--;
            }
          }
        }
        await _persistAsync();
      } catch (e) {
        if (_isTransientSyncError(e)) {
          await _storage.enqueuePendingBikeId(bikeId);
          _scheduleOfflineRetryTimer();
          await _persistAsync();
          return;
        }
        _store.setBikesAndServiceLogs(bikes: prevBikes);
        rethrow;
      }
    });
  }

  Future<bool> updateComponentLimit({
    required String bikeId,
    required String componentId,
    required double newLimit,
  }) async {
    final ok = await _runMutation(() async {
      final prevBikes = List<BikeModel>.from(_store.bikes);
      _store.updateComponentLimit(
        bikeId: bikeId,
        componentId: componentId,
        newLimit: newLimit,
      );
      try {
        final uid = _currentUserId;
        final bikesRepo = _effectiveBikesRepo;
        final bike = _store.getBikeById(bikeId);
        final updatedComp = bike?.components
            .where((c) => c.id == componentId)
            .firstOrNull;
        if (uid != null &&
            uid.isNotEmpty &&
            bikesRepo != null &&
            updatedComp != null) {
          final online = await _offlineMedia.hasInternetConnection();
          if (!online) {
            await _storage.enqueuePendingBikeId(bikeId);
            _scheduleOfflineRetryTimer();
          } else {
            _inFlightBikeWrites++;
            try {
              await bikesRepo
                  .updateComponent(uid, bikeId, updatedComp)
                  .timeout(const Duration(seconds: 8));
            } finally {
              _inFlightBikeWrites--;
            }
          }
        }
        await _persistAsync();
      } catch (e) {
        if (_isTransientSyncError(e)) {
          await _storage.enqueuePendingBikeId(bikeId);
          _scheduleOfflineRetryTimer();
          await _persistAsync();
          return;
        }
        _store.setBikesAndServiceLogs(bikes: prevBikes);
        rethrow;
      }
    });
    if (ok) {
      await evaluateWearAlerts();
    }
    return ok;
  }

  Future<bool> updateTrackedComponents({
    required String bikeId,
    required List<BikeComponent> updatedComponents,
  }) async {
    final ok = await _runMutation(() async {
      final prevBikes = List<BikeModel>.from(_store.bikes);
      final uid = _currentUserId;
      final bikesRepo = _effectiveBikesRepo;
      final prepared = updatedComponents
          .map((c) => c.copyWith(bikeId: bikeId))
          .toList();
      _store.updateTrackedComponents(
        bikeId: bikeId,
        updatedComponents: prepared,
      );
      try {
        if (uid != null && uid.isNotEmpty && bikesRepo != null) {
          final online = await _offlineMedia.hasInternetConnection();
          if (!online) {
            await _storage.enqueuePendingBikeId(bikeId);
            _scheduleOfflineRetryTimer();
          } else {
            _inFlightBikeWrites++;
            try {
              await bikesRepo
                  .saveComponents(uid, bikeId, prepared)
                  .timeout(const Duration(seconds: 8));
            } finally {
              _inFlightBikeWrites--;
            }
          }
        }
        await _persistAsync();
      } catch (e) {
        if (_isTransientSyncError(e)) {
          await _storage.enqueuePendingBikeId(bikeId);
          _scheduleOfflineRetryTimer();
          await _persistAsync();
          return;
        }
        _store.setBikesAndServiceLogs(bikes: prevBikes);
        rethrow;
      }
    });
    if (ok) {
      await evaluateWearAlerts();
    }
    return ok;
  }

  Future<bool> deleteComponent({
    required String bikeId,
    required String componentId,
  }) {
    return _runMutation(() async {
      final uid = _currentUserId;
      final bikesRepo = _effectiveBikesRepo;
      if (uid != null && uid.isNotEmpty && bikesRepo != null) {
        _inFlightBikeWrites++;
        try {
          await bikesRepo.deleteComponent(uid, bikeId, componentId);
        } finally {
          _inFlightBikeWrites--;
        }
      }
      _store.deleteComponent(bikeId: bikeId, componentId: componentId);
      await _persistAsync();
    });
  }

  Future<bool> addServiceLog({
    required String bikeId,
    required String componentShortName,
    String? componentId,
    required String workType,
    required double cost,
    required String notes,
    required bool resetWearCounter,
    String dateLabel = 'Oct 12, 2026',
  }) {
    return _runMutation(() async {
      final prevBikes = List<BikeModel>.from(_store.bikes);
      final prevLogs = List<ServiceEntry>.from(_store.allServiceEntries);

      final uid = _currentUserId;
      final serviceRepo = _effectiveServiceRepo;
      final bikesRepo = _effectiveBikesRepo;
      final bike = _store.getBikeById(bikeId);
      final matchedComp = _store.findComponent(
        bikeId,
        componentId: componentId,
        componentShortName: componentShortName,
      );

      final filterCat = workType.contains('Lube')
          ? 'Lube'
          : (workType.contains('Replacement') ? 'Replacements' : 'Maintenance');

      final candidate = ServiceEntry(
        id: 'srv-${DateTime.now().microsecondsSinceEpoch}',
        bikeId: bikeId,
        componentId: matchedComp?.id ?? (componentId ?? ''),
        title: '$componentShortName $workType',
        componentShortName: componentShortName,
        workType: workType,
        filterCategory: filterCat,
        notes: notes.trim().isEmpty
            ? '$workType completed for $componentShortName.'
            : notes.trim(),
        date: DateTime.now(),
        dateLabel: dateLabel,
        mileageAtServiceKm: bike?.mileageKm ?? 0.0,
        cost: cost,
        resetCounter: resetWearCounter,
      );

      _store.insertServiceEntry(candidate);
      await _persistAsync();

      var serviceSynced = serviceRepo == null;
      var compSynced = !(resetWearCounter && matchedComp != null) || bikesRepo == null;

      try {
        if (uid != null && uid.isNotEmpty && (serviceRepo != null || bikesRepo != null)) {
          final online = await _offlineMedia.hasInternetConnection();
          if (!online) {
            if (serviceRepo != null) {
              await _storage.enqueuePendingServiceId(candidate.id);
            }
            if (resetWearCounter && matchedComp != null && bikesRepo != null) {
              await _storage.enqueuePendingBikeId(bikeId);
            }
            _scheduleOfflineRetryTimer();
          } else {
            if (serviceRepo != null) {
              final savedEntry = await serviceRepo
                  .addServiceEntry(uid, candidate)
                  .timeout(const Duration(seconds: 8));
              _store.insertServiceEntry(savedEntry);
              serviceSynced = true;
            }
            if (resetWearCounter && matchedComp != null && bikesRepo != null) {
              _inFlightBikeWrites++;
              try {
                await bikesRepo
                    .updateComponent(
                      uid,
                      bikeId,
                      matchedComp.copyWith(
                        currentUsage: 0,
                        updatedAt: DateTime.now(),
                      ),
                    )
                    .timeout(const Duration(seconds: 8));
                compSynced = true;
              } finally {
                _inFlightBikeWrites--;
              }
            }
          }
        }
      } catch (e) {
        if (_isTransientSyncError(e)) {
          if (!serviceSynced && serviceRepo != null) {
            await _storage.enqueuePendingServiceId(candidate.id);
          }
          if (!compSynced && resetWearCounter && matchedComp != null) {
            await _storage.enqueuePendingBikeId(bikeId);
          }
          _scheduleOfflineRetryTimer();
        } else {
          _store.setBikesAndServiceLogs(bikes: prevBikes, serviceLogs: prevLogs);
          await _persistAsync();
          rethrow;
        }
      }

      if (resetWearCounter && matchedComp != null) {
        await _markComponentNotificationsResolved(bikeId, matchedComp.id);
      }
      await _persistAsync();
    });
  }

  Future<bool> updateServiceLog({
    required String entryId,
    required String componentShortName,
    String? componentId,
    required String workType,
    required double cost,
    required String notes,
    required bool resetWearCounter,
  }) {
    return _runMutation(() async {
      final prevBikes = List<BikeModel>.from(_store.bikes);
      final prevLogs = List<ServiceEntry>.from(_store.allServiceEntries);

      _store.updateServiceEntry(
        entryId: entryId,
        componentShortName: componentShortName,
        componentId: componentId,
        workType: workType,
        cost: cost,
        notes: notes,
        resetWearCounter: resetWearCounter,
      );

      try {
        final uid = _currentUserId;
        final serviceRepo = _effectiveServiceRepo;
        final bikesRepo = _effectiveBikesRepo;
        final updatedEntry = _store.getServiceEntryById(entryId);
        final matchedComp = updatedEntry == null
            ? null
            : _store.findComponent(
                updatedEntry.bikeId,
                componentId: componentId ?? updatedEntry.componentId,
                componentShortName: componentShortName,
              );

        if (uid != null && uid.isNotEmpty && updatedEntry != null) {
          final online = await _offlineMedia.hasInternetConnection();
          if (!online) {
            if (serviceRepo != null) {
              await _storage.enqueuePendingServiceId(updatedEntry.id);
            }
            if (resetWearCounter && matchedComp != null && bikesRepo != null) {
              await _storage.enqueuePendingBikeId(updatedEntry.bikeId);
            }
            _scheduleOfflineRetryTimer();
          } else {
            if (serviceRepo != null) {
              await serviceRepo
                  .updateServiceEntry(uid, updatedEntry)
                  .timeout(const Duration(seconds: 8));
            }
            if (resetWearCounter && matchedComp != null) {
              if (bikesRepo != null) {
                _inFlightBikeWrites++;
                try {
                  await bikesRepo
                      .updateComponent(
                        uid,
                        updatedEntry.bikeId,
                        matchedComp,
                      )
                      .timeout(const Duration(seconds: 8));
                } finally {
                  _inFlightBikeWrites--;
                }
              }
            }
          }
        }
        if (resetWearCounter && matchedComp != null && updatedEntry != null) {
          await _markComponentNotificationsResolved(
            updatedEntry.bikeId,
            matchedComp.id,
          );
        }
        await _persistAsync();
      } catch (e) {
        if (_isTransientSyncError(e)) {
          final updatedEntry = _store.getServiceEntryById(entryId);
          if (updatedEntry != null) {
            await _storage.enqueuePendingServiceId(updatedEntry.id);
            if (resetWearCounter) {
              await _storage.enqueuePendingBikeId(updatedEntry.bikeId);
            }
            _scheduleOfflineRetryTimer();
          }
          await _persistAsync();
          return;
        }
        _store.setBikesAndServiceLogs(bikes: prevBikes, serviceLogs: prevLogs);
        await _persistAsync();
        rethrow;
      }
    });
  }

  Future<bool> deleteServiceLog(String entryId) {
    return _runMutation(() async {
      final uid = _currentUserId;
      final serviceRepo = _effectiveServiceRepo;
      if (uid != null && uid.isNotEmpty && serviceRepo != null) {
        await serviceRepo.deleteServiceEntry(uid, entryId);
      }
      await _storage.removePendingServiceId(entryId);
      _store.deleteServiceEntry(entryId);
      await _persistAsync();
    });
  }

  /// Перераховує пробіг велосипеда й знос його активних деталей після додавання або видалення поїздки (FR-15, FR-18, FR-19)
  Future<void> applyTripDistance({
    String? bikeId,
    String? bikeName,
    required double distanceDeltaKm,
  }) async {
    final updatedBike = _store.applyTripDistance(
      bikeId: bikeId,
      bikeName: bikeName,
      distanceDeltaKm: distanceDeltaKm,
    );
    if (updatedBike == null) return;
    await _persistAsync();
    notifyListeners();

    final uid = _currentUserId;
    final bikesRepo = _effectiveBikesRepo;
    if (uid != null && uid.isNotEmpty && bikesRepo != null) {
      final online = await _offlineMedia.hasInternetConnection();
      if (!online) {
        await _storage.enqueuePendingBikeId(updatedBike.id);
        _scheduleOfflineRetryTimer();
      } else {
        try {
          await _pushBikeSnapshotToRepo(uid, bikesRepo, updatedBike);
          await _storage.removePendingBikeId(updatedBike.id);
        } catch (e) {
          await _storage.enqueuePendingBikeId(updatedBike.id);
          _scheduleOfflineRetryTimer();
          if (!_isTransientSyncError(e)) {
            _errorMessage = e.toString().replaceAll('Exception: ', '');
            notifyListeners();
          }
        }
      }
    }

    await evaluateWearAlerts();
  }

  // ===================== СПОВІЩЕННЯ ТА EMAIL-ІНФОРМУВАННЯ (FR-21, FR-22) =====================

  /// Синхронізує налаштування сповіщень із `ProfileProvider`.
  void syncNotificationSettings({
    bool? maintenanceAlerts,
    bool? emailNotifications,
    String? recipientEmail,
    String? riderName,
    String? localeCode,
    MeasurementUnitSystem? unitSystem,
  }) {
    final prevMaintenance = _maintenanceAlerts;
    final prevEmail = _emailNotifications;
    final prevRecipient = _recipientEmail;

    if (maintenanceAlerts != null) _maintenanceAlerts = maintenanceAlerts;
    if (emailNotifications != null) _emailNotifications = emailNotifications;
    if (recipientEmail != null) _recipientEmail = recipientEmail.trim();
    if (riderName != null && riderName.trim().isNotEmpty) {
      _riderName = riderName.trim();
    }
    if (localeCode != null) _localeCode = localeCode;
    if (unitSystem != null) _unitSystem = unitSystem;

    final becameEmailReady =
        _emailNotifications &&
        _recipientEmail.isNotEmpty &&
        ((!prevEmail && _emailNotifications) ||
            (prevRecipient.isEmpty && _recipientEmail.isNotEmpty));
    final shouldReEvaluate =
        (!prevMaintenance && _maintenanceAlerts) || becameEmailReady;
    if (shouldReEvaluate &&
        _hasLoadedInitialData &&
        !_isLoading &&
        _store.bikes.isNotEmpty) {
      unawaited(evaluateWearAlerts(forceEmailRetry: becameEmailReady));
    }
  }

  void _replaceNotifications(List<AppNotificationModel> items) {
    _notifications
      ..clear()
      ..addAll(items);
    _sortNotifications();
    unawaited(_storage.saveNotifications(_notifications));
  }

  void _sortNotifications() {
    _notifications.sort((a, b) {
      if (!a.isRead && b.isRead) return -1;
      if (a.isRead && !b.isRead) return 1;
      final aCrit = !a.isRead && a.type == 'wear_critical';
      final bCrit = !b.isRead && b.type == 'wear_critical';
      if (aCrit && !bCrit) return -1;
      if (!aCrit && bCrit) return 1;
      return b.createdAt.compareTo(a.createdAt);
    });
  }

  Future<void> _upsertNotification(AppNotificationModel notif) async {
    final idx = _notifications.indexWhere((n) => n.id == notif.id);
    if (idx == -1) {
      _notifications.insert(0, notif);
    } else {
      _notifications[idx] = notif;
    }
    _sortNotifications();
    await _storage.saveNotifications(_notifications);
    notifyListeners();

    final uid = _currentUserId;
    final repo = _effectiveNotificationsRepo;
    if (uid != null && uid.isNotEmpty && repo != null) {
      try {
        await repo.addNotification(uid, notif).timeout(const Duration(seconds: 4));
      } catch (_) {}
    }
  }

  Future<void> _markComponentNotificationsResolved(
    String bikeId,
    String componentId,
  ) async {
    final levels = _storage.getWearAlertLevels();
    final key = '$bikeId:$componentId';
    if (levels.remove(key) != null) {
      await _storage.saveWearAlertLevels(levels);
    }
    bool changed = false;
    for (int i = 0; i < _notifications.length; i++) {
      final n = _notifications[i];
      if (!n.isRead && n.bikeId == bikeId && n.componentId == componentId) {
        _notifications[i] = n.copyWith(isRead: true);
        changed = true;
        final uid = _currentUserId;
        final repo = _effectiveNotificationsRepo;
        if (uid != null && uid.isNotEmpty && repo != null) {
          unawaited(repo.markAsRead(uid, n.id, isRead: true));
        }
      }
    }
    if (changed) {
      await _storage.saveNotifications(_notifications);
      notifyListeners();
    }
  }

  /// Аналізує знос відстежуваних вузлів усіх велосипедів, надсилає push-нагадування (FR-21)
  /// та email-листи про критичний знос (FR-22) із записом у журнал сповіщень.
  Future<List<AppNotificationModel>> evaluateWearAlerts({
    bool forceEmailRetry = false,
  }) async {
    if (_isEvaluatingWearAlerts) return const [];
    _isEvaluatingWearAlerts = true;

    final created = <AppNotificationModel>[];
    try {
      final levels = _storage.getWearAlertLevels();
      bool levelsChanged = false;
      final isUk = _localeCode == 'uk';
      final uid = _currentUserId ?? '';

      for (final bike in _store.bikes) {
        final criticalForEmail = <BikeComponent>[];
        final pendingCriticalNotifs = <AppNotificationModel>[];

        for (final comp in bike.trackedComponents) {
          final key = '${bike.id}:${comp.id}';
          final prevState = levels[key];

          if (comp.status == ComponentStatus.safe) {
            if (prevState != null) {
              levels.remove(key);
              levelsChanged = true;
              await _markComponentNotificationsResolved(bike.id, comp.id);
            }
            continue;
          }

          if (comp.status == ComponentStatus.warning) {
            if (prevState == null) {
              levels[key] = 'warning';
              levelsChanged = true;
              if (_maintenanceAlerts) {
                final notif = _buildWearNotification(
                  uid: uid,
                  bike: bike,
                  comp: comp,
                  isCritical: false,
                  isUk: isUk,
                );
                await _dispatchPush(notif, isCritical: false);
                await _upsertNotification(notif);
                created.add(notif);
              }
            }
            continue;
          }

          // ComponentStatus.critical (<10%)
          final isNewCritical =
              prevState != 'critical' && prevState != 'critical_emailed';
          if (isNewCritical) {
            levels[key] = 'critical';
            levelsChanged = true;

            if (_maintenanceAlerts || _emailNotifications) {
              final notif = _buildWearNotification(
                uid: uid,
                bike: bike,
                comp: comp,
                isCritical: true,
                isUk: isUk,
              );
              if (_maintenanceAlerts) {
                await _dispatchPush(notif, isCritical: true);
              }
              if (_emailNotifications) {
                criticalForEmail.add(comp);
                pendingCriticalNotifs.add(notif);
              } else {
                await _upsertNotification(notif);
                created.add(notif);
              }
            }
          } else if (forceEmailRetry &&
              _emailNotifications &&
              prevState == 'critical') {
            criticalForEmail.add(comp);
          }
        }

        if (_emailNotifications && criticalForEmail.isNotEmpty) {
          final emailTemplate = WearEmailTemplateBuilder.build(
            recipientEmail: _recipientEmail,
            displayName: _riderName,
            bike: bike,
            criticalComponents: criticalForEmail,
            unitSystem: _unitSystem,
            isUk: isUk,
          );
          final result = await _emailSender.sendCriticalWearEmail(emailTemplate);

          for (final comp in criticalForEmail) {
            if (result.sent) {
              levels['${bike.id}:${comp.id}'] = 'critical_emailed';
              levelsChanged = true;
            }
          }

          if (pendingCriticalNotifs.isNotEmpty) {
            for (final baseNotif in pendingCriticalNotifs) {
              final finalized = baseNotif.copyWith(
                emailSent: result.sent,
                message: result.sent
                    ? baseNotif.message
                    : '${baseNotif.message}\n[Email: ${result.details}]',
              );
              await _upsertNotification(finalized);
              created.add(finalized);
            }
          } else if (forceEmailRetry) {
            final summaryNotif = AppNotificationModel(
              id: 'notif-email-${DateTime.now().microsecondsSinceEpoch}',
              userId: uid,
              bikeId: bike.id,
              componentId: criticalForEmail.first.id,
              type: 'wear_critical',
              title: emailTemplate.subject,
              message: result.sent
                  ? emailTemplate.plainText
                  : '${emailTemplate.plainText}\n[Email: ${result.details}]',
              createdAt: DateTime.now(),
              isRead: false,
              emailSent: result.sent,
            );
            await _upsertNotification(summaryNotif);
            created.add(summaryNotif);
          }
        }
      }

      if (levelsChanged) {
        await _storage.saveWearAlertLevels(levels);
      }
    } finally {
      _isEvaluatingWearAlerts = false;
    }

    return created;
  }

  /// Формує шаблон критичного email-звіту для вказаного велосипеда (FR-22).
  WearEmailTemplate? buildCriticalEmailPreviewForBike(String bikeId) {
    final bike = _findBikeOrNull(bikeId);
    if (bike == null) return null;
    final critical = bike.trackedComponents
        .where((c) => c.status == ComponentStatus.critical)
        .toList();
    if (critical.isEmpty) return null;
    return WearEmailTemplateBuilder.build(
      recipientEmail: _recipientEmail,
      displayName: _riderName,
      bike: bike,
      criticalComponents: critical,
      unitSystem: _unitSystem,
      isUk: _localeCode == 'uk',
    );
  }

  String _formatComponentUsage(double value, String unit) {
    if (unit != 'km') {
      return '${value.round()} ${unit == 'hours' && _localeCode == 'uk' ? 'год' : unit}';
    }
    return switch (_unitSystem) {
      MeasurementUnitSystem.metricKm =>
        '${value.round()} ${_localeCode == 'uk' ? 'км' : 'km'}',
      MeasurementUnitSystem.metricMeters =>
        '${(value * 1000).round()} ${_localeCode == 'uk' ? 'м' : 'm'}',
      MeasurementUnitSystem.imperial =>
        '${(value * 0.621371).round()} mi',
    };
  }

  AppNotificationModel _buildWearNotification({
    required String uid,
    required BikeModel bike,
    required BikeComponent comp,
    required bool isCritical,
    required bool isUk,
  }) {
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final usageText = _formatComponentUsage(comp.currentUsage, comp.unit);
    final limitText = _formatComponentUsage(comp.limit, comp.unit);
    final advice = WearEmailTemplateBuilder.adviceForComponent(
      comp,
      isUk: isUk,
    );

    final title = isCritical
        ? (isUk
            ? 'Критичний знос: ${comp.shortName} (${comp.healthPercent}%)'
            : 'Critical Wear Alert: ${comp.shortName} (${comp.healthPercent}% left)!')
        : (isUk
            ? 'Потребує уваги: ${comp.shortName} (${comp.healthPercent}%)'
            : 'Service Reminder: ${comp.shortName} (${comp.healthPercent}% left)');

    final message = isUk
        ? '${bike.fullName} — вузол «${comp.name}» має пробіг $usageText із $limitText. $advice'
        : '${bike.fullName} — ${comp.name} reached $usageText / $limitText. $advice';

    return AppNotificationModel(
      id: 'notif-${isCritical ? 'crit' : 'warn'}-${bike.id}-${comp.id}-$stamp',
      userId: uid,
      bikeId: bike.id,
      componentId: comp.id,
      type: isCritical ? 'wear_critical' : 'wear_warning',
      title: title,
      message: message,
      createdAt: DateTime.now(),
      isRead: false,
      emailSent: false,
    );
  }

  Future<void> _dispatchPush(
    AppNotificationModel notif, {
    required bool isCritical,
  }) async {
    final pushId =
        '${notif.bikeId ?? ''}:${notif.componentId ?? ''}'.hashCode & 0x7fffffff;
    try {
      await _pushDispatcher.showWearAlert(
        id: pushId,
        title: notif.title,
        body: notif.message,
        isCritical: isCritical,
        payload: WearNotificationPayload(
          bikeId: notif.bikeId ?? '',
          componentId: notif.componentId,
          notificationId: notif.id,
        ),
      );
    } catch (_) {}
  }

  Future<void> markNotificationAsRead(
    String notificationId, {
    bool isRead = true,
  }) async {
    final idx = _notifications.indexWhere((n) => n.id == notificationId);
    if (idx == -1) return;
    _notifications[idx] = _notifications[idx].copyWith(isRead: isRead);
    await _storage.saveNotifications(_notifications);
    notifyListeners();

    final uid = _currentUserId;
    final repo = _effectiveNotificationsRepo;
    if (uid != null && uid.isNotEmpty && repo != null) {
      try {
        await repo.markAsRead(uid, notificationId, isRead: isRead);
      } catch (_) {}
    }
  }

  Future<void> markAllNotificationsRead() async {
    bool changed = false;
    final uid = _currentUserId;
    final repo = _effectiveNotificationsRepo;
    for (int i = 0; i < _notifications.length; i++) {
      if (!_notifications[i].isRead) {
        _notifications[i] = _notifications[i].copyWith(isRead: true);
        changed = true;
        if (uid != null && uid.isNotEmpty && repo != null) {
          unawaited(repo.markAsRead(uid, _notifications[i].id, isRead: true));
        }
      }
    }
    if (changed) {
      await _storage.saveNotifications(_notifications);
      notifyListeners();
    }
  }

  Future<void> deleteNotification(String notificationId) async {
    _notifications.removeWhere((n) => n.id == notificationId);
    await _storage.saveNotifications(_notifications);
    notifyListeners();

    final uid = _currentUserId;
    final repo = _effectiveNotificationsRepo;
    if (uid != null && uid.isNotEmpty && repo != null) {
      try {
        await repo.deleteNotification(uid, notificationId);
      } catch (_) {}
    }
  }
}
