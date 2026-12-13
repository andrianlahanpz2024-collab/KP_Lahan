import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../screens/diary/ride_diary_screen.dart';
import '../../screens/garage/garage_screen.dart';
import '../../screens/home/home_screen.dart';
import '../../screens/settings/settings_screen.dart';

/// Спільна нижня панель навігації застосунку
class AppBottomNav extends StatelessWidget {
  final int currentIndex;

  const AppBottomNav({
    super.key,
    required this.currentIndex,
  });

  static const _items = <_NavItemData>[
    _NavItemData(
      index: 0,
      icon: Icons.directions_bike_rounded,
      selectedIcon: Icons.directions_bike_rounded,
      label: 'Garage',
    ),
    _NavItemData(
      index: 1,
      icon: Icons.location_on_outlined,
      selectedIcon: Icons.location_on_rounded,
      label: 'Map',
    ),
    _NavItemData(
      index: 2,
      icon: Icons.menu_book_outlined,
      selectedIcon: Icons.menu_book_rounded,
      label: 'Diary',
    ),
    _NavItemData(
      index: 3,
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings_rounded,
      label: 'Settings',
    ),
  ];

  void _onItemTap(BuildContext context, int index) {
    if (index == currentIndex) {
      return;
    }

    if (index == 1) {
      final route = ModalRoute.of(context);
      if (route != null && !route.isFirst) {
        Navigator.of(context).popUntil((r) => r.isFirst);
      } else {
        Navigator.pushReplacement(
          context,
          _noAnimationRoute(const HomeScreen()),
        );
      }
      return;
    }

    final Widget targetScreen = switch (index) {
      0 => const GarageScreen(),
      2 => const RideDiaryScreen(),
      _ => const SettingsScreen(),
    };

    if (currentIndex == 1) {
      Navigator.push(context, _noAnimationRoute(targetScreen));
    } else {
      Navigator.pushReplacement(context, _noAnimationRoute(targetScreen));
    }
  }

  PageRoute<void> _noAnimationRoute(Widget screen) {
    return PageRouteBuilder<void>(
      pageBuilder: (_, _, _) => screen,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final localizedLabels = [
      l10n.navGarage,
      l10n.navMap,
      l10n.navDiary,
      l10n.navSettings,
    ];
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF101712),
        border: Border(
          top: BorderSide(
            color: Color(0xFF1E2E22),
            width: 1.0,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: _items.map((item) {
              final isSelected = item.index == currentIndex;
              return Expanded(
                child: GestureDetector(
                  onTap: () => _onItemTap(context, item.index),
                  behavior: HitTestBehavior.opaque,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 4,
                        ),
                        decoration: isSelected
                            ? BoxDecoration(
                                color: const Color(0xFF1C3623),
                                borderRadius: BorderRadius.circular(16),
                              )
                            : null,
                        child: Icon(
                          isSelected ? item.selectedIcon : item.icon,
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.textSecondary,
                          size: 22,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        localizedLabels[item.index],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.w500,
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}

class _NavItemData {
  final int index;
  final IconData icon;
  final IconData selectedIcon;
  final String label;

  const _NavItemData({
    required this.index,
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });
}
