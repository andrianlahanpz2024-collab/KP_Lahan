import 'package:flutter/widgets.dart';
import '../models/bike_diary_models.dart';
import '../providers/profile_provider.dart';
import '../repositories/bike_diary_store.dart';

/// Зручний доступ до локалізації (`en` / `uk`) через `BuildContext`.
extension AppLocalizationsContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
  AppLocalizations get l10nRead => AppLocalizations.read(this);
}

/// Локалізація інтерфейсу застосунку для англійської (`en`) та української (`uk`) мов.
class AppLocalizations {
  final String languageCode;

  const AppLocalizations(this.languageCode);

  bool get isUk => languageCode == 'uk';

  static AppLocalizations of(BuildContext context) {
    final profile = context.maybeWatchProfile();
    final code = profile?.localeCode ??
        Localizations.maybeLocaleOf(context)?.languageCode ??
        'en';
    return AppLocalizations(code == 'uk' ? 'uk' : 'en');
  }

  static AppLocalizations read(BuildContext context) {
    final profile = context.maybeReadProfile();
    final code = profile?.localeCode ??
        Localizations.maybeLocaleOf(context)?.languageCode ??
        'en';
    return AppLocalizations(code == 'uk' ? 'uk' : 'en');
  }

  String tr(String en, String uk) => isUk ? uk : en;

  String get languageDisplayName => isUk ? 'Українська' : 'English';

  String get save => tr('Save', 'Зберегти');
  String get saveChanges => tr('Save Changes', 'Зберегти зміни');
  String get withoutBike => tr('Without bike', 'Без велосипеда');

  String bikeDisplayLabel(String bikeName) =>
      BikeDiaryStore.isNoBikeName(bikeName) ? withoutBike : bikeName;
  String get cancel => tr('Cancel', 'Скасувати');
  String get delete => tr('Delete', 'Видалити');
  String get edit => tr('Edit', 'Змінити');
  String get retry => tr('Retry', 'Повторити');
  String get add => tr('Add', 'Додати');
  String get other => tr('Other', 'Інше');

  String get navGarage => tr('Garage', 'Гараж');
  String get navMap => tr('Map', 'Мапа');
  String get navDiary => tr('Diary', 'Щоденник');
  String get navSettings => tr('Settings', 'Налаштування');

  String gpsPrecisionTitle(GpsPrecision precision) => switch (precision) {
        GpsPrecision.highAccuracy => tr('High accuracy', 'Висока точність'),
        GpsPrecision.balanced => tr('Balanced', 'Збалансований'),
        GpsPrecision.batterySaver => tr('Battery saver', 'Економія заряду'),
      };

  String gpsPrecisionSubtitle(GpsPrecision precision) => switch (precision) {
        GpsPrecision.highAccuracy => tr(
            'Best GPS accuracy (~2m filter, 2s interval)',
            'Найвища точність (~2 м фільтр, кожні 2 с)',
          ),
        GpsPrecision.balanced => tr(
            'Moderate accuracy and battery (~10m, 5s interval)',
            'Баланс точності й батареї (~10 м, кожні 5 с)',
          ),
        GpsPrecision.batterySaver => tr(
            'Low power usage (~30m filter, 15s interval)',
            'Мінімальна витрата заряду (~30 м, кожні 15 с)',
          ),
      };

  String bikeCategoryLabel(String category) => switch (category) {
        'All' => tr('All', 'Усі'),
        'MTB' => tr('MTB', 'МТБ'),
        'Road' => tr('Road', 'Шосе'),
        'Gravel' => tr('Gravel', 'Гравій'),
        'City' => tr('City', 'Місто'),
        _ => category,
      };

  String componentFilterLabel(ComponentStatusFilter filter) => switch (filter) {
        ComponentStatusFilter.all => tr('All', 'Усі'),
        ComponentStatusFilter.safe => tr('Safe', 'В нормі'),
        ComponentStatusFilter.warning => tr('Warning', 'Увага'),
        ComponentStatusFilter.critical => tr('Critical', 'Критично'),
      };

  String serviceCategoryLabel(String category) => switch (category) {
        'All' => tr('All', 'Усі'),
        'Lube' => tr('Lube', 'Змащення'),
        'Maintenance' => tr('Maintenance', 'Обслуговування'),
        'Replacements' => tr('Replacements', 'Заміни'),
        _ => category,
      };

  String workTypeLabel(String type) => switch (type) {
        'Cleaning & Lube' => tr('Cleaning & Lube', 'Очищення й змащення'),
        'Adjustment' => tr('Adjustment', 'Налаштування'),
        'Part Replacement' => tr('Part Replacement', 'Заміна деталі'),
        'Complete Overhaul' => tr('Complete Overhaul', 'Повне ТО'),
        'Other' => tr('Other', 'Інше'),
        _ => type,
      };

  String bikeStatusLabel(bool needsAttention) => needsAttention
      ? tr('NEEDS ATTENTION', 'ПОТРЕБУЄ УВАГИ')
      : tr('READY TO RIDE', 'ГОТОВИЙ ДО ПОЇЗДКИ');

  String componentStatusLabel(String rawStatus) => switch (rawStatus.toUpperCase()) {
        'CRITICAL' => tr('CRITICAL', 'КРИТИЧНО'),
        'WARNING' => tr('WARNING', 'УВАГА'),
        _ => tr('GOOD', 'ДОБРЕ'),
      };

  String markerTypeLabel(MapMarkerType type) => switch (type) {
        MapMarkerType.water => tr('Water Station', 'Пункт води'),
        MapMarkerType.repair => tr('Repair Shop', 'Веломайстерня'),
        MapMarkerType.trailhead => tr('Trailhead', 'Початок трейлу'),
        MapMarkerType.restStop => tr('Rest Stop', 'Місце відпочинку'),
        MapMarkerType.hazard => tr('Caution / Hazard', 'Обережно / Небезпека'),
        MapMarkerType.another => tr('Another', 'Інше'),
      };

  String markerVisibilityLabel(MarkerVisibility visibility) =>
      switch (visibility) {
        MarkerVisibility.public => tr('Public', 'Публічний'),
        MarkerVisibility.private => tr('Private', 'Приватний'),
      };

  String bikesCountLabel(int count) {
    if (!isUk) {
      return count == 1 ? '1 bike' : '$count bikes';
    }
    final mod10 = count % 10;
    final mod100 = count % 100;
    if (mod10 == 1 && mod100 != 11) return '$count велосипед';
    if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) {
      return '$count велосипеди';
    }
    return '$count велосипедів';
  }

  String ridesCountLabel(int count) {
    if (!isUk) {
      return count == 1 ? '1 ride' : '$count rides';
    }
    final mod10 = count % 10;
    final mod100 = count % 100;
    if (mod10 == 1 && mod100 != 11) return '$count поїздка';
    if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) {
      return '$count поїздки';
    }
    return '$count поїздок';
  }

  String formatDateTime(DateTime dateTime) =>
      TripModel.formatAddedDateTime(dateTime, isUk: isUk);

  String tripDateTimeLabel(TripModel trip) {
    final addedAt = trip.resolvedAddedAt;
    if (addedAt != null) {
      return formatDateTime(addedAt);
    }
    return trip.dateTimeLabel;
  }
}
