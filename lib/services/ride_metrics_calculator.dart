import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:latlong2/latlong.dart';

import '../models/bike_diary_models.dart';
import 'location_service.dart';

/// Immutable summary of tracked ride telemetry.
class RideMetricsSummary {
  final double distanceMeters;
  final int elapsedSeconds;
  final int durationMinutes;
  final double avgSpeedKmh;
  final double maxSpeedKmh;
  final int elevationGainM;
  final List<RoutePoint> routePoints;
  final DateTime? startedAt;
  final DateTime? endedAt;

  const RideMetricsSummary({
    required this.distanceMeters,
    required this.elapsedSeconds,
    required this.durationMinutes,
    required this.avgSpeedKmh,
    required this.maxSpeedKmh,
    required this.elevationGainM,
    required this.routePoints,
    this.startedAt,
    this.endedAt,
  });

  double get distanceKm =>
      double.parse((distanceMeters / 1000.0).toStringAsFixed(2));
}

/// Stateful accumulator for real-time GPS distance, speed, duration, and elevation gain.
class RideMetricsTracker {
  /// Minimum horizontal displacement (meters) required to record a step, filtering stationary jitter.
  final double minStepMeters;

  /// GPS fixes with reported accuracy worse than this threshold (meters) are ignored for metrics.
  final double maxAccuracyMeters;

  /// Vertical hysteresis deadband (meters) to suppress GPS altitude noise on flat terrain.
  final double minElevationDeltaMeters;

  /// Single-step altitude change threshold (meters) treated as sensor recalibration rather than climb.
  final double maxElevationJumpMeters;

  /// Plausible cycling speed ceiling (m/s, ~126 km/h) used to reject GPS spike readings.
  final double maxInstantSpeedMps;

  static const Distance _distanceCalculator = Distance();

  bool _isActive = false;
  int _elapsedSeconds = 0;
  double _distanceMeters = 0.0;
  double _currentSpeedMps = 0.0;
  double _maxSpeedMps = 0.0;
  double _elevationGainMeters = 0.0;
  double? _lastAcceptedAltitude;
  DateTime? _lastAcceptedSampleTime;
  DateTime? _lastSpeedUpdateWallTime;
  DateTime? _startedAt;
  final List<LatLng> _polylinePoints = [];
  final List<RoutePoint> _routePoints = [];

  RideMetricsTracker({
    this.minStepMeters = 2.0,
    this.maxAccuracyMeters = 65.0,
    this.minElevationDeltaMeters = 2.0,
    this.maxElevationJumpMeters = 50.0,
    this.maxInstantSpeedMps = 35.0,
  });

  bool get isActive => _isActive;
  int get elapsedSeconds => _elapsedSeconds;
  double get distanceMeters => _distanceMeters;
  double get distanceKm =>
      double.parse((_distanceMeters / 1000.0).toStringAsFixed(2));

  int get durationMinutes {
    if (_elapsedSeconds <= 0) return 0;
    return (_elapsedSeconds / 60.0).round();
  }

  double get avgSpeedKmh {
    if (_elapsedSeconds <= 0 || _distanceMeters <= 0) return 0.0;
    final hours = _elapsedSeconds / 3600.0;
    final raw = (_distanceMeters / 1000.0) / hours;
    return double.parse(raw.toStringAsFixed(1));
  }

  double get currentSpeedKmh =>
      double.parse((_currentSpeedMps * 3.6).toStringAsFixed(1));

  double get maxSpeedKmh {
    final peakKmh = _maxSpeedMps * 3.6;
    return double.parse(math.max(peakKmh, avgSpeedKmh).toStringAsFixed(1));
  }

  int get elevationGainM => _elevationGainMeters.round();
  DateTime? get startedAt => _startedAt;
  List<LatLng> get polylinePoints => List.unmodifiable(_polylinePoints);
  List<RoutePoint> get routePoints => List.unmodifiable(_routePoints);
  RoutePoint? get firstRoutePoint =>
      _routePoints.isEmpty ? null : _routePoints.first;

  /// Starts a new tracking session and resets accumulated metrics.
  void start({
    LatLng? initialPoint,
    double? initialAltitude,
    DateTime? initialSampleTimestamp,
    DateTime? timestamp,
  }) {
    final startTime = timestamp ?? DateTime.now();
    _resetValues();
    _isActive = true;
    _startedAt = startTime;

    if (initialPoint != null) {
      final alt = initialAltitude ?? 0.0;
      _polylinePoints.add(initialPoint);
      _routePoints.add(
        RoutePoint(
          lat: initialPoint.latitude,
          lng: initialPoint.longitude,
          alt: alt,
          timestamp: initialSampleTimestamp ?? startTime,
        ),
      );
      if (alt != 0.0) {
        _lastAcceptedAltitude = alt;
      }
      _lastAcceptedSampleTime = initialSampleTimestamp;
    }
  }

