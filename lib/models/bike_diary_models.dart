import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';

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
  final String name;
  final String shortName;
  final IconData icon;
  final double currentUsage;
  final double limit;
  final double defaultLimit;
  final String unit;
  final bool isTracked;
  final bool isCustom;

  const BikeComponent({
    required this.id,
    required this.name,
    required this.shortName,
    required this.icon,
    required this.currentUsage,
    required this.limit,
    required this.defaultLimit,
    this.unit = 'km',
    this.isTracked = true,
    this.isCustom = false,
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

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'shortName': shortName,
        'iconKey': _iconKeyFor(icon, shortName),
        'currentUsage': currentUsage,
        'limit': limit,
        'defaultLimit': defaultLimit,
        'unit': unit,
        'isTracked': isTracked,
        'isCustom': isCustom,
      };

  factory BikeComponent.fromJson(Map<String, dynamic> json) {
    final shortName = (json['shortName'] as String?) ?? 'Part';
    return BikeComponent(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? shortName,
      shortName: shortName,
      icon: _iconFromKey(json['iconKey'] as String?, shortName),
      currentUsage: (json['currentUsage'] as num?)?.toDouble() ?? 0.0,
      limit: (json['limit'] as num?)?.toDouble() ?? 1500.0,
      defaultLimit: (json['defaultLimit'] as num?)?.toDouble() ?? 1500.0,
      unit: (json['unit'] as String?) ?? 'km',
      isTracked: (json['isTracked'] as bool?) ?? true,
      isCustom: (json['isCustom'] as bool?) ?? false,
    );
  }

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
    String? name,
    String? shortName,
    IconData? icon,
    double? currentUsage,
    double? limit,
    double? defaultLimit,
    String? unit,
    bool? isTracked,
    bool? isCustom,
  }) {
    return BikeComponent(
      id: id ?? this.id,
      name: name ?? this.name,
      shortName: shortName ?? this.shortName,
      icon: icon ?? this.icon,
      currentUsage: currentUsage ?? this.currentUsage,
      limit: limit ?? this.limit,
      defaultLimit: defaultLimit ?? this.defaultLimit,
      unit: unit ?? this.unit,
      isTracked: isTracked ?? this.isTracked,
      isCustom: isCustom ?? this.isCustom,
    );
  }
}

/// Модель велосипеда користувача
class BikeModel {
  final String id;
  final String brand;
  final String model;
  final String category;
  final String typeLabel;
  final int year;
  final String colorName;
  final double weightKg;
  final double mileageKm;
  final bool isActive;
  final String description;
  final String? imageAsset;
  final List<BikeComponent> components;

  const BikeModel({
    required this.id,
    required this.brand,
    required this.model,
    required this.category,
    required this.typeLabel,
    required this.year,
    required this.colorName,
    required this.weightKg,
    required this.mileageKm,
    required this.isActive,
    required this.description,
    this.imageAsset,
    required this.components,
  });

  String get fullName => model.isEmpty ? brand : '$brand $model';

  List<BikeComponent> get trackedComponents =>
      components.where((c) => c.isTracked).toList();

  int get conditionPercent {
    final tracked = trackedComponents;
    if (tracked.isEmpty) return 100;
    final avg =
        tracked.fold<double>(0, (sum, c) => sum + c.healthFraction) /
        tracked.length;
    return (avg * 100).round();
  }

  bool get needsAttention => conditionPercent < 35;

  BikeModel copyWith({
    String? id,
    String? brand,
    String? model,
    String? category,
    String? typeLabel,
    int? year,
    String? colorName,
    double? weightKg,
    double? mileageKm,
    bool? isActive,
    String? description,
    String? imageAsset,
    List<BikeComponent>? components,
  }) {
    return BikeModel(
      id: id ?? this.id,
      brand: brand ?? this.brand,
      model: model ?? this.model,
      category: category ?? this.category,
      typeLabel: typeLabel ?? this.typeLabel,
      year: year ?? this.year,
      colorName: colorName ?? this.colorName,
      weightKg: weightKg ?? this.weightKg,
      mileageKm: mileageKm ?? this.mileageKm,
      isActive: isActive ?? this.isActive,
      description: description ?? this.description,
      imageAsset: imageAsset ?? this.imageAsset,
      components: components ?? this.components,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'brand': brand,
        'model': model,
        'category': category,
        'typeLabel': typeLabel,
        'year': year,
        'colorName': colorName,
        'weightKg': weightKg,
        'mileageKm': mileageKm,
        'isActive': isActive,
        'description': description,
        'imageAsset': imageAsset,
        'components': components.map((c) => c.toJson()).toList(),
      };

  factory BikeModel.fromJson(Map<String, dynamic> json) {
    final rawComponents = (json['components'] as List<dynamic>?) ?? const [];
    return BikeModel(
      id: (json['id'] as String?) ?? '',
      brand: (json['brand'] as String?) ?? 'Bike',
      model: (json['model'] as String?) ?? '',
      category: (json['category'] as String?) ?? 'MTB',
      typeLabel: (json['typeLabel'] as String?) ?? 'Hardtail MTB',
      year: (json['year'] as num?)?.toInt() ?? DateTime.now().year,
      colorName: (json['colorName'] as String?) ?? 'Matte Emerald',
      weightKg: (json['weightKg'] as num?)?.toDouble() ?? 13.0,
      mileageKm: (json['mileageKm'] as num?)?.toDouble() ?? 0.0,
      isActive: (json['isActive'] as bool?) ?? false,
      description: (json['description'] as String?) ?? '',
      imageAsset: json['imageAsset'] as String?,
      components: rawComponents
          .whereType<Map<String, dynamic>>()
          .map(BikeComponent.fromJson)
          .toList(),
    );
  }
}

/// Запис журналу обслуговування велосипеда
class ServiceEntry {
  final String id;
  final String bikeId;
  final String title;
  final String componentShortName;
  final String workType;
  final String filterCategory;
  final String notes;
  final DateTime date;
  final String dateLabel;
  final double cost;
  final bool resetCounter;

