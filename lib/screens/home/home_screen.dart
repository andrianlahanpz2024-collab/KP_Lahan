import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_bottom_nav.dart';
import '../../core/widgets/bike_image_display.dart';
import '../../core/widgets/option_picker_sheet.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/trip_route_map_preview.dart';
import '../../l10n/app_localizations.dart';
import '../../models/bike_diary_models.dart';
import '../../providers/bike_diary_provider.dart';
import '../../providers/garage_provider.dart';
import '../../providers/profile_provider.dart';
import '../../repositories/bike_diary_store.dart';
import '../../services/location_service.dart';
import '../../services/ride_metrics_calculator.dart';
import '../diary/trip_form_sheet.dart';
import 'marker_form_sheet.dart';

enum _MarkerVisibilityMode {
  all,
  markersOnly,
  hidden,
}

enum _MarkerAccessFilter {
  all,
  publicOnly,
  privateOnly,
}

/// Головний екран (Home / Map Screen)
class HomeScreen extends StatefulWidget {
  final TileProvider? tileProvider;
  final LocationService? locationService;

  const HomeScreen({
    super.key,
    this.tileProvider,
    this.locationService,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  static const LatLng _defaultUserLocation = LatLng(47.6395, -122.3365);
  static const double _defaultZoom = 14.0;
  static const double _minZoom = 2.2;
  static const double _maxZoom = 19.0;

  static const ColorFilter _identityColorFilter = ColorFilter.mode(
    Colors.transparent,
    BlendMode.dst,
  );

  final MapController _mapController = MapController();
  late final TileProvider _tileProvider;
  late final LocationService _locationService;
  StreamSubscription<LocationSample>? _positionSub;
  StreamSubscription<MapEvent>? _mapEventSub;
  Timer? _trackingTimer;

  LatLng _userLocation = _defaultUserLocation;
  final ValueNotifier<LatLng> _userLocationNotifier = ValueNotifier<LatLng>(
    _defaultUserLocation,
  );
  bool _hasRealLocation = false;
  DateTime? _lastLocationTimestamp;
  double? _lastLocationAltitude;
  double _locationAccuracyMeters = 0.0;
  bool _followUserLocation = true;
  bool _isMapReady = false;
  LocationAccessStatus? _locationStatus;
  GpsPrecision _activePrecision = GpsPrecision.highAccuracy;
  String _activeLocaleCode = 'en';
  bool _isAppForeground = true;

  bool _isTracking = false;
  final RideMetricsTracker _rideTracker = RideMetricsTracker();
  Future<String>? _pendingLocationResolution;
  String? _resolvedRideLocationName;
  bool _locationResolutionStarted = false;
  String? _appliedPreviewTripSignature;

  bool _isPlacingMarker = false;
  bool _isDarkMap = true;
  _MarkerVisibilityMode _markerVisibility = _MarkerVisibilityMode.all;
  _MarkerAccessFilter _markerAccessFilter = _MarkerAccessFilter.all;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tileProvider = widget.tileProvider ?? _createDefaultTileProvider();
    _locationService =
        widget.locationService ?? _createDefaultLocationService();
    _activePrecision =
        context.maybeReadProfile()?.gpsPrecision ?? GpsPrecision.highAccuracy;
    _activeLocaleCode = context.maybeReadProfile()?.localeCode ?? 'en';

    _mapEventSub = _mapController.mapEventStream.listen((event) {
      if (!mounted || !_followUserLocation) return;
      if (event.source == MapEventSource.dragStart ||
          event.source == MapEventSource.onDrag ||
          event.source == MapEventSource.onMultiFinger ||
          event.source == MapEventSource.flingAnimationController ||
          event.source == MapEventSource.keyboard) {
        setState(() {
          _followUserLocation = false;
        });
      }
    });

    _initLocationTracking(requestPermission: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextPrecision =
        context.maybeWatchProfile()?.gpsPrecision ?? GpsPrecision.highAccuracy;
    final nextLocaleCode = context.l10n.languageCode;
    final precisionChanged = nextPrecision != _activePrecision;
    final localeChangedWhileTracking =
        _isTracking && nextLocaleCode != _activeLocaleCode;
    _activePrecision = nextPrecision;
    _activeLocaleCode = nextLocaleCode;
    if ((precisionChanged || localeChangedWhileTracking) &&
        _locationStatus == LocationAccessStatus.granted) {
      _resubscribeLocationStream(
        nextPrecision,
        backgroundTracking: _isTracking,
      );
    }
  }

  int _distanceFilterFor(GpsPrecision precision) => switch (precision) {
        GpsPrecision.highAccuracy => 2,
        GpsPrecision.balanced => 10,
        GpsPrecision.batterySaver => 30,
      };

  BackgroundLocationConfig _buildBackgroundConfig() {
    final l10n = context.l10nRead;
    return BackgroundLocationConfig(
      notificationTitle: l10n.tr(
        'Bike Diary — Recording Ride',
        'Bike Diary — Запис поїздки',
      ),
      notificationText: l10n.tr(
        'Tracking your route and ride time in background',
        'Відстеження маршруту та часу у фоновому режимі',
      ),
      notificationChannelName: l10n.tr(
        'Ride Tracking',
        'Трекінг поїздки',
      ),
      enableWakeLock: true,
    );
  }

  void _resubscribeLocationStream(
    GpsPrecision precision, {
    bool? backgroundTracking,
  }) {
    final activeBackground = backgroundTracking ?? _isTracking;
    _positionSub?.cancel();
    _positionSub = _locationService
        .watchPosition(
          distanceFilterMeters: _distanceFilterFor(precision),
          precision: precision,
          backgroundConfig: activeBackground ? _buildBackgroundConfig() : null,
        )
        .listen(
          (sample) => _applyLocationSample(
            sample,
            moveCamera: _followUserLocation && _isAppForeground,
          ),
          onError: (_) {},
        );
  }

  static TileProvider _createDefaultTileProvider() {
    return AppMapDefaults.createDefaultTileProvider();
  }

  static LocationService _createDefaultLocationService() {
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      return const NoopLocationService();
    }
    return const GeolocatorAppLocationService();
  }

  Future<void> _initLocationTracking({
    required bool requestPermission,
    bool recenterOnFix = false,
  }) async {
    final status = await _locationService.ensurePermission(
      requestIfDenied: requestPermission,
    );
    if (!mounted) return;

    setState(() {
      _locationStatus = status;
    });

    if (status != LocationAccessStatus.granted) {
      if (recenterOnFix) {
        _showLocationUnavailableFeedback(status);
      }
      return;
    }

    final precision =
        context.maybeReadProfile()?.gpsPrecision ?? _activePrecision;
    _activePrecision = precision;

    if (_positionSub == null) {
      _resubscribeLocationStream(precision, backgroundTracking: _isTracking);
    }

    final lastKnown = await _locationService.getLastKnownPosition();
    if (lastKnown != null && mounted) {
      _applyLocationSample(
        lastKnown,
        moveCamera: _followUserLocation || recenterOnFix,
      );
    }

    final current = await _locationService.getCurrentPosition(
      precision: precision,
    );
    if (current != null && mounted) {
      _applyLocationSample(
        current,
        moveCamera: _followUserLocation || recenterOnFix,
      );
    }
  }

  void _applyLocationSample(
    LocationSample sample, {
    required bool moveCamera,
  }) {
    if (!mounted) return;
    if (_lastLocationTimestamp != null &&
        sample.timestamp.isBefore(_lastLocationTimestamp!)) {
      return;
    }
    final nextPoint = LatLng(sample.latitude, sample.longitude);

    setState(() {
      _userLocation = nextPoint;
      _hasRealLocation = true;
      _lastLocationTimestamp = sample.timestamp;
      _lastLocationAltitude = sample.altitude;
      _locationAccuracyMeters = sample.accuracyMeters;

      if (_isTracking) {
        _rideTracker.recordSample(sample);
        _rideTracker.syncElapsedSeconds();
        if (!_locationResolutionStarted) {
          _beginRideLocationResolution(sample.latitude, sample.longitude);
        }
      }
    });
    _userLocationNotifier.value = nextPoint;

    if (moveCamera && _isMapReady && _isAppForeground) {
      final targetZoom = math.max(_mapController.camera.zoom, _defaultZoom);
      _mapController.move(nextPoint, targetZoom);
    }
  }

  void _showLocationUnavailableFeedback(LocationAccessStatus status) {
    final l10n = context.l10nRead;
    final (message, actionLabel, onAction) = switch (status) {
      LocationAccessStatus.serviceDisabled => (
          l10n.tr(
            'Turn on GPS / Location services to center on your position',
            'Увімкніть GPS / геолокацію, щоб відцентрувати мапу на вашій позиції',
          ),
          l10n.tr('Settings', 'Налаштування'),
          () => _locationService.openLocationSettings(),
        ),
      LocationAccessStatus.deniedForever => (
          l10n.tr(
            'Location permission is permanently denied. Enable it in app settings',
            'Доступ до геолокації заборонено назавжди. Увімкніть його в налаштуваннях',
          ),
          l10n.tr('Settings', 'Налаштування'),
          () => _locationService.openAppSettings(),
        ),
      LocationAccessStatus.denied || LocationAccessStatus.granted => (
          l10n.tr(
            'Allow location access to show your real-time position on the map',
            'Надайте доступ до геолокації для показу вашої позиції на мапі',
          ),
          l10n.tr('Allow', 'Дозволити'),
          () => _initLocationTracking(
                requestPermission: true,
                recenterOnFix: true,
              ),
        ),
    };

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF193822),
        content: Text(message, style: const TextStyle(color: Colors.white)),
        action: SnackBarAction(
          label: actionLabel,
          textColor: AppColors.primary,
          onPressed: onAction,
        ),
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final isForeground = state == AppLifecycleState.resumed;
    _isAppForeground = isForeground;

    if (!isForeground || !mounted) {
      return;
    }

    if (_isTracking) {
      setState(() {
        _rideTracker.syncElapsedSeconds();
      });

      if (_followUserLocation && _isMapReady && _hasRealLocation) {
        final targetZoom = math.max(_mapController.camera.zoom, _defaultZoom);
        _mapController.move(_userLocation, targetZoom);
      }

      if (_locationStatus == LocationAccessStatus.granted) {
        if (_positionSub == null) {
          _resubscribeLocationStream(
            _activePrecision,
            backgroundTracking: true,
          );
        }
        unawaited(_refreshPositionOnResume());
      }
    }
  }

