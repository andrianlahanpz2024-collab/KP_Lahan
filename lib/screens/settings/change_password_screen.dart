import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/custom_text_field.dart';
import '../../core/widgets/primary_button.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/auth_provider.dart';
import 'settings_screen.dart';

/// Екран заміни пароля користувача через AuthProvider
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _currentPassController = TextEditingController();
  final TextEditingController _newPassController = TextEditingController();
  final TextEditingController _confirmPassController = TextEditingController();

  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;

  @override
  void dispose() {
    _currentPassController.dispose();
    _newPassController.dispose();
    _confirmPassController.dispose();
    super.dispose();
  }

  void _onGoBack() {
    final route = ModalRoute.of(context);
    if (route != null && !route.isFirst) {
      Navigator.of(context).pop();
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const SettingsScreen()),
      );
    }
  }

  Future<void> _onUpdatePassword() async {
    if (!_formKey.currentState!.validate()) {
      setState(() {
        _autovalidateMode = AutovalidateMode.onUserInteraction;
      });
      return;
    }

    final currentPass = _currentPassController.text.trim();
    final newPass = _newPassController.text.trim();
    final auth = context.read<AuthProvider>();

    final success = await auth.updatePassword(
      currentPassword: currentPass,
      newPassword: newPass,
    );
    if (!mounted) return;

    final l10n = context.l10nRead;
    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.surfaceInput,
          content: Text(
            l10n.tr(
              'Password updated successfully!',
              'Пароль успішно оновлено!',
            ),
            style: const TextStyle(color: AppColors.primary),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
      _onGoBack();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.redAccent,
          content: Text(
            auth.errorMessage ??
                l10n.tr('Password update failed', 'Не вдалося оновити пароль'),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isLoading = context.watch<AuthProvider>().isLoading;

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
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: GestureDetector(
            onTap: _onGoBack,
            child: Container(
              margin: const EdgeInsets.all(8),
              decoration: const BoxDecoration(
                color: AppColors.surfaceInput,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                color: AppColors.textPrimary,
                size: 20,
              ),
            ),
          ),
          title: Text(
            l10n.tr('Change Password', 'Змінити пароль'),
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Іконка ключа
                Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x2E5CF362),
                        blurRadius: 16,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.vpn_key_rounded,
                      color: Colors.black,
                      size: 38,
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                Text(
                  l10n.tr('Create New Password', 'Створіть новий пароль'),
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.tr(
                    'Your new password must be at least 6 characters long.',
                    'Новий пароль має містити щонайменше 6 символів.',
                  ),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 32),

                // Форма зміни пароля з валідацією
                Form(
                  key: _formKey,
                  autovalidateMode: _autovalidateMode,
                  child: Column(
                    children: [
                      // Поточний пароль
                      CustomTextField(
                        label: l10n.tr('CURRENT PASSWORD', 'ПОТОЧНИЙ ПАРОЛЬ'),
                        hintText: l10n.tr(
                          'Enter current password',
                          'Введіть поточний пароль',
                        ),
                        controller: _currentPassController,
                        prefixIcon: Icons.lock_outline_rounded,
                        isPassword: true,
                        validator: (v) => Validators.validateCurrentPassword(
                          v,
                          isUk: l10n.isUk,
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Новий пароль
                      CustomTextField(
                        label: l10n.tr('NEW PASSWORD', 'НОВИЙ ПАРОЛЬ'),
                        hintText: l10n.tr(
                          'Enter new password',
                          'Введіть новий пароль',
                        ),
                        controller: _newPassController,
                        prefixIcon: Icons.lock_reset_rounded,
                        isPassword: true,
                        validator: (val) => Validators.validateNewPassword(
                          val,
                          _currentPassController.text.trim(),
                          isUk: l10n.isUk,
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Підтвердження нового пароля
                      CustomTextField(
                        label: l10n.tr(
                          'CONFIRM NEW PASSWORD',
                          'ПІДТВЕРДІТЬ НОВИЙ ПАРОЛЬ',
                        ),
                        hintText: l10n.tr(
                          'Confirm new password',
                          'Підтвердіть новий пароль',
                        ),
                        controller: _confirmPassController,
                        prefixIcon: Icons.lock_rounded,
                        isPassword: true,
                        validator: (val) => Validators.validateConfirmPassword(
                          val,
                          _newPassController.text.trim(),
                          isUk: l10n.isUk,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),

                // Кнопка оновлення
                PrimaryButton(
                  text: l10n.tr('Update Password', 'Оновити пароль'),
                  icon: Icons.shield_outlined,
                  isLoading: isLoading,
                  onPressed: isLoading ? null : _onUpdatePassword,
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  }
}
