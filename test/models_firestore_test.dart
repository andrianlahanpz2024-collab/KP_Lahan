import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lab_3/models/bike_diary_models.dart';

void main() {
  group('Firestore models serialization', () {
    test('UserProfileModel round-trips via toFirestore and fromMap', () {
      final created = DateTime(2026, 10, 1, 9, 30);
      final updated = DateTime(2026, 10, 12, 18, 15);
      final profile = UserProfileModel(
        userId: 'uid-123',
        displayName: 'Andrian',
        email: 'andrian@example.com',
        photoUrl: 'https://example.com/avatar.png',
        createdAt: created,
        updatedAt: updated,
        useMiles: true,
        gpsPrecision: GpsPrecision.balanced,
        localeCode: 'uk',
        maintenanceAlerts: false,
        emailNotifications: true,
      );

      final map = profile.toFirestore();
      expect(map['createdAt'], isA<Timestamp>());
      expect(map['updatedAt'], isA<Timestamp>());
      expect(map['gpsPrecision'], 'balanced');
      expect(map['localeCode'], 'uk');

      final restored = UserProfileModel.fromMap(map, id: 'uid-123');
      expect(restored.userId, 'uid-123');
      expect(restored.displayName, 'Andrian');
      expect(restored.email, 'andrian@example.com');
      expect(restored.photoUrl, 'https://example.com/avatar.png');
      expect(restored.createdAt, created);
      expect(restored.updatedAt, updated);
      expect(restored.useMiles, isTrue);
      expect(restored.gpsPrecision, GpsPrecision.balanced);
      expect(restored.localeCode, 'uk');
      expect(restored.maintenanceAlerts, isFalse);
      expect(restored.emailNotifications, isTrue);
    });

    test('BikeModel and BikeComponent round-trip via Firestore maps', () {
      final compDate = DateTime(2026, 10, 10);
      final component = BikeComponent(
        id: 'comp-chain',
        bikeId: 'bike-1',
        name: 'Drive Chain',
        shortName: 'Chain',
        icon: Icons.link_rounded,
        currentUsage: 250,
        limit: 1500,
        defaultLimit: 1500,
        unit: 'km',
        isTracked: true,
        isCustom: false,
        updatedAt: compDate,
      );

      final bike = BikeModel(
        id: 'bike-1',
        userId: 'uid-123',
        brand: 'Trek',
        model: 'Marlin 7',
        category: 'MTB',
        typeLabel: 'Hardtail MTB',
        year: 2024,
        colorName: 'Alpine Blue',
        weightKg: 13.8,
        initialMileageKm: 100,
        mileageKm: 2418,
        isActive: true,
        description: 'Trail hardtail',
        imageUrl: 'https://example.com/bike.jpg',
        components: [component],
      );

      final compMap = component.toFirestore();
      expect(compMap['status'], 'safe');
      expect(compMap['updatedAt'], isA<Timestamp>());

      final restoredComp = BikeComponent.fromMap(compMap, id: 'comp-chain');
      expect(restoredComp.bikeId, 'bike-1');
      expect(restoredComp.shortName, 'Chain');
      expect(restoredComp.updatedAt, compDate);

      final bikeMap = bike.toFirestore();
      expect(bikeMap.containsKey('components'), isFalse);

      final restoredBike = BikeModel.fromMap(
        bikeMap,
        id: 'bike-1',
        components: [restoredComp],
      );
      expect(restoredBike.userId, 'uid-123');
      expect(restoredBike.initialMileageKm, 100);
      expect(restoredBike.imageUrl, 'https://example.com/bike.jpg');
      expect(restoredBike.components.length, 1);
      expect(restoredBike.components.first.id, 'comp-chain');
    });

    test('ServiceEntry round-trips with Timestamp date', () {
      final serviceDate = DateTime(2026, 10, 12, 14, 0);
      final entry = ServiceEntry(
        id: 'srv-1',
        bikeId: 'bike-1',
        componentId: 'comp-chain',
        title: 'Drive Chain Lube',
        componentShortName: 'Chain',
        workType: 'Cleaning & Lube',
        filterCategory: 'Lube',
        notes: 'Applied wet lube',
        date: serviceDate,
        dateLabel: 'Oct 12, 2026',
        mileageAtServiceKm: 2418,
        cost: 12.5,
        resetCounter: true,
      );

      final map = entry.toFirestore();
      expect(map['date'], isA<Timestamp>());

      final restored = ServiceEntry.fromMap(map, id: 'srv-1');
      expect(restored.componentId, 'comp-chain');
      expect(restored.mileageAtServiceKm, 2418);
      expect(restored.date, serviceDate);
      expect(restored.resetCounter, isTrue);
    });

    test('TripModel round-trips with routePoints and mediaUrls', () {
      final start = DateTime(2026, 9, 29, 7, 12);
      final end = DateTime(2026, 9, 29, 8, 40);
      final added = DateTime(2026, 9, 29, 8, 42);
      final trip = TripModel(
        id: 'trip-1',
        userId: 'uid-123',
        bikeId: 'bike-1',
        title: 'Sunrise Loop',
        location: 'Lviv Park',
        date: start,
        startedAt: start,
        endedAt: end,
        createdAt: added,
        dateTimeLabel: 'Sep 29 · 7:12 AM',
        bikeName: 'Trek Marlin 7',
        distanceKm: 32.6,
        durationMinutes: 88,
        avgSpeedKmh: 22.3,
        maxSpeedKmh: 41.8,
        elevationGainM: 384,
        routePoints: [
          RoutePoint(lat: 49.8397, lng: 24.0297, alt: 280, timestamp: start),
          RoutePoint(lat: 49.8420, lng: 24.0310, alt: 295, timestamp: end),
        ],
        notes: 'Great morning ride',
        mediaUrls: const ['https://example.com/photo1.jpg'],
        accentColor: const Color(0xFF39D353),
      );

      final map = trip.toFirestore();
      expect(map['startedAt'], isA<Timestamp>());
      expect(map['endedAt'], isA<Timestamp>());
      expect(map['createdAt'], isA<Timestamp>());

      final restored = TripModel.fromMap(map, id: 'trip-1');
      expect(restored.userId, 'uid-123');
      expect(restored.bikeId, 'bike-1');
      expect(restored.startedAt, start);
      expect(restored.endedAt, end);
      expect(restored.createdAt, added);
      expect(restored.routePoints.length, 2);
      expect(restored.routePoints.first.lat, 49.8397);
      expect(restored.mediaUrls, ['https://example.com/photo1.jpg']);
      expect(restored.accentColor.toARGB32(), const Color(0xFF39D353).toARGB32());
    });

    test('MapMarkerModel round-trips with visibility and coordinates', () {
      final created = DateTime(2026, 10, 5, 11, 0);
      final marker = MapMarkerModel(
        id: 'marker-1',
        userId: 'uid-123',
        title: 'Water Fountain',
        type: MapMarkerType.water,
        latitude: 49.841,
        longitude: 24.032,
        xFraction: 0.35,
        yFraction: 0.42,
        distanceKm: 1.5,
        notes: 'Clean spring water',
        photoUrl: 'https://example.com/water.jpg',
        visibility: MarkerVisibility.private,
        createdAt: created,
      );

      final map = marker.toFirestore();
      expect(map['type'], 'water');
      expect(map['visibility'], 'private');
      expect(map['createdAt'], isA<Timestamp>());

      final restored = MapMarkerModel.fromMap(map, id: 'marker-1');
      expect(restored.userId, 'uid-123');
      expect(restored.type, MapMarkerType.water);
      expect(restored.visibility, MarkerVisibility.private);
      expect(restored.isPublic, isFalse);
      expect(restored.latitude, 49.841);
      expect(restored.photoUrl, 'https://example.com/water.jpg');
    });

    test('AppNotificationModel round-trips via Firestore map', () {
      final created = DateTime(2026, 10, 12, 8, 0);
      final notification = AppNotificationModel(
        id: 'notif-1',
        userId: 'uid-123',
        bikeId: 'bike-1',
        componentId: 'comp-chain',
        type: 'wear_critical',
        title: 'Chain Alert',
        message: 'Chain exceeded 90% wear limit',
        createdAt: created,
        isRead: true,
        emailSent: false,
      );

      final map = notification.toFirestore();
      final restored = AppNotificationModel.fromMap(map, id: 'notif-1');
      expect(restored.id, 'notif-1');
      expect(restored.bikeId, 'bike-1');
      expect(restored.componentId, 'comp-chain');
      expect(restored.isRead, isTrue);
      expect(restored.emailSent, isFalse);
      expect(restored.createdAt, created);
    });
  });
}