  /// Advances the active riding duration counter by one second.
  void tickSecond() {
    if (_isActive) {
      _elapsedSeconds += 1;
    }
  }

  /// Synchronizes elapsed duration against wall-clock time so backgrounded rides
  /// never lose time when periodic UI timers are throttled or paused.
  void syncElapsedSeconds({DateTime? now}) {
    if (!_isActive || _startedAt == null) return;
    final current = now ?? DateTime.now();
    final wallSeconds = math.max(0, current.difference(_startedAt!).inSeconds);
    if (wallSeconds > _elapsedSeconds) {
      _elapsedSeconds = wallSeconds;
    }
    if (now == null &&
        _currentSpeedMps > 0 &&
        _lastSpeedUpdateWallTime != null &&
        current.difference(_lastSpeedUpdateWallTime!).inSeconds >= 25) {
      _currentSpeedMps = 0.0;
    }
  }

  /// Processes a new GPS sample. Returns `true` if a new route point was appended.
  bool recordSample(LocationSample sample) {
    if (!_isActive) return false;
    if (sample.accuracyMeters > maxAccuracyMeters) return false;

    final nextPoint = LatLng(sample.latitude, sample.longitude);
    if (sample.speedMps > 0 && sample.speedMps <= maxInstantSpeedMps) {
      _maxSpeedMps = math.max(_maxSpeedMps, sample.speedMps);
    }

    if (_polylinePoints.isEmpty) {
      _polylinePoints.add(nextPoint);
      _routePoints.add(
        RoutePoint(
          lat: sample.latitude,
          lng: sample.longitude,
          alt: sample.altitude,
          timestamp: sample.timestamp,
        ),
      );
      _lastAcceptedSampleTime = sample.timestamp;
      if (sample.speedMps >= 0.3 && sample.speedMps <= maxInstantSpeedMps) {
        _currentSpeedMps = sample.speedMps;
        _lastSpeedUpdateWallTime = DateTime.now();
      } else {
        _currentSpeedMps = 0.0;
      }
      _updateAltitude(sample.altitude, dtSeconds: null);
      return true;
    }

    final stepMeters = _distanceCalculator.as(
      LengthUnit.Meter,
      _polylinePoints.last,
      nextPoint,
    );
    if (stepMeters < minStepMeters) {
      if (_lastAcceptedAltitude == null && sample.altitude != 0.0) {
        _lastAcceptedAltitude = sample.altitude;
      }
      if (sample.speedMps >= 0.3 && sample.speedMps <= maxInstantSpeedMps) {
        _currentSpeedMps = sample.speedMps;
        _lastSpeedUpdateWallTime = DateTime.now();
      } else {
        _currentSpeedMps = 0.0;
      }
      return false;
    }

    double? dtSeconds;
    if (_lastAcceptedSampleTime != null) {
      dtSeconds =
          sample.timestamp.difference(_lastAcceptedSampleTime!).inMilliseconds /
          1000.0;
      if (sample.speedMps <= 0 && dtSeconds >= 1.0 && dtSeconds <= 30.0) {
        final inferredSpeedMps = stepMeters / dtSeconds;
        if (inferredSpeedMps <= maxInstantSpeedMps) {
          _maxSpeedMps = math.max(_maxSpeedMps, inferredSpeedMps);
          _currentSpeedMps = inferredSpeedMps;
          _lastSpeedUpdateWallTime = DateTime.now();
        }
      }
    }
    if (sample.speedMps >= 0.3 && sample.speedMps <= maxInstantSpeedMps) {
      _currentSpeedMps = sample.speedMps;
      _lastSpeedUpdateWallTime = DateTime.now();
    } else if (sample.speedMps > 0 && sample.speedMps < 0.3) {
      _currentSpeedMps = 0.0;
    }

    _distanceMeters += stepMeters;
    _polylinePoints.add(nextPoint);
    _routePoints.add(
      RoutePoint(
        lat: sample.latitude,
        lng: sample.longitude,
        alt: sample.altitude,
        timestamp: sample.timestamp,
      ),
    );
    _updateAltitude(sample.altitude, dtSeconds: dtSeconds);
    _lastAcceptedSampleTime = sample.timestamp;
    return true;
  }

