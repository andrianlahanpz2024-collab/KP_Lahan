import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../config/app_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_bottom_nav.dart';
import '../../core/widgets/option_picker_sheet.dart';
import '../../l10n/app_localizations.dart';
import '../../models/user_profile_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/garage_provider.dart';
import '../../providers/profile_provider.dart';
import '../../services/wear_alert_service.dart';
import '../auth/login_screen.dart';
import '../garage/notifications_screen.dart';
import '../home/home_screen.dart';
import 'change_password_screen.dart';
import 'edit_profile_screen.dart';

/// Екран налаштувань (Settings Screen) із керуванням профілем та локальними налаштуваннями через ProfileProvider
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  void _openEditProfile() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const EditProfileScreen(),
      ),
    );
  }

  Future<void> _pickMeasurementUnits(ProfileProvider profile) async {
    final l10n = context.l10nRead;
    final chosen = await showOptionPickerSheet<MeasurementUnitSystem>(
      context: context,
      title: l10n.tr('Select Measurement Units', 'Оберіть одиниці виміру'),
      selectedValue: profile.unitSystem,
      items: [
        OptionPickerItem<MeasurementUnitSystem>(
          value: MeasurementUnitSystem.metricKm,
          label: l10n.tr('Metric • km, kg', 'Метрична • км, кг'),
          subtitle: l10n.tr(
            'Kilometers, km/h and kilograms',
            'Кілометри, км/год та кілограми',
          ),
          icon: Icons.straighten_rounded,
        ),
        OptionPickerItem<MeasurementUnitSystem>(
          value: MeasurementUnitSystem.metricMeters,
          label: l10n.tr('Metric • m, kg', 'Метрична • м, кг'),
          subtitle: l10n.tr(
            'Meters, km/h and kilograms',
            'Метри, км/год та кілограми',
          ),
          icon: Icons.straighten_rounded,
        ),
        OptionPickerItem<MeasurementUnitSystem>(
          value: MeasurementUnitSystem.imperial,
          label: l10n.tr('Imperial • mi, lbs', 'Імперська • mi, lbs'),
          subtitle: l10n.tr(
            'Miles, mph and pounds',
            'Милі, миль/год та фунти',
          ),
          icon: Icons.straighten_rounded,
        ),
      ],
    );
    if (chosen != null && mounted) {
      await profile.setUnitSystem(chosen);
    }
  }

  Future<void> _pickGpsPrecision(ProfileProvider profile) async {
    final l10n = context.l10nRead;
    final chosen = await showOptionPickerSheet<GpsPrecision>(
      context: context,
      title: l10n.tr('Select GPS Precision', 'Оберіть точність GPS'),
      selectedValue: profile.gpsPrecision,
      items: [
        OptionPickerItem<GpsPrecision>(
          value: GpsPrecision.highAccuracy,
          label: l10n.gpsPrecisionTitle(GpsPrecision.highAccuracy),
          subtitle: l10n.gpsPrecisionSubtitle(GpsPrecision.highAccuracy),
          icon: Icons.gps_fixed_rounded,
        ),
        OptionPickerItem<GpsPrecision>(
          value: GpsPrecision.balanced,
          label: l10n.gpsPrecisionTitle(GpsPrecision.balanced),
          subtitle: l10n.gpsPrecisionSubtitle(GpsPrecision.balanced),
          icon: Icons.gps_not_fixed_rounded,
        ),
        OptionPickerItem<GpsPrecision>(
          value: GpsPrecision.batterySaver,
          label: l10n.gpsPrecisionTitle(GpsPrecision.batterySaver),
          subtitle: l10n.gpsPrecisionSubtitle(GpsPrecision.batterySaver),
          icon: Icons.battery_saver_rounded,
        ),
      ],
    );
    if (chosen != null && mounted) {
      await profile.setGpsPrecision(chosen);
    }
  }

  Future<void> _pickLanguage(ProfileProvider profile) async {
    final l10n = context.l10nRead;
    final chosen = await showOptionPickerSheet<String>(
      context: context,
      title: l10n.tr('Select Language', 'Оберіть мову'),
      selectedValue: profile.localeCode,
      items: const [
        OptionPickerItem<String>(
          value: 'en',
          label: 'English',
          subtitle: 'English interface',
          icon: Icons.translate_rounded,
        ),
        OptionPickerItem<String>(
          value: 'uk',
          label: 'Українська',
          subtitle: 'Український інтерфейс',
          icon: Icons.translate_rounded,
        ),
      ],
    );
    if (chosen != null && mounted) {
      await profile.setLocaleCode(chosen);
    }
  }

  void _onGoBack() {
    final route = ModalRoute.of(context);
    if (route != null && !route.isFirst) {
      Navigator.of(context).pop();
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const HomeScreen()),
      );
    }
  }

  String _getInitials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    } else if (parts.isNotEmpty && parts[0].isNotEmpty) {
      return parts[0].length >= 2 ? parts[0].substring(0, 2).toUpperCase() : parts[0].toUpperCase();
    }
    return 'AM';
  }

  GarageProvider? _maybeWatchGarage(BuildContext context) {
    try {
      return context.watch<GarageProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _onGoBack();
      },
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.escape): _onGoBack,
          const SingleActivator(LogicalKeyboardKey.goBack): _onGoBack,
        },
        child: Scaffold(
        backgroundColor: AppColors.background,
        bottomNavigationBar: const AppBottomNav(currentIndex: 3),
        body: SafeArea(
          child: Consumer<ProfileProvider>(
            builder: (context, profile, _) {
              final l10n = context.l10n;
              final userName = profile.displayName;
              final userEmail = profile.email;
              final userPhotoUrl = profile.photoUrl;
              final maintenanceReminders = profile.maintenanceAlerts;
              final emailNotifications = profile.emailNotifications;

              return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Верхній рядок: кнопка "Назад" та заголовок "Settings"
                Row(
                  children: [
                    GestureDetector(
                      onTap: _onGoBack,
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: const BoxDecoration(
                          color: AppColors.surfaceInput,
                          shape: BoxShape.circle,
                        ),
                        child: const Center(
                          child: Icon(
                            Icons.arrow_back_rounded,
                            color: AppColors.textPrimary,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.navSettings,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            l10n.tr(
                              'Bike Diary preferences',
                              'Налаштування Bike Diary',
                            ),
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // 2. Картка профілю користувача
                GestureDetector(
                  onTap: _openEditProfile,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF142017),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: const Color(0xFF243628),
                        width: 1.0,
                      ),
                    ),
                    child: Row(
                      children: [
                        // Аватар з ініціалами або фото
                        Container(
                          width: 56,
                          height: 56,
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: userPhotoUrl != null && userPhotoUrl.isNotEmpty
                              ? Image.network(
                                  userPhotoUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => Center(
                                    child: Text(
                                      _getInitials(userName),
                                      style: const TextStyle(
                                        color: Colors.black,
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                )
                              : Center(
                                  child: Text(
                                    _getInitials(userName),
                                    style: const TextStyle(
                                      color: Colors.black,
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                userName,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                userEmail,
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Бейдж LEVEL 12
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1B3822),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFF285433),
                              width: 0.8,
                            ),
                          ),
                          child: Text(
                            l10n.tr('LEVEL 12', 'РІВЕНЬ 12'),
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // 3. Секція Account
                _buildSectionHeader(l10n.tr('Account', 'Акаунт')),
                _buildCardContainer([
                  _buildActionTile(
                    icon: Icons.person_outline_rounded,
                    title: l10n.tr('Edit Profile', 'Редагувати профіль'),
                    onTap: _openEditProfile,
                  ),
                  _buildDivider(),
                  _buildActionTile(
                    icon: Icons.vpn_key_outlined,
                    title: l10n.tr('Change Password', 'Змінити пароль'),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const ChangePasswordScreen(),
                        ),
                      );
                    },
                  ),
                ]),
                const SizedBox(height: 20),

                // 4. Секція Tracking & Units
                _buildSectionHeader(
                  l10n.tr('Tracking & Units', 'Трекінг і одиниці'),
                ),
                _buildCardContainer([
                  _buildValueTile(
                    icon: Icons.straighten_rounded,
                    title: l10n.tr('Measurement units', 'Одиниці виміру'),
                    value: profile.measurementUnitsLabel,
                    onTap: () => _pickMeasurementUnits(profile),
                  ),
                  _buildDivider(),
                  _buildValueTile(
                    icon: Icons.filter_center_focus_rounded,
                    title: l10n.tr('GPS precision', 'Точність GPS'),
                    value: l10n.gpsPrecisionTitle(profile.gpsPrecision),
                    onTap: () => _pickGpsPrecision(profile),
                  ),
                ]),
                const SizedBox(height: 20),

                // 5. Секція Notifications
                _buildSectionHeader(l10n.tr('Notifications', 'Сповіщення')),
                _buildCardContainer([
                  _buildSwitchTile(
                    icon: Icons.notifications_none_rounded,
                    title: l10n.tr(
                      'Maintenance reminders',
                      'Нагадування про ТО',
                    ),
                    value: maintenanceReminders,
                    onChanged: (val) async {
                      await context
                          .read<ProfileProvider>()
                          .setMaintenanceAlerts(val);
                      if (val) {
                        await FlutterLocalPushDispatcher().requestPermission();
                      }
                    },
                  ),
                  _buildDivider(),
                  _buildSwitchTile(
                    icon: Icons.mail_outline_rounded,
                    title: l10n.tr(
                      'Email notifications',
                      'Сповіщення на пошту',
                    ),
                    value: emailNotifications,
                    onChanged: (val) => context
                        .read<ProfileProvider>()
                        .setEmailNotifications(val),
                  ),
                  _buildDivider(),
                  _buildValueTile(
                    icon: Icons.history_rounded,
                    title: l10n.tr(
                      'Wear alerts & log',
                      'Журнал сповіщень про знос',
                    ),
                    value: () {
                      final unread =
                          _maybeWatchGarage(context)?.unreadNotificationsCount ??
                              0;
                      if (unread > 0) {
                        return l10n.tr('$unread unread', '$unread нових');
                      }
                      return l10n.tr('View', 'Відкрити');
                    }(),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const NotificationsScreen(),
                        ),
                      );
                    },
                  ),
                ]),
                const SizedBox(height: 20),

                // 6. Секція Language
                _buildSectionHeader(l10n.tr('Language', 'Мова')),
                _buildCardContainer([
                  _buildValueTile(
                    icon: Icons.translate_rounded,
                    title: l10n.tr('App language', 'Мова додатка'),
                    value: l10n.languageDisplayName,
                    onTap: () => _pickLanguage(profile),
                  ),
                ]),
                const SizedBox(height: 20),

                // 7. Секція App info
                _buildSectionHeader(l10n.tr('App info', 'Про додаток')),
                _buildCardContainer([
                  _buildValueTile(
                    icon: Icons.info_outline_rounded,
                    title: 'Bike Diary',
                    value: 'v2.8.1',
                    onTap: () {},
                  ),
                ]),
                const SizedBox(height: 24),

                // 8. Кнопка Log Out
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    onPressed: () async {
                      await context.read<AuthProvider>().signOut();
                      if (context.mounted) {
                        Navigator.pushAndRemoveUntil(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const LoginScreen(),
                          ),
                          (route) => false,
                        );
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF381816),
                      foregroundColor: const Color(0xFFFF5252),
                      elevation: 0,
                      side: const BorderSide(
                        color: Color(0xFF522220),
                        width: 1.0,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(28),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.logout_rounded,
                          color: Color(0xFFFF5252),
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          l10n.tr('Log Out', 'Вийти'),
                          style: const TextStyle(
                            color: Color(0xFFFF5252),
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Center(
                  child: Text(
                    '${AppConfig.current.appName} · v${AppConfig.current.versionLabel} · '
                    '${AppConfig.current.environmentDisplayName(isUk: l10n.isUk)}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppConfig.current.isDev
                          ? const Color(0xFFFFB74D)
                          : AppColors.textMuted,
                      fontSize: 11.5,
                      fontWeight: AppConfig.current.isDev
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
              );
            },
          ),
        ),
      ),
    ),
  );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4.0, bottom: 8.0),
      child: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildCardContainer(List<Widget> children) {
    return Material(
      color: const Color(0xFF142017),
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: const Color(0xFF243628),
            width: 1.0,
          ),
        ),
        child: Column(
          children: children,
        ),
      ),
    );
  }

  Widget _buildDivider() {
    return const Divider(
      height: 1,
      thickness: 1,
      color: Color(0xFF1D2E21),
      indent: 58,
    );
  }

  Widget _buildLeadingIcon(IconData icon) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: const Color(0xFF1A281E),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Center(
        child: Icon(
          icon,
          color: AppColors.primary,
          size: 20,
        ),
      ),
    );
  }

  Widget _buildActionTile({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: _buildLeadingIcon(icon),
      title: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
      ),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: AppColors.textSecondary,
        size: 20,
      ),
    );
  }

  Widget _buildValueTile({
    required IconData icon,
    required String title,
    required String value,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Row(
              children: [
                _buildLeadingIcon(icon),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.0,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: constraints.maxWidth * 0.44,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.textSecondary,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildSwitchTile({
    required IconData icon,
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: _buildLeadingIcon(icon),
      title: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
      ),
      trailing: Switch(
        value: value,
        onChanged: onChanged,
        activeThumbColor: AppColors.primary,
        activeTrackColor: const Color(0xFF2A5935),
        inactiveThumbColor: const Color(0xFF8E9590),
        inactiveTrackColor: const Color(0xFF28362B),
      ),
    );
  }
}