  const ServiceEntry({
    required this.id,
    required this.bikeId,
    required this.title,
    required this.componentShortName,
    required this.workType,
    required this.filterCategory,
    required this.notes,
    required this.date,
    required this.dateLabel,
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
    String? title,
    String? componentShortName,
    String? workType,
    String? filterCategory,
    String? notes,
    DateTime? date,
    String? dateLabel,
    double? cost,
    bool? resetCounter,
  }) {
    return ServiceEntry(
      id: id ?? this.id,
      bikeId: bikeId ?? this.bikeId,
      title: title ?? this.title,
      componentShortName: componentShortName ?? this.componentShortName,
      workType: workType ?? this.workType,
      filterCategory: filterCategory ?? this.filterCategory,
      notes: notes ?? this.notes,
      date: date ?? this.date,
      dateLabel: dateLabel ?? this.dateLabel,
      cost: cost ?? this.cost,
      resetCounter: resetCounter ?? this.resetCounter,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'bikeId': bikeId,
        'title': title,
        'componentShortName': componentShortName,
        'workType': workType,
        'filterCategory': filterCategory,
        'notes': notes,
        'date': date.toIso8601String(),
        'dateLabel': dateLabel,
        'cost': cost,
        'resetCounter': resetCounter,
      };

  factory ServiceEntry.fromJson(Map<String, dynamic> json) {
    return ServiceEntry(
      id: (json['id'] as String?) ?? '',
      bikeId: (json['bikeId'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Service Entry',
      componentShortName: (json['componentShortName'] as String?) ?? 'Other',
      workType: (json['workType'] as String?) ?? 'Adjustment',
      filterCategory: (json['filterCategory'] as String?) ?? 'Maintenance',
      notes: (json['notes'] as String?) ?? '',
      date: DateTime.tryParse((json['date'] as String?) ?? '') ?? DateTime.now(),
      dateLabel: (json['dateLabel'] as String?) ?? 'Oct 12, 2026',
      cost: (json['cost'] as num?)?.toDouble() ?? 0.0,
      resetCounter: (json['resetCounter'] as bool?) ?? false,
    );
  }
}

/// Модель велопоїздки для щоденника поїздок
class TripModel {
  final String id;
  final String title;
  final String location;
  final DateTime date;
  final String dateTimeLabel;
  final String bikeName;
  final double distanceKm;
  final int durationMinutes;
  final double avgSpeedKmh;
  final double maxSpeedKmh;
  final int elevationGainM;
  final String notes;
  final Color accentColor;

  const TripModel({
    required this.id,
    required this.title,
    required this.location,
    required this.date,
    required this.dateTimeLabel,
    required this.bikeName,
    required this.distanceKm,
    required this.durationMinutes,
    required this.avgSpeedKmh,
    required this.maxSpeedKmh,
    required this.elevationGainM,
    required this.notes,
    required this.accentColor,
  });

  String get formattedDuration {
    final hours = durationMinutes ~/ 60;
    final mins = durationMinutes % 60;
    return '${hours}h ${mins.toString().padLeft(2, '0')}m';
  }

  TripModel copyWith({
    String? id,
    String? title,
    String? location,
    DateTime? date,
    String? dateTimeLabel,
    String? bikeName,
    double? distanceKm,
    int? durationMinutes,
    double? avgSpeedKmh,
    double? maxSpeedKmh,
    int? elevationGainM,
    String? notes,
    Color? accentColor,
  }) {
    return TripModel(
      id: id ?? this.id,
      title: title ?? this.title,
      location: location ?? this.location,
      date: date ?? this.date,
      dateTimeLabel: dateTimeLabel ?? this.dateTimeLabel,
      bikeName: bikeName ?? this.bikeName,
      distanceKm: distanceKm ?? this.distanceKm,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      avgSpeedKmh: avgSpeedKmh ?? this.avgSpeedKmh,
      maxSpeedKmh: maxSpeedKmh ?? this.maxSpeedKmh,
      elevationGainM: elevationGainM ?? this.elevationGainM,
      notes: notes ?? this.notes,
      accentColor: accentColor ?? this.accentColor,
    );
  }
}

/// Тип маркера на мапі
enum MapMarkerType {
  water,
  repair,
  trailhead,
  restStop,
  hazard,
  another,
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
  final String title;
  final MapMarkerType type;
  final double xFraction;
  final double yFraction;
  final double distanceKm;
  final String notes;

  const MapMarkerModel({
    required this.id,
    required this.title,
    required this.type,
    required this.xFraction,
    required this.yFraction,
    required this.distanceKm,
    this.notes = '',
  });

  String get chipLabel => '$title • ${distanceKm.toStringAsFixed(1)} km';

  MapMarkerModel copyWith({
    String? id,
    String? title,
    MapMarkerType? type,
    double? xFraction,
    double? yFraction,
    double? distanceKm,
    String? notes,
  }) {
    return MapMarkerModel(
      id: id ?? this.id,
      title: title ?? this.title,
      type: type ?? this.type,
      xFraction: xFraction ?? this.xFraction,
      yFraction: yFraction ?? this.yFraction,
      distanceKm: distanceKm ?? this.distanceKm,
      notes: notes ?? this.notes,
    );
  }
}