  /// Stops tracking and returns a snapshot of the recorded ride, then resets state.
  RideMetricsSummary stop({DateTime? endedAt}) {
    final stopTime = endedAt ?? DateTime.now();
    syncElapsedSeconds(now: stopTime);
    final summary = RideMetricsSummary(
      distanceMeters: _distanceMeters,
      elapsedSeconds: _elapsedSeconds,
      durationMinutes: durationMinutes,
      avgSpeedKmh: avgSpeedKmh,
      maxSpeedKmh: maxSpeedKmh,
      elevationGainM: elevationGainM,
      routePoints: List<RoutePoint>.from(_routePoints),
      startedAt: _startedAt,
      endedAt: stopTime,
    );
    _resetValues();
    return summary;
  }

  void _updateAltitude(double altitude, {required double? dtSeconds}) {
    if (_lastAcceptedAltitude == null) {
      if (altitude != 0.0) {
        _lastAcceptedAltitude = altitude;
      }
      return;
    }

    // Ignore suspicious zeroed altitude fixes unless already near sea level.
    if (altitude == 0.0 && _lastAcceptedAltitude!.abs() > 5.0) {
      return;
    }

    final delta = altitude - _lastAcceptedAltitude!;
    if (delta.abs() > maxElevationJumpMeters &&
        (dtSeconds == null || dtSeconds < 10.0)) {
      _lastAcceptedAltitude = altitude;
      return;
    }

    if (delta >= minElevationDeltaMeters) {
      _elevationGainMeters += delta;
      _lastAcceptedAltitude = altitude;
    } else if (delta <= -minElevationDeltaMeters) {
      _lastAcceptedAltitude = altitude;
    }
  }

  void _resetValues() {
    _isActive = false;
    _elapsedSeconds = 0;
    _distanceMeters = 0.0;
    _currentSpeedMps = 0.0;
    _maxSpeedMps = 0.0;
    _elevationGainMeters = 0.0;
    _lastAcceptedAltitude = null;
    _lastAcceptedSampleTime = null;
    _lastSpeedUpdateWallTime = null;
    _startedAt = null;
    _polylinePoints.clear();
    _routePoints.clear();
  }
}

/// Resolves human-readable ride location names via OpenStreetMap Nominatim with coordinate fallbacks.
class RideLocationResolver {
  const RideLocationResolver._();

  static String formatCoordinates(double latitude, double longitude) {
    return '${latitude.toStringAsFixed(4)}, ${longitude.toStringAsFixed(4)}';
  }

  static String unavailableLabel({required bool isUkrainian}) {
    return isUkrainian ? 'GPS недоступний' : 'GPS unavailable';
  }

  /// Extracts a concise place label from a Nominatim reverse-geocoding payload.
  static String? parseNominatimDisplayName(Map<String, dynamic> json) {
    final address = json['address'];
    if (address is Map) {
      String? pick(List<String> keys) {
        for (final key in keys) {
          final val = address[key]?.toString().trim();
          if (val != null && val.isNotEmpty) return val;
        }
        return null;
      }

      final primary = pick([
        'road',
        'pedestrian',
        'cycleway',
        'park',
        'leisure',
        'suburb',
        'neighbourhood',
        'quarter',
      ]);
      final locality = pick([
        'city',
        'town',
        'village',
        'municipality',
        'county',
        'state',
      ]);

      if (primary != null && locality != null && primary != locality) {
        return '$primary, $locality';
      }
      if (primary != null) return primary;
      if (locality != null) return locality;
    }

    final displayName = json['display_name']?.toString().trim();
    if (displayName != null && displayName.isNotEmpty) {
      final parts = displayName
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .take(2)
          .toList();
      if (parts.isNotEmpty) {
        return parts.join(', ');
      }
    }
    return null;
  }

  /// Resolves a reverse-geocoded place name for [latitude]/[longitude], falling back to coordinates.
  static Future<String> resolveLocationName({
    required double latitude,
    required double longitude,
    String languageCode = 'uk',
    Duration timeout = const Duration(seconds: 2),
  }) async {
    final fallback = formatCoordinates(latitude, longitude);
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      return fallback;
    }

    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'format': 'jsonv2',
        'lat': latitude.toStringAsFixed(6),
        'lon': longitude.toStringAsFixed(6),
        'accept-language': languageCode == 'uk' ? 'uk,en' : 'en',
      });
      final request = await client.getUrl(uri).timeout(timeout);
      request.headers.set('User-Agent', 'BikeDiaryFlutterApp/1.0');
      final response = await request.close().timeout(timeout);
      if (response.statusCode != HttpStatus.ok) {
        return fallback;
      }

      final body = await response.transform(utf8.decoder).join().timeout(timeout);
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final parsed = parseNominatimDisplayName(decoded);
        if (parsed != null && parsed.trim().isNotEmpty) {
          return parsed;
        }
      }
      return fallback;
    } catch (_) {
      return fallback;
    } finally {
      client.close(force: true);
    }
  }
}
