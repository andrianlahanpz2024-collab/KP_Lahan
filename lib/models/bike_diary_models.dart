import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';
import '../repositories/firestore_collections.dart';

export 'mutation_status.dart';
export 'notification_model.dart';
export 'user_profile_model.dart';

/// Статус зносу компонента велосипеда
enum ComponentStatus { safe, warning, critical }

/// Фільтр компонентів за статусом на екрані Bike Health
enum ComponentStatusFilter { all, safe, warning, critical }

extension ComponentStatusFilterLabel on ComponentStatusFilter {
  String get label {
    switch (this) {
      case ComponentStatusFilter.all:
        return 'All';
      case ComponentStatusFilter.safe:
        return 'Safe';
      case ComponentStatusFilter.warning:
        return 'Warning';
      case ComponentStatusFilter.critical:
        return 'Critical';
    }
  }
}

/// Модель компонента велосипеда для моніторингу зносу та сервісних інтервалів
class BikeComponent {
  final String id;
  final String bikeId;
  final String name;
  final String shortName;
  final IconData icon;
  final double currentUsage;
  final double limit;
  final double defaultLimit;
  final String unit;
  final bool isTracked;
  final bool isCustom;
  final DateTime? updatedAt;

  const BikeComponent({
    required this.id,
    this.bikeId = '',
    required this.name,
    required this.shortName,
    required this.icon,
    required this.currentUsage,
    required this.limit,
    required this.defaultLimit,
    this.unit = 'km',
    this.isTracked = true,
    this.isCustom = false,
    this.updatedAt,
  });

  double get remaining => math.max(0, limit - currentUsage);

  double get healthFraction {
    if (limit <= 0) return 1.0;
    return (remaining / limit).clamp(0.0, 1.0);
  }

  int get healthPercent => (healthFraction * 100).round();

  ComponentStatus get status {
    if (healthFraction > 0.30) return ComponentStatus.safe;
    if (healthFraction >= 0.10) return ComponentStatus.warning;
    return ComponentStatus.critical;
  }

  String get statusLabel {
    switch (status) {
      case ComponentStatus.safe:
        return 'Safe';
      case ComponentStatus.warning:
        return 'Warning';
      case ComponentStatus.critical:
        return 'Critical';
    }
  }

  static String _iconKeyFor(IconData icon, String shortName) {
    if (icon == Icons.link_rounded || shortName == 'Chain') return 'chain';
    if (icon == Icons.album_outlined || shortName == 'Brake Pads') {
      return 'pads';
    }
    if (icon == Icons.trip_origin_rounded || shortName == 'Tires') {
      return 'tires';
    }
    if (icon == Icons.settings_outlined || shortName == 'Cassette') {
      return 'cassette';
    }
    if (icon == Icons.swap_vert_rounded || shortName == 'Fork') return 'fork';
    return 'custom';
  }

  static IconData _iconFromKey(String? key, String shortName) {
    switch (key) {
      case 'chain':
        return Icons.link_rounded;
      case 'pads':
        return Icons.album_outlined;
      case 'tires':
        return Icons.trip_origin_rounded;
      case 'cassette':
        return Icons.settings_outlined;
      case 'fork':
        return Icons.swap_vert_rounded;
      default:
        switch (shortName) {
          case 'Chain':
            return Icons.link_rounded;
          case 'Brake Pads':
            return Icons.album_outlined;
          case 'Tires':
            return Icons.trip_origin_rounded;
          case 'Cassette':
            return Icons.settings_outlined;
          case 'Fork':
            return Icons.swap_vert_rounded;
          default:
            return Icons.build_circle_outlined;
        }
    }
  }

  Map<String, dynamic> _baseMap() => {
        'id': id,
        'bikeId': bikeId,
        'name': name,
        'shortName': shortName,
        'iconKey': _iconKeyFor(icon, shortName),
        'currentUsage': currentUsage,
        'limit': limit,
        'defaultLimit': defaultLimit,
        'unit': unit,
        'status': status.name,
        'isTracked': isTracked,
        'isCustom': isCustom,
      };

