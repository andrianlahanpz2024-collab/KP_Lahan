import 'package:cloud_firestore/cloud_firestore.dart';
import '../repositories/firestore_collections.dart';

/// Система одиниць вимірювання дистанції, швидкості, ваги та висоти
enum MeasurementUnitSystem {
  metricKm,
  metricMeters,
  imperial;

  String get storageKey => switch (this) {
        MeasurementUnitSystem.metricKm => 'metric_km',
        MeasurementUnitSystem.metricMeters => 'metric_meters',
        MeasurementUnitSystem.imperial => 'imperial',
      };

  static MeasurementUnitSystem fromStorageKey(
    String? raw, {
    bool legacyUseMiles = false,
  }) {
    return switch (raw) {
      'metric_meters' => MeasurementUnitSystem.metricMeters,
      'imperial' => MeasurementUnitSystem.imperial,
      'metric_km' => MeasurementUnitSystem.metricKm,
      _ => legacyUseMiles
          ? MeasurementUnitSystem.imperial
          : MeasurementUnitSystem.metricKm,
    };
  }
}

/// Режим точності GPS-трекінгу
enum GpsPrecision {
  highAccuracy,
  balanced,
  batterySaver;

  String get storageKey => switch (this) {
        GpsPrecision.highAccuracy => 'high_accuracy',
        GpsPrecision.balanced => 'balanced',
        GpsPrecision.batterySaver => 'battery_saver',
      };

  static GpsPrecision fromStorageKey(String? raw) {
    return switch (raw) {
      'balanced' => GpsPrecision.balanced,
      'battery_saver' => GpsPrecision.batterySaver,
      _ => GpsPrecision.highAccuracy,
    };
  }
}

/// Модель профілю та системних налаштувань користувача для колекції `users/{userId}`
class UserProfileModel {
  final String userId;
  final String displayName;
  final String email;
  final String? photoUrl;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool useMiles;
  final MeasurementUnitSystem unitSystem;
  final GpsPrecision gpsPrecision;
  final String localeCode;
  final bool maintenanceAlerts;
  final bool emailNotifications;

  const UserProfileModel({
    required this.userId,
    required this.displayName,
    required this.email,
    this.photoUrl,
    required this.createdAt,
    required this.updatedAt,
    this.useMiles = false,
    MeasurementUnitSystem? unitSystem,
    this.gpsPrecision = GpsPrecision.highAccuracy,
    this.localeCode = 'en',
    this.maintenanceAlerts = true,
    this.emailNotifications = false,
  }) : unitSystem = unitSystem ??
            (useMiles
                ? MeasurementUnitSystem.imperial
                : MeasurementUnitSystem.metricKm);

  UserProfileModel copyWith({
    String? userId,
    String? displayName,
    String? email,
    String? photoUrl,
    bool clearPhotoUrl = false,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? useMiles,
    MeasurementUnitSystem? unitSystem,
    GpsPrecision? gpsPrecision,
    String? localeCode,
    bool? maintenanceAlerts,
    bool? emailNotifications,
  }) {
    final resolvedUnit = unitSystem ??
        (useMiles != null
            ? (useMiles
                ? MeasurementUnitSystem.imperial
                : MeasurementUnitSystem.metricKm)
            : this.unitSystem);
    return UserProfileModel(
      userId: userId ?? this.userId,
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      photoUrl: clearPhotoUrl ? null : (photoUrl ?? this.photoUrl),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      useMiles: resolvedUnit == MeasurementUnitSystem.imperial,
      unitSystem: resolvedUnit,
      gpsPrecision: gpsPrecision ?? this.gpsPrecision,
      localeCode: localeCode ?? this.localeCode,
      maintenanceAlerts: maintenanceAlerts ?? this.maintenanceAlerts,
      emailNotifications: emailNotifications ?? this.emailNotifications,
    );
  }

  Map<String, dynamic> toFirestore() => {
        'userId': userId,
        'displayName': displayName,
        'email': email,
        'photoUrl': photoUrl,
        'createdAt': Timestamp.fromDate(createdAt),
        'updatedAt': Timestamp.fromDate(updatedAt),
        'useMiles': unitSystem == MeasurementUnitSystem.imperial,
        'unitSystem': unitSystem.storageKey,
        'gpsPrecision': gpsPrecision.storageKey,
        'localeCode': localeCode,
        'maintenanceAlerts': maintenanceAlerts,
        'emailNotifications': emailNotifications,
      };

  factory UserProfileModel.fromMap(
    Map<String, dynamic> map, {
    String? id,
  }) {
    final now = DateTime.now();
    final rawLocale = map['localeCode'] as String?;
    final legacyUseMiles = (map['useMiles'] as bool?) ?? false;
    final unitSystem = MeasurementUnitSystem.fromStorageKey(
      map['unitSystem'] as String?,
      legacyUseMiles: legacyUseMiles,
    );
    return UserProfileModel(
      userId: (map['userId'] as String?) ?? id ?? '',
      displayName: (map['displayName'] as String?) ?? 'Rider',
      email: (map['email'] as String?) ?? '',
      photoUrl: map['photoUrl'] as String?,
      createdAt: FirestoreCollections.parseDate(map['createdAt'], fallback: now),
      updatedAt: FirestoreCollections.parseDate(map['updatedAt'], fallback: now),
      useMiles: unitSystem == MeasurementUnitSystem.imperial,
      unitSystem: unitSystem,
      gpsPrecision: GpsPrecision.fromStorageKey(map['gpsPrecision'] as String?),
      localeCode: rawLocale == 'uk' ? 'uk' : 'en',
      maintenanceAlerts: (map['maintenanceAlerts'] as bool?) ?? true,
      emailNotifications: (map['emailNotifications'] as bool?) ?? false,
    );
  }

  factory UserProfileModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return UserProfileModel.fromMap(doc.data() ?? const {}, id: doc.id);
  }
}
