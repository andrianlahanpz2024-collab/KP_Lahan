import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../models/bike_diary_models.dart';
import '../theme/app_colors.dart';

/// Shared map tile settings, dark filter matrix, and test-safe tile provider.
class AppMapDefaults {
  const AppMapDefaults._();

  static const String osmTileUrlTemplate =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const String userAgentPackageName = 'com.example.lab_3';

  /// Color matrix inverting bright OpenStreetMap tiles into dark mode while preserving hue.
  static const ColorFilter darkMapColorFilter = ColorFilter.matrix(<double>[
    0.5740000009536743, -1.4299999475479126, -0.14399999380111694, 0, 255,
    -0.4259999990463257, -0.429999977350235, -0.14399999380111694, 0, 255,
    -0.4259999990463257, -1.4299999475479126, 0.8559999465942383, 0, 255,
    0, 0, 0, 1, 0,
  ]);

  static TileProvider createDefaultTileProvider() {
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      return _TransparentTestTileProvider();
    }
    return NetworkTileProvider(silenceExceptions: true);
  }

  static List<LatLng> toLatLngPoints(List<RoutePoint> routePoints) =>
      routePoints.map((p) => LatLng(p.lat, p.lng)).toList(growable: false);

  static bool hasBoundsSpan(LatLngBounds bounds) =>
      (bounds.north - bounds.south).abs() > 1e-6 ||
      (bounds.east - bounds.west).abs() > 1e-6;
}

/// Renders a real OpenStreetMap preview automatically fitted to display the entire [routePoints].
class TripRouteMapPreview extends StatelessWidget {
  final List<RoutePoint> routePoints;
  final Color accentColor;
  final EdgeInsets boundsPadding;
  final double maxZoom;
  final double singlePointZoom;
  final double strokeWidth;
  final bool interactive;
  final TileProvider? tileProvider;
  final Widget fallback;

  const TripRouteMapPreview({
    super.key,
    required this.routePoints,
    required this.fallback,
    this.accentColor = AppColors.primary,
    this.boundsPadding = const EdgeInsets.all(14),
    this.maxZoom = 16.5,
    this.singlePointZoom = 15.5,
    this.strokeWidth = 3.5,
    this.interactive = false,
    this.tileProvider,
  });

  @override
  Widget build(BuildContext context) {
    if (routePoints.isEmpty) {
      return fallback;
    }

    final points = AppMapDefaults.toLatLngPoints(routePoints);
    final bounds = LatLngBounds.fromPoints(points);
    final hasSpan = AppMapDefaults.hasBoundsSpan(bounds);

    final mapOptions = hasSpan
        ? MapOptions(
            initialCameraFit: CameraFit.bounds(
              bounds: bounds,
              padding: boundsPadding,
              maxZoom: maxZoom,
            ),
            minZoom: 2.2,
            maxZoom: 18.0,
            backgroundColor: const Color(0xFF142017),
            backgroundGridOptions: null,
            interactionOptions: InteractionOptions(
              flags: interactive ? InteractiveFlag.all : InteractiveFlag.none,
            ),
          )
        : MapOptions(
            initialCenter: points.first,
            initialZoom: singlePointZoom,
            minZoom: 2.2,
            maxZoom: 18.0,
            backgroundColor: const Color(0xFF142017),
            backgroundGridOptions: null,
            interactionOptions: InteractionOptions(
              flags: interactive ? InteractiveFlag.all : InteractiveFlag.none,
            ),
          );

    final mapKey = ValueKey(
      'trip-map-${points.length}-${points.first.latitude.toStringAsFixed(5)}-'
      '${points.first.longitude.toStringAsFixed(5)}-'
      '${points.last.latitude.toStringAsFixed(5)}-'
      '${points.last.longitude.toStringAsFixed(5)}',
    );

    final mapWidget = FlutterMap(
      key: mapKey,
      options: mapOptions,
      children: [
        ColorFiltered(
          colorFilter: AppMapDefaults.darkMapColorFilter,
          child: TileLayer(
            urlTemplate: AppMapDefaults.osmTileUrlTemplate,
            userAgentPackageName: AppMapDefaults.userAgentPackageName,
            maxNativeZoom: 19,
            tileProvider:
                tileProvider ?? AppMapDefaults.createDefaultTileProvider(),
          ),
        ),
        if (points.length >= 2 && hasSpan)
          PolylineLayer(
            polylines: [
              Polyline(
                points: points,
                strokeWidth: strokeWidth + 2.5,
                color: const Color(0xAA0A120C),
              ),
              Polyline(
                points: points,
                strokeWidth: strokeWidth,
                color: accentColor,
              ),
            ],
          ),
        MarkerLayer(
          markers: [
            if (points.length >= 2 && hasSpan) ...[
              buildEndpointMarker(
                point: points.first,
                fillColor: AppColors.primary,
                size: 11,
              ),
              buildEndpointMarker(
                point: points.last,
                fillColor: accentColor,
                size: 13,
              ),
            ] else
              buildEndpointMarker(
                point: points.first,
                fillColor: accentColor,
                size: 14,
              ),
          ],
        ),
      ],
    );

    return interactive ? mapWidget : IgnorePointer(child: mapWidget);
  }

  static Marker buildEndpointMarker({
    Key? key,
    required LatLng point,
    required Color fillColor,
    required double size,
  }) {
    return Marker(
      key: key,
      point: point,
      width: size + 8,
      height: size + 8,
      alignment: Alignment.center,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.45),
              blurRadius: 4,
            ),
          ],
        ),
        padding: const EdgeInsets.all(2.2),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fillColor,
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }
}

class _TransparentTestTileProvider extends TileProvider {
  _TransparentTestTileProvider();

  @override
  ImageProvider<Object> getImage(
    TileCoordinates coordinates,
    TileLayer options,
  ) =>
      MemoryImage(TileProvider.transparentImage);
}