  Map<String, dynamic> toJson() => {
        ..._baseMap(),
        'updatedAt': updatedAt?.toIso8601String(),
      };

  Map<String, dynamic> toFirestore() => {
        ..._baseMap(),
        'updatedAt': Timestamp.fromDate(updatedAt ?? DateTime.now()),
      };

  factory BikeComponent.fromMap(
    Map<String, dynamic> json, {
    String? id,
    String? bikeId,
  }) {
    final shortName = (json['shortName'] as String?) ?? 'Part';
    final rawUnit = (json['unit'] as String?)?.trim() ?? 'km';
    final isLegacyHours = rawUnit.toLowerCase() == 'hours';
    final scale = isLegacyHours ? 20.0 : 1.0;
    return BikeComponent(
      id: id ?? (json['id'] as String?) ?? '',
      bikeId: bikeId ?? (json['bikeId'] as String?) ?? '',
      name: (json['name'] as String?) ?? shortName,
      shortName: shortName,
      icon: _iconFromKey(json['iconKey'] as String?, shortName),
      currentUsage: ((json['currentUsage'] as num?)?.toDouble() ?? 0.0) * scale,
      limit: ((json['limit'] as num?)?.toDouble() ?? 1500.0) * scale,
      defaultLimit:
          ((json['defaultLimit'] as num?)?.toDouble() ?? 1500.0) * scale,
      unit: isLegacyHours ? 'km' : rawUnit,
      isTracked: (json['isTracked'] as bool?) ?? true,
      isCustom: (json['isCustom'] as bool?) ?? false,
      updatedAt: FirestoreCollections.parseNullableDate(json['updatedAt']),
    );
  }

