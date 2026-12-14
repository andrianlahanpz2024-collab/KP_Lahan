import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lab_3/models/bike_diary_models.dart';
import 'package:lab_3/providers/auth_provider.dart';
import 'package:lab_3/providers/bike_diary_provider.dart';
import 'package:lab_3/providers/garage_provider.dart';
import 'package:lab_3/providers/media_storage_provider.dart';
import 'package:lab_3/providers/profile_provider.dart';
import 'package:lab_3/repositories/bike_diary_store.dart';
import 'package:lab_3/repositories/bikes_repository.dart';
import 'package:lab_3/repositories/notifications_repository.dart';
import 'package:lab_3/screens/garage/garage_screen.dart';
import 'package:lab_3/screens/garage/notifications_screen.dart';
import 'package:lab_3/screens/settings/settings_screen.dart';
import 'package:lab_3/services/local_storage_service.dart';
import 'package:lab_3/services/wear_alert_service.dart';

class _RecordingPushCall {
  final int id;
  final String title;
  final String body;
  final WearNotificationPayload payload;
  final bool isCritical;

  const _RecordingPushCall({
    required this.id,
    required this.title,
    required this.body,
    required this.payload,
    required this.isCritical,
  });
}

class _RecordingPushDispatcher implements LocalPushDispatcher {
  final List<_RecordingPushCall> calls = [];

  @override
  Future<void> initialize({
    required void Function(WearNotificationPayload payload) onTap,
  }) async {}

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> showWearAlert({
    required int id,
    required String title,
    required String body,
    required WearNotificationPayload payload,
    bool isCritical = false,
  }) async {
    calls.add(
      _RecordingPushCall(
        id: id,
        title: title,
        body: body,
        payload: payload,
        isCritical: isCritical,
      ),
    );
  }
}

class _RecordingEmailSender implements WearEmailSender {
  final List<WearEmailTemplate> sentTemplates = [];
  bool shouldSucceed = true;

  @override
  Future<EmailDeliveryResult> sendCriticalWearEmail(
    WearEmailTemplate template,
  ) async {
    sentTemplates.add(template);
    if (shouldSucceed) {
      return const EmailDeliveryResult(
        sent: true,
        status: EmailDeliveryStatus.sent,
        details: 'Mock email delivered',
      );
    }
    return const EmailDeliveryResult(
      sent: false,
      status: EmailDeliveryStatus.failed,
      details: 'Mock SMTP failure',
    );
  }
}

class _InMemoryNotificationsRepository implements NotificationsRepository {
  final List<AppNotificationModel> items = [];

  @override
  Future<AppNotificationModel> addNotification(
    String userId,
    AppNotificationModel notification,
  ) async {
    items.removeWhere((n) => n.id == notification.id);
    items.insert(0, notification);
    return notification;
  }

  @override
  Future<void> deleteNotification(String userId, String notificationId) async {
    items.removeWhere((n) => n.id == notificationId);
  }

  @override
  Future<List<AppNotificationModel>> getNotifications(String userId) async =>
      List.unmodifiable(items);

  @override
  Future<void> markAsRead(
    String userId,
    String notificationId, {
    bool isRead = true,
  }) async {
    final idx = items.indexWhere((n) => n.id == notificationId);
    if (idx != -1) {
      items[idx] = items[idx].copyWith(isRead: isRead);
    }
  }

  @override
  Stream<List<AppNotificationModel>> watchNotifications(String userId) =>
      Stream.value(List.unmodifiable(items));
}

class _SingleBikeRepository implements BikesRepository {
  BikeModel bike;

  _SingleBikeRepository(this.bike);

  @override
  Future<BikeModel> addBike(String userId, BikeModel bike) async {
    this.bike = bike;
    return bike;
  }

  @override
  Future<void> deleteBike(String userId, String bikeId) async {}

  @override
  Future<void> deleteComponent(
    String userId,
    String bikeId,
    String componentId,
  ) async {}

  @override
  Future<List<BikeModel>> getBikes(String userId) async => [bike];

