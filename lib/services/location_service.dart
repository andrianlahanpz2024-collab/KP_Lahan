import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import '../models/user_profile_model.dart';

/// Статус доступу до геолокації пристрою
enum LocationAccessStatus {
  granted,
  serviceDisabled,
  denied,
  deniedForever,
}

/// Знімок геопозиції користувача
class LocationSample {
  final double latitude;
  final double longitude;
  final double altitude;
  final double speedMps;
  final double accuracyMeters;
  final DateTime timestamp;

  const LocationSample({
    required this.latitude,
    required this.longitude,
    this.altitude = 0.0,
    this.speedMps = 0.0,
    this.accuracyMeters = 0.0,
    required this.timestamp,
  });

  factory LocationSample.fromPosition(Position position) {
    return LocationSample(
      latitude: position.latitude,
      longitude: position.longitude,
      altitude: position.altitude,
      speedMps: position.speed,
      accuracyMeters: position.accuracy,
      timestamp: position.timestamp,
    );
  }
}

/// Абстракція сервісу геолокації для реальної позиції та стеження за переміщенням
abstract class LocationService {
  Future<LocationAccessStatus> ensurePermission({bool requestIfDenied = true});
  Future<LocationSample?> getLastKnownPosition();
  Future<LocationSample?> getCurrentPosition({
    GpsPrecision precision = GpsPrecision.highAccuracy,
  });
  Stream<LocationSample> watchPosition({
    int distanceFilterMeters = 2,
    GpsPrecision precision = GpsPrecision.highAccuracy,
  });
  Future<bool> openLocationSettings();
  Future<bool> openAppSettings();
}

/// Реалізація сервісу геолокації через пакет `geolocator`
class GeolocatorAppLocationService implements LocationService {
  const GeolocatorAppLocationService();

  LocationAccuracy _accuracyFor(GpsPrecision precision) => switch (precision) {
        GpsPrecision.highAccuracy => LocationAccuracy.high,
        GpsPrecision.balanced => LocationAccuracy.medium,
        GpsPrecision.batterySaver => LocationAccuracy.low,
      };

  Duration _intervalFor(GpsPrecision precision) => switch (precision) {
        GpsPrecision.highAccuracy => const Duration(seconds: 2),
        GpsPrecision.balanced => const Duration(seconds: 5),
        GpsPrecision.batterySaver => const Duration(seconds: 15),
      };

  int _distanceFilterFor(GpsPrecision precision, int requestedMeters) {
    final minimum = switch (precision) {
      GpsPrecision.highAccuracy => 2,
      GpsPrecision.balanced => 10,
      GpsPrecision.batterySaver => 30,
    };
    return math.max(requestedMeters, minimum);
  }

  @override
  Future<LocationAccessStatus> ensurePermission({
    bool requestIfDenied = true,
  }) async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return LocationAccessStatus.serviceDisabled;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && requestIfDenied) {
        permission = await Geolocator.requestPermission();
      }

      return switch (permission) {
        LocationPermission.always ||
        LocationPermission.whileInUse => LocationAccessStatus.granted,
        LocationPermission.deniedForever =>
          LocationAccessStatus.deniedForever,
        LocationPermission.denied ||
        LocationPermission.unableToDetermine => LocationAccessStatus.denied,
      };
    } on PermissionRequestInProgressException {
      final current = await Geolocator.checkPermission();
      return (current == LocationPermission.always ||
              current == LocationPermission.whileInUse)
          ? LocationAccessStatus.granted
          : LocationAccessStatus.denied;
    } catch (_) {
      return LocationAccessStatus.denied;
    }
  }

  @override
  Future<LocationSample?> getLastKnownPosition() async {
    if (kIsWeb) return null;
    try {
      final pos = await Geolocator.getLastKnownPosition();
      return pos != null ? LocationSample.fromPosition(pos) : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<LocationSample?> getCurrentPosition({
    GpsPrecision precision = GpsPrecision.highAccuracy,
  }) async {
    try {
      final accuracy = _accuracyFor(precision);
      final settings = (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
          ? AndroidSettings(
              accuracy: accuracy,
              timeLimit: const Duration(seconds: 10),
            )
          : LocationSettings(
              accuracy: accuracy,
              timeLimit: const Duration(seconds: 10),
            );
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: settings,
      );
      return LocationSample.fromPosition(pos);
    } catch (_) {
      return null;
    }
  }

  @override
  Stream<LocationSample> watchPosition({
    int distanceFilterMeters = 2,
    GpsPrecision precision = GpsPrecision.highAccuracy,
  }) {
    final accuracy = _accuracyFor(precision);
    final distanceFilter = _distanceFilterFor(precision, distanceFilterMeters);
    final settings = (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
        ? AndroidSettings(
            accuracy: accuracy,
            distanceFilter: distanceFilter,
            intervalDuration: _intervalFor(precision),
          )
        : LocationSettings(
            accuracy: accuracy,
            distanceFilter: distanceFilter,
          );
    return Geolocator.getPositionStream(
      locationSettings: settings,
    ).map(LocationSample.fromPosition);
  }

  @override
  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();

  @override
  Future<bool> openAppSettings() => Geolocator.openAppSettings();
}

/// Заглушка для віджет-тестів без нативних платформних каналів
class NoopLocationService implements LocationService {
  const NoopLocationService();

  @override
  Future<LocationAccessStatus> ensurePermission({
    bool requestIfDenied = true,
  }) async => LocationAccessStatus.denied;

  @override
  Future<LocationSample?> getLastKnownPosition() async => null;

  @override
  Future<LocationSample?> getCurrentPosition({
    GpsPrecision precision = GpsPrecision.highAccuracy,
  }) async => null;

  @override
  Stream<LocationSample> watchPosition({
    int distanceFilterMeters = 2,
    GpsPrecision precision = GpsPrecision.highAccuracy,
  }) =>
      const Stream.empty();

  @override
  Future<bool> openLocationSettings() async => false;

  @override
  Future<bool> openAppSettings() async => false;
}