  factory BikeComponent.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc, {
    String? bikeId,
  }) {
    return BikeComponent.fromMap(
      doc.data() ?? const {},
      id: doc.id,
      bikeId: bikeId,
    );
  }

  factory BikeComponent.fromJson(Map<String, dynamic> json) =>
      BikeComponent.fromMap(json);

  Color get accentColor {
    if (healthFraction > 0.30) return AppColors.primary;
    if (healthFraction >= 0.10) return const Color(0xFFE68A35);
    return const Color(0xFFFF5252);
  }

  Color get badgeBgColor {
    if (healthFraction > 0.30) return const Color(0xFF193721);
    if (healthFraction >= 0.10) return const Color(0xFF3E2814);
    return const Color(0xFF471D1A);
  }

  Color get iconBgColor {
    if (healthFraction > 0.30) return const Color(0xFF17311E);
    if (healthFraction >= 0.10) return const Color(0xFF3A2413);
    return const Color(0xFF441B19);
  }

  Color get cardBorderColor {
    if (healthFraction < 0.10) return const Color(0xFF4F2320);
    return const Color(0xFF232B25);
  }

  BikeComponent copyWith({
    String? id,
    String? bikeId,
    String? name,
    String? shortName,
    IconData? icon,
    double? currentUsage,
    double? limit,
    double? defaultLimit,
    String? unit,
    bool? isTracked,
    bool? isCustom,
    DateTime? updatedAt,
  }) {
    return BikeComponent(
      id: id ?? this.id,
      bikeId: bikeId ?? this.bikeId,
      name: name ?? this.name,
      shortName: shortName ?? this.shortName,
      icon: icon ?? this.icon,
      currentUsage: currentUsage ?? this.currentUsage,
      limit: limit ?? this.limit,
      defaultLimit: defaultLimit ?? this.defaultLimit,
      unit: unit ?? this.unit,
      isTracked: isTracked ?? this.isTracked,
      isCustom: isCustom ?? this.isCustom,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Модель велосипеда користувача
class BikeModel {
  final String id;
  final String userId;
  final String brand;
  final String model;
  final String category;
  final String typeLabel;
  final int year;
  final String colorName;
  final double weightKg;
  final double initialMileageKm;
  final double mileageKm;
  final bool isActive;
  final String description;
  final String? imageAsset;
  final String? imageUrl;
  final List<BikeComponent> components;

  const BikeModel({
    required this.id,
    this.userId = '',
    required this.brand,
    required this.model,
    required this.category,
    required this.typeLabel,
    required this.year,
    required this.colorName,
    required this.weightKg,
    this.initialMileageKm = 0.0,
    required this.mileageKm,
    required this.isActive,
    required this.description,
    this.imageAsset,
    this.imageUrl,
    required this.components,
  });

  String get fullName => model.isEmpty ? brand : '$brand $model';

  List<BikeComponent> get trackedComponents =>
      components.where((c) => c.isTracked).toList();

  int get conditionPercent {
    final tracked = trackedComponents;
    if (tracked.isEmpty) return 100;
    final avg =
        tracked.fold<double>(0, (total, c) => total + c.healthFraction) /
        tracked.length;
    return (avg * 100).round();
  }

  bool get needsAttention => conditionPercent < 35;

  BikeModel copyWith({
    String? id,
    String? userId,
    String? brand,
    String? model,
    String? category,
    String? typeLabel,
    int? year,
    String? colorName,
    double? weightKg,
    double? initialMileageKm,
    double? mileageKm,
    bool? isActive,
    String? description,
    String? imageAsset,
    String? imageUrl,
    List<BikeComponent>? components,
  }) {
    return BikeModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      brand: brand ?? this.brand,
      model: model ?? this.model,
      category: category ?? this.category,
      typeLabel: typeLabel ?? this.typeLabel,
      year: year ?? this.year,
      colorName: colorName ?? this.colorName,
      weightKg: weightKg ?? this.weightKg,
      initialMileageKm: initialMileageKm ?? this.initialMileageKm,
      mileageKm: mileageKm ?? this.mileageKm,
      isActive: isActive ?? this.isActive,
      description: description ?? this.description,
      imageAsset: imageAsset ?? this.imageAsset,
      imageUrl: imageUrl ?? this.imageUrl,
      components: components ?? this.components,
    );
  }

  Map<String, dynamic> toFirestore() => {
        'id': id,
        'userId': userId,
        'brand': brand,
        'model': model,
        'category': category,
        'typeLabel': typeLabel,
        'year': year,
        'colorName': colorName,
        'weightKg': weightKg,
        'initialMileageKm': initialMileageKm,
        'mileageKm': mileageKm,
        'isActive': isActive,
        'description': description,
        'imageAsset': imageAsset,
        'imageUrl': imageUrl,
      };

  Map<String, dynamic> toJson() => {
        ...toFirestore(),
        'components': components.map((c) => c.toJson()).toList(),
      };

  factory BikeModel.fromMap(
    Map<String, dynamic> json, {
    String? id,
    List<BikeComponent>? components,
  }) {
    final resolvedId = id ?? (json['id'] as String?) ?? '';
    final rawComponents = (json['components'] as List<dynamic>?) ?? const [];
    final resolvedComponents = components ??
        rawComponents
            .whereType<Map<String, dynamic>>()
            .map((c) => BikeComponent.fromMap(c, bikeId: resolvedId))
            .toList();
    return BikeModel(
      id: resolvedId,
      userId: (json['userId'] as String?) ?? '',
      brand: (json['brand'] as String?) ?? 'Bike',
      model: (json['model'] as String?) ?? '',
      category: (json['category'] as String?) ?? 'MTB',
      typeLabel: (json['typeLabel'] as String?) ?? 'Hardtail MTB',
      year: (json['year'] as num?)?.toInt() ?? DateTime.now().year,
      colorName: (json['colorName'] as String?) ?? 'Matte Emerald',
      weightKg: (json['weightKg'] as num?)?.toDouble() ?? 13.0,
      initialMileageKm:
          (json['initialMileageKm'] as num?)?.toDouble() ?? 0.0,
      mileageKm: (json['mileageKm'] as num?)?.toDouble() ?? 0.0,
      isActive: (json['isActive'] as bool?) ?? false,
      description: (json['description'] as String?) ?? '',
      imageAsset: json['imageAsset'] as String?,
      imageUrl: json['imageUrl'] as String?,
      components: resolvedComponents,
    );
  }

  factory BikeModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc, {
    List<BikeComponent>? components,
  }) {
    return BikeModel.fromMap(
      doc.data() ?? const {},
      id: doc.id,
      components: components,
    );
  }

  factory BikeModel.fromJson(Map<String, dynamic> json) =>
      BikeModel.fromMap(json);
}