  Future<void> _refreshPositionOnResume() async {
    final sample = await _locationService.getCurrentPosition(
      precision: _activePrecision,
    );
    if (sample != null && mounted) {
      _applyLocationSample(
        sample,
        moveCamera: _followUserLocation,
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _trackingTimer?.cancel();
    _positionSub?.cancel();
    _mapEventSub?.cancel();
    _userLocationNotifier.dispose();
    _mapController.dispose();
    super.dispose();
  }

  String _formatDuration(int totalSeconds) {
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      final hh = hours.toString().padLeft(2, '0');
      return '$hh:$mm:$ss';
    }
    return '$mm:$ss';
  }

  void _beginRideLocationResolution(double latitude, double longitude) {
    _locationResolutionStarted = true;
    final isUkrainian = context.l10nRead.isUk;
    _pendingLocationResolution = RideLocationResolver.resolveLocationName(
      latitude: latitude,
      longitude: longitude,
      languageCode: isUkrainian ? 'uk' : 'en',
    ).then((name) {
      _resolvedRideLocationName = name;
      return name;
    });
  }

  void _startTracking() {
    _trackingTimer?.cancel();
    setState(() {
      _isTracking = true;
      _resolvedRideLocationName = null;
      _pendingLocationResolution = null;
      _locationResolutionStarted = false;
      _rideTracker.start(
        initialPoint: _hasRealLocation ? _userLocation : null,
        initialAltitude: _hasRealLocation ? _lastLocationAltitude : null,
        initialSampleTimestamp: _hasRealLocation ? _lastLocationTimestamp : null,
      );
      if (_hasRealLocation) {
        _beginRideLocationResolution(
          _userLocation.latitude,
          _userLocation.longitude,
        );
      }
    });
    if (_locationStatus == LocationAccessStatus.granted) {
      _resubscribeLocationStream(_activePrecision, backgroundTracking: true);
    } else {
      _initLocationTracking(requestPermission: true);
    }
    _trackingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _rideTracker.tickSecond();
        _rideTracker.syncElapsedSeconds();
      });
    });
  }

  Future<void> _stopTracking() async {
    _trackingTimer?.cancel();
    _trackingTimer = null;
    _rideTracker.syncElapsedSeconds();
    final summary = _rideTracker.stop();
    final pendingLocationFuture = _pendingLocationResolution;
    final cachedLocation = _resolvedRideLocationName;
    final hadRealLocation = _hasRealLocation;
    final fallbackPoint = _userLocation;
    final isUkrainian = context.l10nRead.isUk;

    setState(() {
      _isTracking = false;
      _resolvedRideLocationName = null;
      _pendingLocationResolution = null;
      _locationResolutionStarted = false;
    });

    if (_locationStatus == LocationAccessStatus.granted) {
      _resubscribeLocationStream(_activePrecision, backgroundTracking: false);
    }

    String resolvedLocation;
    if (cachedLocation != null && cachedLocation.trim().isNotEmpty) {
      resolvedLocation = cachedLocation;
    } else if (pendingLocationFuture != null) {
      final anchor = summary.routePoints.isNotEmpty
          ? summary.routePoints.first
          : RoutePoint(
              lat: fallbackPoint.latitude,
              lng: fallbackPoint.longitude,
              timestamp: DateTime.now(),
            );
      resolvedLocation = await pendingLocationFuture.timeout(
        const Duration(seconds: 2),
        onTimeout: () => RideLocationResolver.formatCoordinates(
          anchor.lat,
          anchor.lng,
        ),
      );
    } else if (summary.routePoints.isNotEmpty) {
      final firstPoint = summary.routePoints.first;
      resolvedLocation = await RideLocationResolver.resolveLocationName(
        latitude: firstPoint.lat,
        longitude: firstPoint.lng,
        languageCode: isUkrainian ? 'uk' : 'en',
      );
    } else if (hadRealLocation) {
      resolvedLocation = RideLocationResolver.formatCoordinates(
        fallbackPoint.latitude,
        fallbackPoint.longitude,
      );
    } else {
      resolvedLocation = RideLocationResolver.unavailableLabel(
        isUkrainian: isUkrainian,
      );
    }

    if (!mounted) return;
    final activeBikeName =
        context.read<GarageProvider>().activeBike?.fullName ??
        BikeDiaryStore.noBikeName;

    final savedTitle = await TripFormSheet.show(
      context,
      initialBikeName: activeBikeName,
      initialLocation: resolvedLocation,
      initialDurationMinutes: summary.durationMinutes,
      initialDistanceKm: summary.distanceKm,
      initialAvgSpeedKmh: summary.avgSpeedKmh,
      initialMaxSpeedKmh: summary.maxSpeedKmh,
      initialElevationGainM: summary.elevationGainM,
      initialStartedAt: summary.startedAt,
      initialEndedAt: summary.endedAt,
      recordedDurationLabel: _formatDuration(summary.elapsedSeconds),
      initialRoutePoints: summary.routePoints,
      autofocusTitle: true,
    );

    if (savedTitle != null && savedTitle.isNotEmpty && mounted) {
      final l10n = context.l10nRead;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF193822),
          content: Text(
            l10n.tr(
              'Trip "$savedTitle" saved to Ride Diary',
              'Поїздку "$savedTitle" збережено у щоденник',
            ),
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
    }
  }

  List<MapMarkerModel> _filteredMarkers(List<MapMarkerModel> source) {
    return switch (_markerAccessFilter) {
      _MarkerAccessFilter.all => source,
      _MarkerAccessFilter.publicOnly => source
          .where((m) => m.visibility == MarkerVisibility.public)
          .toList(),
      _MarkerAccessFilter.privateOnly => source
          .where((m) => m.visibility == MarkerVisibility.private)
          .toList(),
    };
  }

  Future<void> _pickMarkerVisibility() async {
    final l10n = context.l10nRead;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF121713),
      barrierColor: Colors.black.withValues(alpha: 0.72),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) {
        final maxHeight = MediaQuery.of(ctx).size.height * 0.78;
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            return SafeArea(
              top: false,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxHeight),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 38,
                          height: 4,
                          decoration: BoxDecoration(
                            color: const Color(0xFF3E4940),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            l10n.tr(
                              'Marker Visibility',
                              'Видимість маркерів',
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          GestureDetector(
                            onTap: () => Navigator.of(ctx).pop(),
                            behavior: HitTestBehavior.opaque,
                            child: const Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(
                                Icons.close_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Flexible(
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.tr(
                                  'DISPLAY MODE',
                                  'РЕЖИМ ВІДОБРАЖЕННЯ',
                                ),
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.7,
                                ),
                              ),
                              const SizedBox(height: 8),
                              OptionPickerListCard<_MarkerVisibilityMode>(
                                physics: const NeverScrollableScrollPhysics(),
                                selectedValue: _markerVisibility,
                                items: [
                                  OptionPickerItem<_MarkerVisibilityMode>(
                                    value: _MarkerVisibilityMode.all,
                                    label: l10n.tr('Show All', 'Показати все'),
                                    subtitle: l10n.tr(
                                      'Map markers, chips & Add Marker button',
                                      'Маркери на мапі, підказки та кнопка додавання',
                                    ),
                                    icon: Icons.layers_rounded,
                                  ),
                                  OptionPickerItem<_MarkerVisibilityMode>(
                                    value: _MarkerVisibilityMode.markersOnly,
                                    label: l10n.tr(
                                      'Markers Only',
                                      'Лише маркери',
                                    ),
                                    subtitle: l10n.tr(
                                      'Keep pins on map, hide chips & Add Marker',
                                      'Залишити піни на мапі, приховати підказки й кнопку',
                                    ),
                                    icon: Icons.place_outlined,
                                  ),
                                  OptionPickerItem<_MarkerVisibilityMode>(
                                    value: _MarkerVisibilityMode.hidden,
                                    label: l10n.tr('Hide All', 'Приховати все'),
                                    subtitle: l10n.tr(
                                      'Hide all markers and marker controls',
                                      'Приховати всі маркери та керування ними',
                                    ),
                                    icon: Icons.layers_clear_outlined,
                                  ),
                                ],
                                onSelected: (val) {
                                  if (!mounted) return;
                                  setState(() {
                                    _markerVisibility = val;
                                    if (val != _MarkerVisibilityMode.all) {
                                      _isPlacingMarker = false;
                                    }
                                  });
                                  setSheetState(() {});
                                },
                              ),
                              const SizedBox(height: 16),
                              Text(
                                l10n.tr(
                                  'MARKER FILTER',
                                  'ЯКІ МАРКЕРИ ПОКАЗУВАТИ',
                                ),
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.7,
                                ),
                              ),
                              const SizedBox(height: 8),
                              OptionPickerListCard<_MarkerAccessFilter>(
                                physics: const NeverScrollableScrollPhysics(),
                                selectedValue: _markerAccessFilter,
                                items: [
                                  OptionPickerItem<_MarkerAccessFilter>(
                                    value: _MarkerAccessFilter.all,
                                    label: l10n.tr(
                                      'All Markers',
                                      'Усі маркери',
                                    ),
                                    subtitle: l10n.tr(
                                      'Show both public and private markers',
                                      'Показувати публічні та приватні маркери',
                                    ),
                                    icon: Icons.select_all_rounded,
                                  ),
                                  OptionPickerItem<_MarkerAccessFilter>(
                                    value: _MarkerAccessFilter.publicOnly,
                                    label: l10n.tr(
                                      'Public Markers',
                                      'Публічні',
                                    ),
                                    subtitle: l10n.tr(
                                      'Show only markers visible to everyone',
                                      'Показувати лише публічні маркери',
                                    ),
                                    icon: Icons.public_rounded,
                                  ),
                                  OptionPickerItem<_MarkerAccessFilter>(
                                    value: _MarkerAccessFilter.privateOnly,
                                    label: l10n.tr(
                                      'Private Markers',
                                      'Приватні',
                                    ),
                                    subtitle: l10n.tr(
                                      'Show only your private markers',
                                      'Показувати лише ваші приватні маркери',
                                    ),
                                    icon: Icons.lock_outline_rounded,
                                  ),
                                ],
                                onSelected: (val) {
                                  if (!mounted) return;
                                  setState(() {
                                    _markerAccessFilter = val;
                                  });
                                  setSheetState(() {});
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      PrimaryButton(
                        text: l10n.tr('Done', 'Готово'),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  LatLng _resolveMarkerPoint(MapMarkerModel marker) {
    if (marker.hasCoordinates) {
      return LatLng(marker.latitude, marker.longitude);
    }
    // Fallback for legacy markers saved with only normalized screen fractions
    final latOffset = (0.38 - marker.yFraction) * 0.03;
    final lngOffset = (marker.xFraction - 0.50) * 0.03;
    return LatLng(
      _userLocation.latitude + latOffset,
      _userLocation.longitude + lngOffset,
    );
  }

  void _syncPreviewTripCamera(BikeDiaryProvider diaryProvider) {
    final previewTrip = diaryProvider.mapPreviewTrip;
    final nextSig = previewTrip == null
        ? null
        : '${previewTrip.id}:${diaryProvider.mapPreviewRequestId}';
    if (nextSig == _appliedPreviewTripSignature) return;
    _appliedPreviewTripSignature = nextSig;
    if (previewTrip == null || previewTrip.routePoints.isEmpty) return;
    _followUserLocation = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _isMapReady) {
        _fitCameraToRoute(previewTrip.routePoints);
      }
    });
  }

  void _fitCameraToRoute(List<RoutePoint> routePoints) {
    if (!_isMapReady || routePoints.isEmpty) return;
    if (_followUserLocation) {
      setState(() {
        _followUserLocation = false;
      });
    }
    final points = AppMapDefaults.toLatLngPoints(routePoints);
    final bounds = LatLngBounds.fromPoints(points);
    if (AppMapDefaults.hasBoundsSpan(bounds)) {
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: bounds,
          padding: const EdgeInsets.fromLTRB(48, 120, 48, 220),
          maxZoom: 16.5,
        ),
      );
    } else {
      _mapController.move(points.first, 15.5);
    }
  }

  Future<void> _recenterMap() async {
    setState(() {
      _followUserLocation = true;
    });
    if (_isMapReady) {
      _mapController.moveAndRotate(_userLocation, _defaultZoom, 0.0);
    }
    if (_locationStatus != LocationAccessStatus.granted || _positionSub == null) {
      await _initLocationTracking(
        requestPermission: true,
        recenterOnFix: true,
      );
    } else if (!_hasRealLocation) {
      final latest = await _locationService.getCurrentPosition(
        precision: _activePrecision,
      );
      if (latest != null) {
        _applyLocationSample(latest, moveCamera: _followUserLocation);
      }
    }
  }

  void _zoomBy(double delta) {
    final camera = _mapController.camera;
    final nextZoom = (camera.zoom + delta).clamp(_minZoom, _maxZoom);
    _mapController.move(camera.center, nextZoom);
  }

  double _distanceBetweenPointsKm(LatLng from, LatLng to) {
    final meters = const Distance().as(LengthUnit.Meter, from, to);
    return double.parse((meters / 1000.0).toStringAsFixed(1));
  }

  double _markerDistanceKm(MapMarkerModel marker) {
    if (!marker.hasCoordinates) {
      return marker.distanceKm;
    }
    return _distanceBetweenPointsKm(
      _userLocation,
      LatLng(marker.latitude, marker.longitude),
    );
  }

  String _markerChipLabel(MapMarkerModel marker) {
    final profile = context.maybeWatchProfile();
    final distanceKm = _markerDistanceKm(marker);
    final distanceLabel =
        profile?.formatDistanceValue(distanceKm) ??
        distanceKm.toStringAsFixed(1);
    final distanceUnit = profile?.distanceUnit ?? 'km';
    return '${marker.title} • $distanceLabel $distanceUnit';
  }

  Future<void> _focusAndOpenMarker(MapMarkerModel marker) async {
    final target = _resolveMarkerPoint(marker);
    final currentZoom = _mapController.camera.zoom;
    setState(() {
      _followUserLocation = false;
    });
    _mapController.move(target, math.max(currentZoom, _defaultZoom));
    await MarkerFormSheet.show(
      context,
      existingMarker: marker,
      initialDistanceKm: _markerDistanceKm(marker),
      userLocationListenable: _userLocationNotifier,
    );
  }

  Future<void> _onMapTapToPlace(
    Offset localPosition,
    LatLng point,
  ) async {
    if (!_isPlacingMarker) return;

    final distanceKm = _distanceBetweenPointsKm(_userLocation, point);

    final size = _mapController.camera.nonRotatedSize;
    final x = size.width > 0
        ? (localPosition.dx / size.width).clamp(0.05, 0.95)
        : 0.5;
    final y = size.height > 0
        ? (localPosition.dy / size.height).clamp(0.10, 0.85)
        : 0.4;

    setState(() {
      _isPlacingMarker = false;
    });

    await MarkerFormSheet.show(
      context,
      initialX: x,
      initialY: y,
      initialLatitude: point.latitude,
      initialLongitude: point.longitude,
      initialDistanceKm: distanceKm,
      userLocationListenable: _userLocationNotifier,
    );
  }

  @override
  Widget build(BuildContext context) {
    final showPins = _markerVisibility != _MarkerVisibilityMode.hidden;
    final showMarkerHud = _markerVisibility == _MarkerVisibilityMode.all;

    return Scaffold(
      backgroundColor: const Color(0xFF142017),
      bottomNavigationBar: const AppBottomNav(currentIndex: 1),
      body: SizedBox.expand(
        child: Consumer<BikeDiaryProvider>(
          builder: (context, provider, _) {
            _syncPreviewTripCamera(provider);
            final markers = _filteredMarkers(provider.markers);
            final previewTrip = provider.mapPreviewTrip;
            final previewPoints = previewTrip == null
                ? const <LatLng>[]
                : AppMapDefaults.toLatLngPoints(previewTrip.routePoints);
            final previewHasSpan = previewPoints.length >= 2 &&
                AppMapDefaults.hasBoundsSpan(
                  LatLngBounds.fromPoints(previewPoints),
                );
            final previewColor =
                _isTracking ? const Color(0xFF5AC8FA) : AppColors.primary;

            return Stack(
              fit: StackFit.expand,
              children: [
                // Реальна інтерактивна карта світу (OpenStreetMap + FlutterMap)
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _userLocation,
                    initialZoom: _defaultZoom,
                    minZoom: _minZoom,
                    maxZoom: _maxZoom,
                    backgroundColor: _isDarkMap
                        ? const Color(0xFF142017)
                        : const Color(0xFFE5ECE7),
                    backgroundGridOptions: null,
                    cameraConstraint: const CameraConstraint.containLatitude(),
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.all,
                    ),
                    onMapReady: () {
                      _isMapReady = true;
                      final diaryProvider = context.read<BikeDiaryProvider>();
                      final activePreview = diaryProvider.mapPreviewTrip;
                      if (activePreview != null &&
                          activePreview.routePoints.isNotEmpty) {
                        _followUserLocation = false;
                        _appliedPreviewTripSignature =
                            '${activePreview.id}:${diaryProvider.mapPreviewRequestId}';
                        _fitCameraToRoute(activePreview.routePoints);
                      } else if (_hasRealLocation && _followUserLocation) {
                        _mapController.move(_userLocation, _defaultZoom);
                      }
                    },
                  ),
                  children: [
                    ColorFiltered(
                      colorFilter: _isDarkMap
                          ? AppMapDefaults.darkMapColorFilter
                          : _identityColorFilter,
                      child: TileLayer(
                        urlTemplate: AppMapDefaults.osmTileUrlTemplate,
                        userAgentPackageName:
                            AppMapDefaults.userAgentPackageName,
                        maxNativeZoom: 19,
                        tileProvider: _tileProvider,
                      ),
                    ),
                    if (_rideTracker.polylinePoints.length >= 2 ||
                        previewHasSpan)
                      PolylineLayer(
                        polylines: [
                          if (previewHasSpan) ...[
                            Polyline(
                              points: previewPoints,
                              strokeWidth: 7.0,
                              color: const Color(0xAA0A120C),
                            ),
                            Polyline(
                              points: previewPoints,
                              strokeWidth: 4.5,
                              color: previewColor,
                            ),
                          ],
                          if (_rideTracker.polylinePoints.length >= 2)
                            Polyline(
                              points: _rideTracker.polylinePoints,
                              strokeWidth: 4.5,
                              color: AppColors.primary,
                            ),
                        ],
                      ),
                    if (_hasRealLocation && _locationAccuracyMeters > 0)
                      CircleLayer(
                        circles: [
                          CircleMarker(
                            point: _userLocation,
                            radius: _locationAccuracyMeters.clamp(12.0, 120.0),
                            useRadiusInMeter: true,
                            color: AppColors.primary.withValues(alpha: 0.14),
                            borderStrokeWidth: 1.5,
                            borderColor: AppColors.primary.withValues(alpha: 0.45),
                          ),
                        ],
                      ),
                    MarkerLayer(
                      markers: [
                        // Маркер: Поточна позиція користувача (біле кільце + зелена точка)
                        Marker(
                          key: const ValueKey('user-location-marker'),
                          point: _userLocation,
                          width: 36,
                          height: 36,
                          alignment: Alignment.center,
                          child: IgnorePointer(
                            child: Center(
                              child: Container(
                                width: 18,
                                height: 18,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    const BoxShadow(
                                      color: Color(0x55000000),
                                      blurRadius: 6,
                                    ),
                                    BoxShadow(
                                      color: AppColors.primary
                                          .withValues(alpha: 0.6),
                                      blurRadius: 10,
                                      spreadRadius: 2,
                                    ),
                                  ],
                                ),
                                child: Center(
                                  child: Container(
                                    width: 10,
                                    height: 10,
                                    decoration: const BoxDecoration(
                                      color: AppColors.primary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        // Маркери початку й завершення вибраного маршруту
                        if (previewPoints.isNotEmpty) ...[
                          if (previewHasSpan) ...[
                            TripRouteMapPreview.buildEndpointMarker(
                              key: const ValueKey('preview-route-start'),
                              point: previewPoints.first,
                              fillColor: AppColors.primary,
                              size: 12,
                            ),
                            TripRouteMapPreview.buildEndpointMarker(
                              key: const ValueKey('preview-route-end'),
                              point: previewPoints.last,
                              fillColor: previewColor,
                              size: 14,
                            ),
                          ] else
                            TripRouteMapPreview.buildEndpointMarker(
                              key: const ValueKey('preview-route-start'),
                              point: previewPoints.first,
                              fillColor: previewColor,
                              size: 14,
                            ),
                        ],
                        // Користувацькі та стандартні маркери на мапі
                        if (showPins)
                          ...markers.map((marker) {
                            return Marker(
                              key: ValueKey('map-marker-${marker.id}'),
                              point: _resolveMarkerPoint(marker),
                              width: 40,
                              height: 40,
                              alignment: Alignment.center,
                              child: IgnorePointer(
                                ignoring: _isPlacingMarker,
                                child: GestureDetector(
                                  onTap: () => MarkerFormSheet.show(
                                    context,
                                    existingMarker: marker,
                                    initialDistanceKm:
                                        _markerDistanceKm(marker),
                                    userLocationListenable:
                                        _userLocationNotifier,
                                  ),
                                  child: Center(
                                    child: _buildMapMarker(
                                      icon: marker.type.icon,
                                      bgColor: marker.type.color,
                                      iconColor: Colors.black,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),
                      ],
                    ),
                    if (_isPlacingMarker)
                      Positioned.fill(
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onTapUp: (details) {
                            final point = _mapController.camera
                                .screenOffsetToLatLng(details.localPosition);
                            _onMapTapToPlace(details.localPosition, point);
                          },
                        ),
                      ),
                  ],
                ),

                // Основний шар інтерфейсу користувача
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14.0,
                      vertical: 10.0,
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        // ВЕРХНІЙ ЛІВИЙ КУТ: Ready to ride + активний маршрут + підказка розміщення
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 64,
                          child: Align(
                            alignment: Alignment.topLeft,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _buildReadyToRideChip(),
                                if (previewTrip != null) ...[
                                  const SizedBox(height: 8),
                                  _buildRoutePreviewChip(previewTrip, provider),
                                ],
                                if (_isPlacingMarker) ...[
                                  const SizedBox(height: 8),
                                  _buildPlacementBanner(),
                                ],
                              ],
                            ),
                          ),
                        ),

                        // ВЕРХНІЙ ПРАВИЙ КУТ: фокус, шари та масштаб/тема мапи
                        Positioned(
                          top: 0,
                          right: 0,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildCircularControl(
                                icon: Icons.filter_center_focus_rounded,
                                onTap: _recenterMap,
                                borderColor:
                                    (_hasRealLocation && _followUserLocation)
                                        ? AppColors.primary
                                        : const Color(0xFF26382A),
                                iconColor:
                                    (_hasRealLocation && _followUserLocation)
                                        ? AppColors.primary
                                        : Colors.white,
                              ),
                              const SizedBox(height: 10),
                              _buildCircularControl(
                                icon: Icons.layers_rounded,
                                onTap: _pickMarkerVisibility,
                                borderColor: _markerVisibility ==
                                        _MarkerVisibilityMode.hidden
                                    ? AppColors.textSecondary
                                    : ((_markerVisibility !=
                                                _MarkerVisibilityMode.all ||
                                            _markerAccessFilter !=
                                                _MarkerAccessFilter.all)
                                        ? AppColors.primary
                                        : const Color(0xFF26382A)),
                                iconColor: _markerVisibility ==
                                        _MarkerVisibilityMode.hidden
                                    ? AppColors.textSecondary
                                    : ((_markerVisibility !=
                                                _MarkerVisibilityMode.all ||
                                            _markerAccessFilter !=
                                                _MarkerAccessFilter.all)
                                        ? AppColors.primary
                                        : Colors.white),
                              ),
                              const SizedBox(height: 10),
                              _buildMapUtilityCapsule(),
                            ],
                          ),
                        ),

                        // НИЖНІЙ ШАР HUD: плашки відстаней, Add Marker, Active Bike і кнопка трекінгу
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (showMarkerHud) ...[
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Expanded(
                                      child: ConstrainedBox(
                                        constraints: BoxConstraints(
                                          maxHeight: _isTracking ? 74 : 112,
                                        ),
                                        child: SingleChildScrollView(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              for (int i = 0;
                                                  i < markers.length;
                                                  i++) ...[
                                                if (i > 0)
                                                  const SizedBox(height: 6),
                                                GestureDetector(
                                                  onTap: () =>
                                                      _focusAndOpenMarker(
                                                        markers[i],
                                                      ),
                                                  child: _buildDistanceChip(
                                                    icon: markers[i].type.icon,
                                                    iconColor:
                                                        markers[i].type.color,
                                                    title: _markerChipLabel(
                                                      markers[i],
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    _buildAddMarkerButton(),
                                  ],
                                ),
                                const SizedBox(height: 14),
                              ],

                              // КАРТКА ACTIVE BIKE + атрибуція мапи праворуч
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Expanded(
                                    child: Align(
                                      alignment: Alignment.bottomLeft,
                                      child: _buildActiveBikeCard(context),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  _buildOsmAttributionBadge(),
                                ],
                              ),

                              if (_isTracking) ...[
                                const SizedBox(height: 10),
                                _buildLiveTrackingBanner(),
                              ],

                              const SizedBox(height: 12),

                              // ГОЛОВНА КНОПКА START / STOP TRACKING
                              _buildTrackingButton(),

                              const SizedBox(height: 6),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildReadyToRideChip() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF142017),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: _isTracking ? AppColors.primary : const Color(0xFF26382A),
          width: 1.0,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 8,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_isTracking)
            Container(
              width: 9,
              height: 9,
              decoration: const BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
              ),
            )
          else
            Transform.rotate(
              angle: -math.pi / 4,
              child: const Icon(
                Icons.navigation_rounded,
                color: AppColors.primary,
                size: 16,
              ),
            ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              _isTracking
                  ? context.l10n.tr('Recording ride', 'Запис поїздки')
                  : context.l10n.tr('Ready to ride', 'Готовий до поїздки'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlacementBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF142D1B),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.primary, width: 1.0),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.touch_app_rounded,
            color: AppColors.primary,
            size: 16,
          ),
          const SizedBox(width: 6),
          Text(
            context.l10n.tr(
              'Tap map to place marker',
              'Натисніть на мапу для маркера',
            ),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => setState(() => _isPlacingMarker = false),
            child: Text(
              context.l10n.cancel,
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoutePreviewChip(
    TripModel trip,
    BikeDiaryProvider provider,
  ) {
    final profile = context.maybeWatchProfile();
    final distanceLabel =
        profile?.formatDistanceValue(trip.distanceKm) ??
        trip.distanceKm.toStringAsFixed(1);
    final distanceUnit = profile?.distanceUnit ?? 'km';
    return Material(
      color: const Color(0xFF142D1B),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: () => _fitCameraToRoute(trip.routePoints),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.75),
              width: 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.route_rounded,
                color: AppColors.primary,
                size: 16,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  '${trip.title} · $distanceLabel $distanceUnit',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                key: const ValueKey('clear-route-preview-button'),
                onTap: provider.clearMapPreviewTrip,
                behavior: HitTestBehavior.opaque,
                child: const Padding(
                  padding: EdgeInsets.all(2),
                  child: Icon(
                    Icons.close_rounded,
                    color: AppColors.textSecondary,
                    size: 16,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCircularControl({
    required IconData icon,
    VoidCallback? onTap,
    Color borderColor = const Color(0xFF26382A),
    Color iconColor = Colors.white,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: const Color(0xFF142017),
          shape: BoxShape.circle,
          border: Border.all(
            color: borderColor,
            width: 1.0,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x40000000),
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Center(
          child: Icon(
            icon,
            color: iconColor,
            size: 20,
          ),
        ),
      ),
    );
  }

  Widget _buildMapUtilityCapsule() {
    return Container(
      width: 44,
      decoration: BoxDecoration(
        color: const Color(0xFF142017),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: const Color(0xFF26382A),
          width: 1.0,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildCapsuleAction(
            icon: Icons.add_rounded,
            onTap: () => _zoomBy(1.0),
          ),
          const Divider(height: 1, thickness: 1, color: Color(0xFF26382A)),
          _buildCapsuleAction(
            icon: Icons.remove_rounded,
            onTap: () => _zoomBy(-1.0),
          ),
          const Divider(height: 1, thickness: 1, color: Color(0xFF26382A)),
          _buildCapsuleAction(
            icon: _isDarkMap
                ? Icons.light_mode_outlined
                : Icons.dark_mode_outlined,
            iconColor: _isDarkMap ? Colors.white : AppColors.primary,
            onTap: () => setState(() => _isDarkMap = !_isDarkMap),
          ),
        ],
      ),
    );
  }

  Widget _buildCapsuleAction({
    required IconData icon,
    required VoidCallback onTap,
    Color iconColor = Colors.white,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: SizedBox(
        width: 44,
        height: 34,
        child: Center(
          child: Icon(icon, color: iconColor, size: 18),
        ),
      ),
    );
  }

  Widget _buildOsmAttributionBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xCC142017),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF26382A)),
      ),
      child: const Text(
        '© OpenStreetMap',
        style: TextStyle(
          color: AppColors.textSecondary,
          fontSize: 10,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildDistanceChip({
    required IconData icon,
    required Color iconColor,
    required String title,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF142017),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF26382A),
          width: 1.0,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 6,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: iconColor, size: 13),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddMarkerButton() {
    return GestureDetector(
      onTap: () {
        setState(() {
          _isPlacingMarker = !_isPlacingMarker;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 9,
        ),
        decoration: BoxDecoration(
          color: _isPlacingMarker
              ? const Color(0xFF142D1B)
              : const Color(0xFF142017),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: _isPlacingMarker
                ? AppColors.primary
                : const Color(0xFF26382A),
            width: 1.0,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x40000000),
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _isPlacingMarker
                  ? Icons.close_rounded
                  : Icons.add_location_alt_outlined,
              color: AppColors.primary,
              size: 16,
            ),
            const SizedBox(width: 5),
            Text(
              _isPlacingMarker
                  ? context.l10n.tr('Cancel Place', 'Скасувати')
                  : context.l10n.tr('Add Marker', 'Додати маркер'),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickActiveBike(BuildContext context) async {
    final garage = context.read<GarageProvider>();
    final l10n = context.l10nRead;
    final profile = context.maybeReadProfile();
    final distanceUnit = profile?.distanceUnit ?? 'km';

    final activeBikeId =
        garage.activeBike?.id ?? BikeDiaryStore.noActiveBikeId;
    final items = <OptionPickerItem<String>>[
      ...garage.bikes.map((b) {
        final mileage =
            (profile?.convertDistance(b.mileageKm) ?? b.mileageKm).round();
        return OptionPickerItem<String>(
          value: b.id,
          label: b.fullName,
          subtitle: '${b.typeLabel} · $mileage $distanceUnit',
          leading: BikePhotoThumbnail(
            bike: b,
            size: 40,
            borderRadius: 10,
            isSelected: b.id == activeBikeId,
            fallbackIconSize: 20,
          ),
        );
      }),
      OptionPickerItem<String>(
        value: BikeDiaryStore.noActiveBikeId,
        label: l10n.withoutBike,
        subtitle: l10n.tr(
          'Track rides without linking a bicycle',
          'Записувати поїздки без прив’язки до велосипеда',
        ),
        leading: BikePhotoThumbnail(
          bike: null,
          isNoBike: true,
          size: 40,
          borderRadius: 10,
          isSelected: activeBikeId == BikeDiaryStore.noActiveBikeId,
          fallbackIconSize: 20,
        ),
      ),
    ];

    final selectedId = await showOptionPickerSheet<String>(
      context: context,
      title: l10n.tr(
        'Select Active Bike',
        'Оберіть активний велосипед',
      ),
      selectedValue: activeBikeId,
      items: items,
    );

    if (selectedId != null && mounted) {
      garage.setActiveBike(selectedId);
    }
  }

  Widget _buildActiveBikeCard(BuildContext context) {
    return GestureDetector(
      onTap: () => _pickActiveBike(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF142017),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFF26382A),
            width: 1.0,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x40000000),
              blurRadius: 10,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Consumer<GarageProvider>(
          builder: (context, garage, _) {
            final activeBike = garage.activeBike;
            final activeName =
                activeBike?.fullName ?? context.l10n.withoutBike;
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Мініатюра велосипеда
                BikePhotoThumbnail(
                  bike: activeBike,
                  isNoBike: activeBike == null,
                  fallbackIconColor: activeBike != null
                      ? const Color(0xFF5AC8FA)
                      : AppColors.textSecondary,
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.tr('ACTIVE BIKE', 'АКТИВНИЙ ВЕЛОСИПЕД'),
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        activeName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: AppColors.textSecondary,
                  size: 20,
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildBannerMetric({
    required String label,
    required String value,
    required Alignment alignment,
    required CrossAxisAlignment crossAxisAlignment,
    double letterSpacing = 0.5,
    double valueFontSize = 16,
    Color valueColor = Colors.white,
  }) {
    return Column(
      crossAxisAlignment: crossAxisAlignment,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: alignment,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.bold,
              letterSpacing: letterSpacing,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: alignment,
          child: Text(
            value,
            style: TextStyle(
              fontSize: valueFontSize,
              fontWeight: FontWeight.bold,
              color: valueColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLiveTrackingBanner() {
    final l10n = context.l10n;
    final profile = context.maybeWatchProfile();
    final distanceKm = _rideTracker.distanceMeters / 1000.0;
    final distanceLabel =
        profile?.formatDistanceValue(distanceKm, decimals: 2) ??
        distanceKm.toStringAsFixed(2);
    final distanceUnit = profile?.distanceUnit ?? 'km';
    final currentSpeedKmh = _rideTracker.currentSpeedKmh;
    final convertedSpeed =
        profile?.convertSpeed(currentSpeedKmh) ?? currentSpeedKmh;
    final speedLabel = convertedSpeed.toStringAsFixed(1);
    final speedUnit =
        profile?.speedUnit ?? (l10n.isUk ? 'км/год' : 'km/h');
    final divider = Container(
      width: 1,
      height: 30,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      color: const Color(0xFF26382A),
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF142017),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.55)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            flex: 9,
            child: Row(
              children: [
                const Icon(
                  Icons.timer_outlined,
                  color: AppColors.primary,
                  size: 18,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: _buildBannerMetric(
                    label: l10n.tr('ELAPSED TIME', 'ТРИВАЛІСТЬ'),
                    value: _formatDuration(_rideTracker.elapsedSeconds),
                    alignment: Alignment.centerLeft,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    valueFontSize: 18,
                  ),
                ),
              ],
            ),
          ),
          divider,
          Expanded(
            flex: 12,
            child: _buildBannerMetric(
              label: l10n.tr('CURRENT SPEED', 'ТЕПЕРІШНЯ ШВИДКІСТЬ'),
              value: '$speedLabel $speedUnit',
              alignment: Alignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              letterSpacing: 0.4,
            ),
          ),
          divider,
          Expanded(
            flex: 8,
            child: _buildBannerMetric(
              label: l10n.tr('DISTANCE', 'ВІДСТАНЬ'),
              value: '$distanceLabel $distanceUnit',
              alignment: Alignment.centerRight,
              crossAxisAlignment: CrossAxisAlignment.end,
              valueColor: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrackingButton() {
    final bgColor =
        _isTracking ? const Color(0xFFE85A45) : AppColors.primary;
    final fgColor = _isTracking ? Colors.white : Colors.black;
    final icon = _isTracking
        ? Icons.stop_circle_outlined
        : Icons.play_circle_outline_rounded;
    final label = _isTracking
        ? context.l10n.tr('Stop Tracking', 'Зупинити трекінг')
        : context.l10n.tr('Start Tracking', 'Почати трекінг');

    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: _isTracking ? _stopTracking : _startTracking,
        style: ElevatedButton.styleFrom(
          backgroundColor: bgColor,
          foregroundColor: fgColor,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: fgColor, size: 24),
            const SizedBox(width: 8),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.2,
                    color: fgColor,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMapMarker({
    required IconData icon,
    required Color bgColor,
    required Color iconColor,
  }) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: bgColor,
        shape: BoxShape.circle,
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Center(
        child: Icon(
          icon,
          color: iconColor,
          size: 17,
        ),
      ),
    );
  }
}
