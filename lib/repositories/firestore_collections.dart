import 'package:cloud_firestore/cloud_firestore.dart';

/// Константи назв колекцій та підколекцій Cloud Firestore і спільні хелпери дат
class FirestoreCollections {
  FirestoreCollections._();

  static const String users = 'users';
  static const String bikes = 'bikes';
  static const String components = 'components';
  static const String trips = 'trips';
  static const String serviceEntries = 'serviceEntries';
  static const String notifications = 'notifications';
  static const String markers = 'markers';

  static DateTime parseDate(dynamic value, {DateTime? fallback}) {
    return parseNullableDate(value) ?? fallback ?? DateTime.now();
  }

  static DateTime? parseNullableDate(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return null;
  }
}