/// Запис журналу обслуговування велосипеда
class ServiceEntry {
  final String id;
  final String bikeId;
  final String componentId;
  final String title;
  final String componentShortName;
  final String workType;
  final String filterCategory;
  final String notes;
  final DateTime date;
  final String dateLabel;
  final double mileageAtServiceKm;
  final double cost;
  final bool resetCounter;

  const ServiceEntry({
    required this.id,
    required this.bikeId,
    this.componentId = '',
    required this.title,
    required this.componentShortName,
    required this.workType,
    required this.filterCategory,
    required this.notes,
    required this.date,
    required this.dateLabel,
    this.mileageAtServiceKm = 0.0,
    required this.cost,
    this.resetCounter = false,
  });

  IconData get icon {
    switch (componentShortName) {
      case 'Chain':
        return Icons.link_rounded;
      case 'Brake Pads':
        return Icons.album_outlined;
      case 'Tires':
        return Icons.trip_origin_rounded;
      case 'Cassette':
        return Icons.settings_outlined;
      case 'Fork':
        return Icons.swap_vert_rounded;
      default:
        return Icons.build_circle_outlined;
    }
  }

  ServiceEntry copyWith({
    String? id,
    String? bikeId,
    String? componentId,
    String? title,
    String? componentShortName,
    String? workType,
    String? filterCategory,
    String? notes,
    DateTime? date,
    String? dateLabel,
    double? mileageAtServiceKm,
    double? cost,
    bool? resetCounter,
  }) {
    return ServiceEntry(
      id: id ?? this.id,
      bikeId: bikeId ?? this.bikeId,
      componentId: componentId ?? this.componentId,
      title: title ?? this.title,
      componentShortName: componentShortName ?? this.componentShortName,
      workType: workType ?? this.workType,
      filterCategory: filterCategory ?? this.filterCategory,
      notes: notes ?? this.notes,
      date: date ?? this.date,
      dateLabel: dateLabel ?? this.dateLabel,
      mileageAtServiceKm: mileageAtServiceKm ?? this.mileageAtServiceKm,
      cost: cost ?? this.cost,
      resetCounter: resetCounter ?? this.resetCounter,
    );
  }

  Map<String, dynamic> _baseMap() => {
        'id': id,
        'bikeId': bikeId,
        'componentId': componentId,
        'title': title,
        'componentShortName': componentShortName,
        'workType': workType,
        'filterCategory': filterCategory,
        'notes': notes,
        'dateLabel': dateLabel,
        'mileageAtServiceKm': mileageAtServiceKm,
        'cost': cost,
        'resetCounter': resetCounter,
      };

  Map<String, dynamic> toJson() => {
        ..._baseMap(),
        'date': date.toIso8601String(),
      };

  Map<String, dynamic> toFirestore() => {
        ..._baseMap(),
        'date': Timestamp.fromDate(date),
      };

