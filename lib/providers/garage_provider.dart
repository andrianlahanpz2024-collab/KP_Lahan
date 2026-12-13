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
import '../services/wear_alert_service.dart';

/// Провайдер гаража, компонентів та журналу обслуговування з хмарною синхронізацією та локальним кешем
class GarageProvider extends ChangeNotifier {
  final BikeDiaryStore _store;
  final LocalStorageService _storage;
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
  String? _subscribedUserId;

  bool _isLoading = false;
  bool _hasLoadedInitialData = false;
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
    if (Firebase.apps.isNotEmpty) {
      _authSubscription = _authRepo.authStateChanges.listen((user) {
        if (user == null) {
          _cancelCloudStreams();
        }
      });
    }
  }

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  MutationStatus get mutationStatus => _mutationStatus;
  bool get isSaving => _mutationStatus == MutationStatus.saving;
  String? get mutationError => _mutationError;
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
        _store.setBikesAndServiceLogs(
          bikes: remoteBikes,
          serviceLogs: remoteLogs,
        );
        if (remoteBikes != null) {
          unawaited(_storage.saveBikes(remoteBikes));
        }
        if (remoteLogs != null) {
          unawaited(_storage.saveServiceLogs(remoteLogs));
        }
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
    if (uid == null || uid.isEmpty || bikesRepo == null) return;
    try {
      final components = await bikesRepo.getComponents(uid, bikeId);
      _store.updateTrackedComponents(
        bikeId: bikeId,
        updatedComponents: components,
      );
      unawaited(_storage.saveBikes(_store.bikes));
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
          _store.setBikesAndServiceLogs(bikes: bikes);
          unawaited(_storage.saveBikes(bikes));
          notifyListeners();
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
          _store.setBikesAndServiceLogs(serviceLogs: logs);
          unawaited(_storage.saveServiceLogs(logs));
          notifyListeners();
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
    _cancelCloudStreams();
    super.dispose();
  }

  void _persist() {
    unawaited(_storage.saveBikes(_store.bikes));
    unawaited(_storage.saveServiceLogs(_store.allServiceEntries));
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
        _persist();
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
      _persist();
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
          await bikesRepo.updateBike(uid, updated);
        }
        _persist();
      } catch (e) {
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
      _store.deleteBike(bikeId);
      _persist();
    });
  }

  Future<bool> updateComponent({
    required String bikeId,
    required BikeComponent updatedComponent,
  }) {
    return _runMutation(() async {
      final uid = _currentUserId;
      final bikesRepo = _effectiveBikesRepo;
      final prepared = updatedComponent.copyWith(
        bikeId: bikeId,
        updatedAt: DateTime.now(),
      );
      if (uid != null && uid.isNotEmpty && bikesRepo != null) {
        await bikesRepo.updateComponent(uid, bikeId, prepared);
      }
      _store.updateComponent(bikeId: bikeId, updatedComponent: prepared);
      _persist();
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
          await bikesRepo.updateComponent(uid, bikeId, updatedComp);
        }
        _persist();
      } catch (e) {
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
      final uid = _currentUserId;
      final bikesRepo = _effectiveBikesRepo;
      final prepared = updatedComponents
          .map((c) => c.copyWith(bikeId: bikeId))
          .toList();
      if (uid != null && uid.isNotEmpty && bikesRepo != null) {
        await bikesRepo.saveComponents(uid, bikeId, prepared);
      }
      _store.updateTrackedComponents(
        bikeId: bikeId,
        updatedComponents: prepared,
      );
      _persist();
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
        await bikesRepo.deleteComponent(uid, bikeId, componentId);
      }
      _store.deleteComponent(bikeId: bikeId, componentId: componentId);
      _persist();
    });
  }

  Future<bool> addServiceLog({
    required String bikeId,
    required String componentShortName,
    required String workType,
    required double cost,
    required String notes,
    required bool resetWearCounter,
    String dateLabel = 'Oct 12, 2026',
  }) {
    return _runMutation(() async {
      final uid = _currentUserId;
      final serviceRepo = _effectiveServiceRepo;
      final bikesRepo = _effectiveBikesRepo;
      final bike = _store.getBikeById(bikeId);
      final matchedComp = bike?.components
          .where(
            (c) =>
                c.shortName.toLowerCase() == componentShortName.toLowerCase() ||
                c.name.toLowerCase().contains(componentShortName.toLowerCase()),
          )
          .firstOrNull;

      final filterCat = workType.contains('Lube')
          ? 'Lube'
          : (workType.contains('Replacement') ? 'Replacements' : 'Maintenance');

      final candidate = ServiceEntry(
        id: 'srv-${DateTime.now().microsecondsSinceEpoch}',
        bikeId: bikeId,
        componentId: matchedComp?.id ?? '',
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

      ServiceEntry finalEntry = candidate;
      if (uid != null && uid.isNotEmpty && serviceRepo != null) {
        finalEntry = await serviceRepo.addServiceEntry(uid, candidate);
        if (resetWearCounter && matchedComp != null && bikesRepo != null) {
          await bikesRepo.updateComponent(
            uid,
            bikeId,
            matchedComp.copyWith(currentUsage: 0, updatedAt: DateTime.now()),
          );
        }
      }

      _store.insertServiceEntry(finalEntry);
      if (resetWearCounter && matchedComp != null) {
        await _markComponentNotificationsResolved(bikeId, matchedComp.id);
      }
      _persist();
    });
  }

  Future<bool> updateServiceLog({
    required String entryId,
    required String componentShortName,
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
        if (uid != null && uid.isNotEmpty && updatedEntry != null) {
          if (serviceRepo != null) {
            await serviceRepo.updateServiceEntry(uid, updatedEntry);
          }
          if (resetWearCounter) {
            final bike = _store.getBikeById(updatedEntry.bikeId);
            final matchedComp = bike?.components
                .where(
                  (c) =>
                      c.shortName.toLowerCase() ==
                          componentShortName.toLowerCase() ||
                      c.name
                          .toLowerCase()
                          .contains(componentShortName.toLowerCase()),
                )
                .firstOrNull;
            if (matchedComp != null) {
              if (bikesRepo != null) {
                await bikesRepo.updateComponent(
                  uid,
                  updatedEntry.bikeId,
                  matchedComp,
                );
              }
              await _markComponentNotificationsResolved(
                updatedEntry.bikeId,
                matchedComp.id,
              );
            }
          }
        } else if (resetWearCounter && updatedEntry != null) {
          final bike = _store.getBikeById(updatedEntry.bikeId);
          final matchedComp = bike?.components
              .where(
                (c) =>
                    c.shortName.toLowerCase() ==
                        componentShortName.toLowerCase() ||
                    c.name
                        .toLowerCase()
                        .contains(componentShortName.toLowerCase()),
              )
              .firstOrNull;
          if (matchedComp != null) {
            await _markComponentNotificationsResolved(
              updatedEntry.bikeId,
              matchedComp.id,
            );
          }
        }
        _persist();
      } catch (e) {
        _store.setBikesAndServiceLogs(bikes: prevBikes, serviceLogs: prevLogs);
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
      _store.deleteServiceEntry(entryId);
      _persist();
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
    _persist();
    notifyListeners();

    final uid = _currentUserId;
    final bikesRepo = _effectiveBikesRepo;
    if (uid != null && uid.isNotEmpty && bikesRepo != null) {
      try {
        await bikesRepo
            .updateBike(uid, updatedBike)
            .timeout(const Duration(seconds: 4));
        await bikesRepo
            .saveComponents(
              uid,
              updatedBike.id,
              updatedBike.components,
            )
            .timeout(const Duration(seconds: 4));
      } catch (e) {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
        notifyListeners();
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