  @override
  Future<List<BikeComponent>> getComponents(String userId, String bikeId) async =>
      bike.components;

  @override
  Future<void> saveComponents(
    String userId,
    String bikeId,
    List<BikeComponent> components,
  ) async {
    bike = bike.copyWith(components: components);
  }

  @override
  Future<void> setActiveBike(String userId, String activeBikeId) async {}

  @override
  Future<void> updateBike(String userId, BikeModel bike) async {
    this.bike = bike;
  }

  @override
  Future<void> updateComponent(
    String userId,
    String bikeId,
    BikeComponent component,
  ) async {}

  @override
  Stream<List<BikeModel>> watchBikes(String userId) => Stream.value([bike]);

  @override
  Stream<List<BikeComponent>> watchComponents(String userId, String bikeId) =>
      Stream.value(bike.components);
}

Widget _wrapTestApp(
  Widget child, {
  GarageProvider? garageProvider,
  ProfileProvider? profileProvider,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider()),
      profileProvider != null
          ? ChangeNotifierProvider<ProfileProvider>.value(
              value: profileProvider,
            )
          : ChangeNotifierProvider<ProfileProvider>(
              create: (_) => ProfileProvider(),
            ),
      garageProvider != null
          ? ChangeNotifierProvider<GarageProvider>.value(value: garageProvider)
          : ChangeNotifierProvider<GarageProvider>(
              create: (_) => GarageProvider(),
            ),
      ChangeNotifierProvider<BikeDiaryProvider>(
        create: (_) => BikeDiaryProvider(),
      ),
      ChangeNotifierProvider<MediaStorageProvider>(
        create: (_) => MediaStorageProvider(),
      ),
    ],
    child: MaterialApp(home: child),
  );
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocalStorageService.instance.init();
    BikeDiaryStore.instance.resetToInitialData();
  });

  group('FR-21 & FR-22 Services & Serialization', () {
    test('WearNotificationPayload encodes and decodes safely', () {
      const payload = WearNotificationPayload(
        bikeId: 'bike-1',
        componentId: 'comp-chain',
        notificationId: 'notif-1',
      );
      final encoded = payload.encode();
      final decoded = WearNotificationPayload.decode(encoded);
      expect(decoded, isNotNull);
      expect(decoded!.bikeId, 'bike-1');
      expect(decoded.componentId, 'comp-chain');
      expect(decoded.notificationId, 'notif-1');
      expect(WearNotificationPayload.decode('not json'), isNull);
      expect(WearNotificationPayload.decode('{"bikeId":""}'), isNull);
    });

    test('WearEmailTemplateBuilder builds localized reports with advice', () {
      const bike = BikeModel(
        id: 'bike-1',
        brand: 'Trek',
        model: 'Marlin 7',
        category: 'MTB',
        typeLabel: 'Hardtail MTB',
        year: 2024,
        colorName: 'Blue',
        weightKg: 13.5,
        mileageKm: 2500,
        isActive: true,
        description: 'Trail bike',
        components: [
          BikeComponent(
            id: 'comp-cassette',
            bikeId: 'bike-1',
            name: 'Cassette (Rear Cogs)',
            shortName: 'Cassette',
            icon: Icons.settings_outlined,
            currentUsage: 3800,
            limit: 4000,
            defaultLimit: 4000,
          ),
        ],
      );

      final enTemplate = WearEmailTemplateBuilder.build(
        recipientEmail: 'rider@example.com',
        displayName: 'Alex',
        bike: bike,
        criticalComponents: bike.components,
        unitSystem: MeasurementUnitSystem.metricKm,
        isUk: false,
      );
      expect(enTemplate.recipientEmail, 'rider@example.com');
      expect(enTemplate.subject, contains('Trek Marlin 7'));
      expect(enTemplate.plainText, contains('2500 km'));
      expect(enTemplate.plainText, contains('Cassette (Rear Cogs): 5% remaining'));
      expect(enTemplate.plainText, contains('shark-finning'));

      final ukTemplate = WearEmailTemplateBuilder.build(
        recipientEmail: 'rider@example.com',
        displayName: 'Андріан',
        bike: bike,
        criticalComponents: bike.components,
        unitSystem: MeasurementUnitSystem.metricMeters,
        isUk: true,
      );
      expect(ukTemplate.subject, contains('критичний знос'));
      expect(ukTemplate.plainText, contains('2500000 m'));
      expect(ukTemplate.plainText, contains('Порада'));
    });

    test('AppNotificationModel caches and restores via LocalStorageService JSON', () async {
      final notif = AppNotificationModel(
        id: 'n-cache-1',
        userId: 'uid-1',
        bikeId: 'bike-1',
        componentId: 'comp-1',
        type: 'wear_critical',
        title: 'Critical Wear Alert: Chain',
        message: 'Chain exceeded threshold',
        createdAt: DateTime(2026, 12, 13, 10, 0),
        isRead: false,
        emailSent: true,
      );
      await LocalStorageService.instance.saveNotifications([notif]);
      final restored = await LocalStorageService.instance.loadNotifications();
      expect(restored.length, 1);
      expect(restored.first.id, 'n-cache-1');
      expect(restored.first.emailSent, isTrue);
      expect(restored.first.createdAt, DateTime(2026, 12, 13, 10, 0));
    });
  });

  group('FR-21 & FR-22 Wear Monitoring in GarageProvider', () {
    test('triggers warning push, deduplicates, escalates to critical email, and resets after service', () async {
      const initialBike = BikeModel(
        id: 'bike-test',
        userId: 'uid-42',
        brand: 'Trek',
        model: 'X-Caliber',
        category: 'MTB',
        typeLabel: 'Hardtail MTB',
        year: 2025,
        colorName: 'Green',
        weightKg: 12.2,
        mileageKm: 1000,
        isActive: true,
        description: 'XC bike',
        components: [
          BikeComponent(
            id: 'comp-chain',
            bikeId: 'bike-test',
            name: 'Drive Chain',
            shortName: 'Chain',
            icon: Icons.link_rounded,
            currentUsage: 1000, // 33% remaining -> safe
            limit: 1500,
            defaultLimit: 1500,
          ),
        ],
      );

      final bikesRepo = _SingleBikeRepository(initialBike);
      final notificationsRepo = _InMemoryNotificationsRepository();
      final pushDispatcher = _RecordingPushDispatcher();
      final emailSender = _RecordingEmailSender();

      final provider = GarageProvider(
        bikesRepository: bikesRepo,
        notificationsRepository: notificationsRepo,
        localPushDispatcher: pushDispatcher,
        wearEmailSender: emailSender,
        userId: 'uid-42',
        enableRealtimeSync: false,
      );
      provider.syncNotificationSettings(
        maintenanceAlerts: true,
        emailNotifications: true,
        recipientEmail: 'andrian@example.com',
        riderName: 'Andrian',
      );

      await provider.loadGarageData();
      expect(pushDispatcher.calls, isEmpty);
      expect(emailSender.sentTemplates, isEmpty);

      // 1. +200 km -> 1200 / 1500 (20% remaining -> WARNING)
      await provider.applyTripDistance(
        bikeId: 'bike-test',
        distanceDeltaKm: 200,
      );
      expect(pushDispatcher.calls.length, 1);
      expect(pushDispatcher.calls.first.isCritical, isFalse);
      expect(pushDispatcher.calls.first.payload.bikeId, 'bike-test');
      expect(pushDispatcher.calls.first.payload.componentId, 'comp-chain');
      expect(emailSender.sentTemplates, isEmpty);
      expect(notificationsRepo.items.length, 1);
      expect(notificationsRepo.items.first.type, 'wear_warning');

      // 2. +50 km -> 1250 / 1500 (17% -> STILL WARNING, no spam)
      await provider.applyTripDistance(
        bikeId: 'bike-test',
        distanceDeltaKm: 50,
      );
      expect(pushDispatcher.calls.length, 1);
      expect(emailSender.sentTemplates, isEmpty);

      // 3. +200 km -> 1450 / 1500 (3% -> CRITICAL -> push + email + Firestore log)
      await provider.applyTripDistance(
        bikeId: 'bike-test',
        distanceDeltaKm: 200,
      );
      expect(pushDispatcher.calls.length, 2);
      expect(pushDispatcher.calls.last.isCritical, isTrue);
      expect(emailSender.sentTemplates.length, 1);
      expect(emailSender.sentTemplates.first.recipientEmail, 'andrian@example.com');
      expect(emailSender.sentTemplates.first.plainText, contains('Drive Chain'));
      expect(notificationsRepo.items.first.type, 'wear_critical');
      expect(notificationsRepo.items.first.emailSent, isTrue);

      // 4. Reset wear counter via service log -> resolves alert state
      await provider.addServiceLog(
        bikeId: 'bike-test',
        componentShortName: 'Chain',
        workType: 'Part Replacement',
        cost: 35,
        notes: 'New chain',
        resetWearCounter: true,
      );
      expect(provider.activeWearBannerNotification, isNull);
      expect(provider.unreadNotificationsCount, 0);

      // 5. After reset, crossing threshold again fires fresh alert
      await provider.applyTripDistance(
        bikeId: 'bike-test',
        distanceDeltaKm: 1400,
      );
      expect(pushDispatcher.calls.length, 3);
      expect(emailSender.sentTemplates.length, 2);
    });

    test('respects disabled maintenanceAlerts and still logs failed email status', () async {
      const bike = BikeModel(
        id: 'bike-email-only',
        userId: 'uid-42',
        brand: 'Canyon',
        model: 'Grail',
        category: 'Gravel',
        typeLabel: 'Gravel',
        year: 2025,
        colorName: 'Sand',
        weightKg: 9.4,
        mileageKm: 1450,
        isActive: true,
        description: 'Gravel bike',
        components: [
          BikeComponent(
            id: 'comp-pads',
            bikeId: 'bike-email-only',
            name: 'Brake Pads',
            shortName: 'Brake Pads',
            icon: Icons.album_outlined,
            currentUsage: 1450,
            limit: 1500,
            defaultLimit: 1500,
          ),
        ],
      );

      final bikesRepo = _SingleBikeRepository(bike);
      final notificationsRepo = _InMemoryNotificationsRepository();
      final pushDispatcher = _RecordingPushDispatcher();
      final emailSender = _RecordingEmailSender()..shouldSucceed = false;

      final provider = GarageProvider(
        bikesRepository: bikesRepo,
        notificationsRepository: notificationsRepo,
        localPushDispatcher: pushDispatcher,
        wearEmailSender: emailSender,
        userId: 'uid-42',
        enableRealtimeSync: false,
      );
      provider.syncNotificationSettings(
        maintenanceAlerts: false, // push off
        emailNotifications: true, // email on
        recipientEmail: 'andrian@example.com',
      );

      await provider.loadGarageData();
      expect(pushDispatcher.calls, isEmpty);
      expect(emailSender.sentTemplates.length, 1);
      expect(notificationsRepo.items.length, 1);
      expect(notificationsRepo.items.first.emailSent, isFalse);
      expect(notificationsRepo.items.first.message, contains('Mock SMTP failure'));
    });
  });

  group('FR-21 & FR-22 Widget UI', () {
    testWidgets(
      'GarageScreen shows Critical Wear Alert banner and View Component opens BikeHealthScreen directly onto component sheet',
      (WidgetTester tester) async {
        final notificationsRepo = _InMemoryNotificationsRepository();
        final pushDispatcher = _RecordingPushDispatcher();
        final emailSender = _RecordingEmailSender();

        final garageProvider = GarageProvider(
          notificationsRepository: notificationsRepo,
          localPushDispatcher: pushDispatcher,
          wearEmailSender: emailSender,
          userId: 'uid-ui',
          enableRealtimeSync: false,
        );
        garageProvider.syncNotificationSettings(
          maintenanceAlerts: true,
          emailNotifications: true,
          recipientEmail: 'rider@example.com',
        );
        await garageProvider.loadGarageData();

        await tester.pumpWidget(
          _wrapTestApp(
            const GarageScreen(),
            garageProvider: garageProvider,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Critical Wear Alert: Cassette'), findsOneWidget);
        expect(find.text('View Component'), findsOneWidget);

        await tester.tap(find.text('View Component'));
        await tester.pumpAndSettle();

        // Navigates to BikeHealthScreen AND opens the Cassette limit card automatically
        expect(find.text('Component Service Limit'), findsOneWidget);
        expect(find.text('Cassette (Rear Cogs)'), findsWidgets);
      },
    );

    testWidgets(
      'NotificationsScreen displays log, email status, and email template preview from SettingsScreen',
      (WidgetTester tester) async {
        final notificationsRepo = _InMemoryNotificationsRepository();
        final emailSender = _RecordingEmailSender();
        final profileProvider = ProfileProvider();
        await profileProvider.setMaintenanceAlerts(true);
        await profileProvider.setEmailNotifications(true);

        final garageProvider = GarageProvider(
          notificationsRepository: notificationsRepo,
          localPushDispatcher: const NoopLocalPushDispatcher(),
          wearEmailSender: emailSender,
          userId: 'uid-ui',
          enableRealtimeSync: false,
        );
        garageProvider.syncNotificationSettings(
          maintenanceAlerts: true,
          emailNotifications: true,
          recipientEmail: 'rider@example.com',
          riderName: 'Alex Morgan',
        );
        await garageProvider.loadGarageData();

        await tester.pumpWidget(
          _wrapTestApp(
            const SettingsScreen(),
            garageProvider: garageProvider,
            profileProvider: profileProvider,
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Wear alerts & log'));
        await tester.tap(find.text('Wear alerts & log'));
        await tester.pumpAndSettle();

        expect(find.byType(NotificationsScreen), findsOneWidget);
        expect(find.text('Wear Alerts & Log'), findsOneWidget);
        expect(find.text('Email sent'), findsWidgets);

        await tester.ensureVisible(find.text('Email preview').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Email preview').first);
        await tester.pumpAndSettle();

        expect(find.text('Critical Wear Email Report'), findsOneWidget);
        expect(find.textContaining('rider@example.com'), findsOneWidget);
      },
    );

    testWidgets(
      'NotificationsScreen renders critical alert footer actions without overflow on narrow screens',
      (WidgetTester tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(320, 740);

        final notificationsRepo = _InMemoryNotificationsRepository();
        final emailSender = _RecordingEmailSender()..shouldSucceed = false;
        final profileProvider = ProfileProvider();
        await profileProvider.setMaintenanceAlerts(true);
        await profileProvider.setEmailNotifications(true);

        final garageProvider = GarageProvider(
          notificationsRepository: notificationsRepo,
          localPushDispatcher: const NoopLocalPushDispatcher(),
          wearEmailSender: emailSender,
          userId: 'uid-narrow',
          enableRealtimeSync: false,
        );
        garageProvider.syncNotificationSettings(
          maintenanceAlerts: true,
          emailNotifications: true,
          recipientEmail: 'rider@example.com',
          riderName: 'Alex Morgan',
        );
        await garageProvider.loadGarageData();

        await tester.pumpWidget(
          _wrapTestApp(
            const NotificationsScreen(),
            garageProvider: garageProvider,
            profileProvider: profileProvider,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Email not sent'), findsWidgets);
        expect(find.text('Email preview'), findsWidgets);
        expect(find.text('View Component'), findsWidgets);

        await profileProvider.setLocaleCode('uk');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Прочитати'), findsOneWidget);
        expect(find.text('Текст листа'), findsWidgets);
        expect(find.text('До деталі'), findsWidgets);
      },
    );
  });
}