  factory ServiceEntry.fromMap(
    Map<String, dynamic> json, {
    String? id,
  }) {
    return ServiceEntry(
      id: id ?? (json['id'] as String?) ?? '',
      bikeId: (json['bikeId'] as String?) ?? '',
      componentId: (json['componentId'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Service Entry',
      componentShortName: (json['componentShortName'] as String?) ?? 'Other',
      workType: (json['workType'] as String?) ?? 'Adjustment',
      filterCategory: (json['filterCategory'] as String?) ?? 'Maintenance',
      notes: (json['notes'] as String?) ?? '',
      date: FirestoreCollections.parseDate(json['date']),
      dateLabel: (json['dateLabel'] as String?) ?? 'Oct 12, 2026',
      mileageAtServiceKm:
          (json['mileageAtServiceKm'] as num?)?.toDouble() ?? 0.0,
      cost: (json['cost'] as num?)?.toDouble() ?? 0.0,
      resetCounter: (json['resetCounter'] as bool?) ?? false,
    );
  }

  factory ServiceEntry.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return ServiceEntry.fromMap(doc.data() ?? const {}, id: doc.id);
  }

  factory ServiceEntry.fromJson(Map<String, dynamic> json) =>
      ServiceEntry.fromMap(json);
}

/// GPS-точка треку поїздки для поля `routePoints` у Firestore
class RoutePoint {
  final double lat;
  final double lng;
  final double alt;
  final DateTime timestamp;

  const RoutePoint({
    required this.lat,
    required this.lng,
    this.alt = 0.0,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'lat': lat,
        'lng': lng,
        'alt': alt,
        'timestamp': timestamp.toIso8601String(),
      };

  Map<String, dynamic> toFirestore() => {
        'lat': lat,
        'lng': lng,
        'alt': alt,
        'timestamp': Timestamp.fromDate(timestamp),
      };

  factory RoutePoint.fromMap(Map<String, dynamic> map) {
    return RoutePoint(
      lat: (map['lat'] as num?)?.toDouble() ?? 0.0,
      lng: (map['lng'] as num?)?.toDouble() ?? 0.0,
      alt: (map['alt'] as num?)?.toDouble() ?? 0.0,
      timestamp: FirestoreCollections.parseDate(map['timestamp']),
    );
  }
}

/// Модель велопоїздки для щоденника поїздок
class TripModel {
  final String id;
  final String userId;
  final String bikeId;
  final String title;
  final String location;
  final DateTime date;
  final DateTime? startedAt;
  final DateTime? endedAt;
  final DateTime? createdAt;
  final String dateTimeLabel;
  final String bikeName;
  final double distanceKm;
  final int durationMinutes;
  final double avgSpeedKmh;
  final double maxSpeedKmh;
  final int elevationGainM;
  final List<RoutePoint> routePoints;
  final String notes;
  final List<String> mediaUrls;
  final Color accentColor;

  const TripModel({
    required this.id,
    this.userId = '',
    this.bikeId = '',
    required this.title,
    required this.location,
    required this.date,
    this.startedAt,
    this.endedAt,
    this.createdAt,
    required this.dateTimeLabel,
    required this.bikeName,
    required this.distanceKm,
    required this.durationMinutes,
    required this.avgSpeedKmh,
    required this.maxSpeedKmh,
    required this.elevationGainM,
    this.routePoints = const [],
    required this.notes,
    this.mediaUrls = const [],
    required this.accentColor,
  });

  static const List<String> _enMonths = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// Перевіряє, чи є підпис застарілим відносним плейсхолдером ("Just now").
  static bool isPlaceholderDateLabel(String label) {
    final normalized = label.trim().toLowerCase();
    return normalized.isEmpty ||
        normalized == 'just now' ||
        normalized == 'щойно';
  }

  /// Форматує дату й час додавання поїздки у зрозумілий рядок для картки та деталей.
  static String formatAddedDateTime(DateTime dateTime, {bool isUk = false}) {
    final local = dateTime.toLocal();
    if (isUk) {
      final day = local.day.toString().padLeft(2, '0');
      final month = local.month.toString().padLeft(2, '0');
      final hh = local.hour.toString().padLeft(2, '0');
      final mm = local.minute.toString().padLeft(2, '0');
      return '$day.$month.${local.year} · $hh:$mm';
    }
    final month = _enMonths[local.month - 1];
    final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';
    return '$month ${local.day}, ${local.year} · $hour12:$minute $period';
  }

  /// Час додавання поїздки (з підтримкою старих записів без поля `createdAt`).
  DateTime? get resolvedAddedAt =>
      createdAt ?? (isPlaceholderDateLabel(dateTimeLabel) ? (endedAt ?? date) : null);

  String get formattedDuration {
    final hours = durationMinutes ~/ 60;
    final mins = durationMinutes % 60;
    return '${hours}h ${mins.toString().padLeft(2, '0')}m';
  }

  TripModel copyWith({
    String? id,
    String? userId,
    String? bikeId,
    String? title,
    String? location,
    DateTime? date,
    DateTime? startedAt,
    DateTime? endedAt,
    DateTime? createdAt,
    String? dateTimeLabel,
    String? bikeName,
    double? distanceKm,
    int? durationMinutes,
    double? avgSpeedKmh,
    double? maxSpeedKmh,
    int? elevationGainM,
    List<RoutePoint>? routePoints,
    String? notes,
    List<String>? mediaUrls,
    Color? accentColor,
  }) {
    return TripModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      bikeId: bikeId ?? this.bikeId,
      title: title ?? this.title,
      location: location ?? this.location,
      date: date ?? this.date,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      createdAt: createdAt ?? this.createdAt,
      dateTimeLabel: dateTimeLabel ?? this.dateTimeLabel,
      bikeName: bikeName ?? this.bikeName,
      distanceKm: distanceKm ?? this.distanceKm,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      avgSpeedKmh: avgSpeedKmh ?? this.avgSpeedKmh,
      maxSpeedKmh: maxSpeedKmh ?? this.maxSpeedKmh,
      elevationGainM: elevationGainM ?? this.elevationGainM,
      routePoints: routePoints ?? this.routePoints,
      notes: notes ?? this.notes,
      mediaUrls: mediaUrls ?? this.mediaUrls,
      accentColor: accentColor ?? this.accentColor,
    );
  }

  Map<String, dynamic> _baseMap() => {
        'id': id,
        'userId': userId,
        'bikeId': bikeId,
        'title': title,
        'location': location,
        'dateTimeLabel': dateTimeLabel,
        'bikeName': bikeName,
        'distanceKm': distanceKm,
        'durationMinutes': durationMinutes,
        'avgSpeedKmh': avgSpeedKmh,
        'maxSpeedKmh': maxSpeedKmh,
        'elevationGainM': elevationGainM,
        'notes': notes,
        'mediaUrls': mediaUrls,
        'accentColorValue': accentColor.toARGB32(),
      };

  Map<String, dynamic> toJson() {
    final start = startedAt ?? date;
    final end = endedAt ?? start.add(Duration(minutes: durationMinutes));
    return {
      ..._baseMap(),
      'startedAt': start.toIso8601String(),
      'endedAt': end.toIso8601String(),
      if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
      'routePoints': routePoints.map((p) => p.toJson()).toList(),
    };
  }

  Map<String, dynamic> toFirestore() {
    final start = startedAt ?? date;
    final end = endedAt ?? start.add(Duration(minutes: durationMinutes));
    return {
      ..._baseMap(),
      'startedAt': Timestamp.fromDate(start),
      'endedAt': Timestamp.fromDate(end),
      if (createdAt != null) 'createdAt': Timestamp.fromDate(createdAt!),
      'routePoints': routePoints.map((p) => p.toFirestore()).toList(),
    };
  }

  factory TripModel.fromMap(
    Map<String, dynamic> map, {
    String? id,
  }) {
    final startDate = FirestoreCollections.parseDate(
      map['startedAt'] ?? map['date'],
    );
    final rawPoints = (map['routePoints'] as List<dynamic>?) ?? const [];
    final rawMedia = (map['mediaUrls'] as List<dynamic>?) ?? const [];
    final colorInt = (map['accentColorValue'] as num?)?.toInt();

    return TripModel(
      id: id ?? (map['id'] as String?) ?? '',
      userId: (map['userId'] as String?) ?? '',
      bikeId: (map['bikeId'] as String?) ?? '',
      title: (map['title'] as String?) ?? 'Ride',
      location: (map['location'] as String?) ?? '',
      date: startDate,
      startedAt: startDate,
      endedAt: FirestoreCollections.parseNullableDate(map['endedAt']),
      createdAt: FirestoreCollections.parseNullableDate(map['createdAt']),
      dateTimeLabel: (map['dateTimeLabel'] as String?) ?? '',
      bikeName: (map['bikeName'] as String?) ?? '',
      distanceKm: (map['distanceKm'] as num?)?.toDouble() ?? 0.0,
      durationMinutes: (map['durationMinutes'] as num?)?.toInt() ?? 0,
      avgSpeedKmh: (map['avgSpeedKmh'] as num?)?.toDouble() ?? 0.0,
      maxSpeedKmh: (map['maxSpeedKmh'] as num?)?.toDouble() ?? 0.0,
      elevationGainM: (map['elevationGainM'] as num?)?.toInt() ?? 0,
      routePoints: rawPoints
          .whereType<Map<String, dynamic>>()
          .map(RoutePoint.fromMap)
          .toList(),
      notes: (map['notes'] as String?) ?? '',
      mediaUrls: rawMedia.whereType<String>().toList(),
      accentColor:
          colorInt != null ? Color(colorInt) : AppColors.primary,
    );
  }

  factory TripModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return TripModel.fromMap(doc.data() ?? const {}, id: doc.id);
  }

  factory TripModel.fromJson(Map<String, dynamic> json) =>
      TripModel.fromMap(json);
}

/// Тип видимості мітки на карті: публічна (для всіх) чи особиста (лише автор)
enum MarkerVisibility { public, private }

/// Тип маркера на мапі
enum MapMarkerType {
  water,
  repair,
  trailhead,
  restStop,
  hazard,
  another,
}

MapMarkerType mapMarkerTypeFromName(String? value) {
  for (final item in MapMarkerType.values) {
    if (item.name == value) return item;
  }
  return MapMarkerType.another;
}

MarkerVisibility markerVisibilityFromName(String? value) {
  return value == MarkerVisibility.private.name
      ? MarkerVisibility.private
      : MarkerVisibility.public;
}

extension MapMarkerTypeStyle on MapMarkerType {
  String get label {
    switch (this) {
      case MapMarkerType.water:
        return 'Water Station';
      case MapMarkerType.repair:
        return 'Repair Shop';
      case MapMarkerType.trailhead:
        return 'Trailhead';
      case MapMarkerType.restStop:
        return 'Rest Stop';
      case MapMarkerType.hazard:
        return 'Caution / Hazard';
      case MapMarkerType.another:
        return 'Another';
    }
  }

  IconData get icon {
    switch (this) {
      case MapMarkerType.water:
        return Icons.water_drop_rounded;
      case MapMarkerType.repair:
        return Icons.build_rounded;
      case MapMarkerType.trailhead:
        return Icons.terrain_rounded;
      case MapMarkerType.restStop:
        return Icons.local_cafe_rounded;
      case MapMarkerType.hazard:
        return Icons.warning_amber_rounded;
      case MapMarkerType.another:
        return Icons.place_rounded;
    }
  }

  Color get color {
    switch (this) {
      case MapMarkerType.water:
        return const Color(0xFF5AC8FA);
      case MapMarkerType.repair:
        return const Color(0xFFFFA94D);
      case MapMarkerType.trailhead:
        return AppColors.primary;
      case MapMarkerType.restStop:
        return const Color(0xFFB388FF);
      case MapMarkerType.hazard:
        return const Color(0xFFFF5A5A);
      case MapMarkerType.another:
        return const Color(0xFFE2E8E3);
    }
  }
}

/// Модель користувацького маркера на мапі
class MapMarkerModel {
  final String id;
  final String userId;
  final String title;
  final MapMarkerType type;
  final double latitude;
  final double longitude;
  final double xFraction;
  final double yFraction;
  final double distanceKm;
  final String notes;
  final String? photoUrl;
  final MarkerVisibility visibility;
  final DateTime? createdAt;

  const MapMarkerModel({
    required this.id,
    this.userId = '',
    required this.title,
    required this.type,
    this.latitude = 0.0,
    this.longitude = 0.0,
    required this.xFraction,
    required this.yFraction,
    required this.distanceKm,
    this.notes = '',
    this.photoUrl,
    this.visibility = MarkerVisibility.public,
    this.createdAt,
  });

  bool get isPublic => visibility == MarkerVisibility.public;

  bool get hasCoordinates => latitude != 0.0 || longitude != 0.0;

  String get chipLabel => '$title • ${distanceKm.toStringAsFixed(1)} km';

  MapMarkerModel copyWith({
    String? id,
    String? userId,
    String? title,
    MapMarkerType? type,
    double? latitude,
    double? longitude,
    double? xFraction,
    double? yFraction,
    double? distanceKm,
    String? notes,
    String? photoUrl,
    bool clearPhotoUrl = false,
    MarkerVisibility? visibility,
    DateTime? createdAt,
  }) {
    return MapMarkerModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      type: type ?? this.type,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      xFraction: xFraction ?? this.xFraction,
      yFraction: yFraction ?? this.yFraction,
      distanceKm: distanceKm ?? this.distanceKm,
      notes: notes ?? this.notes,
      photoUrl: clearPhotoUrl ? null : (photoUrl ?? this.photoUrl),
      visibility: visibility ?? this.visibility,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> _baseMap() => {
        'id': id,
        'userId': userId,
        'title': title,
        'type': type.name,
        'latitude': latitude,
        'longitude': longitude,
        'xFraction': xFraction,
        'yFraction': yFraction,
        'distanceKm': distanceKm,
        'notes': notes,
        'photoUrl': photoUrl,
        'visibility': visibility.name,
      };

  Map<String, dynamic> toJson() => {
        ..._baseMap(),
        'createdAt': createdAt?.toIso8601String(),
      };

  Map<String, dynamic> toFirestore() => {
        ..._baseMap(),
        'createdAt': Timestamp.fromDate(createdAt ?? DateTime.now()),
      };

  factory MapMarkerModel.fromMap(
    Map<String, dynamic> map, {
    String? id,
  }) {
    return MapMarkerModel(
      id: id ?? (map['id'] as String?) ?? '',
      userId: (map['userId'] as String?) ?? '',
      title: (map['title'] as String?) ?? 'Marker',
      type: mapMarkerTypeFromName(map['type'] as String?),
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
      xFraction: (map['xFraction'] as num?)?.toDouble() ?? 0.5,
      yFraction: (map['yFraction'] as num?)?.toDouble() ?? 0.5,
      distanceKm: (map['distanceKm'] as num?)?.toDouble() ?? 0.0,
      notes: (map['notes'] as String?) ?? '',
      photoUrl: map['photoUrl'] as String?,
      visibility: markerVisibilityFromName(map['visibility'] as String?),
      createdAt: FirestoreCollections.parseNullableDate(map['createdAt']),
    );
  }

  factory MapMarkerModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return MapMarkerModel.fromMap(doc.data() ?? const {}, id: doc.id);
  }

  factory MapMarkerModel.fromJson(Map<String, dynamic> json) =>
      MapMarkerModel.fromMap(json);
}
