/// Utility class for form field validation in the app
class Validators {
  /// Validates the user's display name (required, min 2 chars, letters only)
  static String? validateName(String? value, {bool isUk = false}) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return isUk ? 'Введіть ім’я' : 'Name is required';
    }
    if (text.length < 2) {
      return isUk
          ? 'Ім’я має містити щонайменше 2 символи'
          : 'Name must be at least 2 characters';
    }
    if (!RegExp(r"^[\p{L}\s'\-]+$", unicode: true).hasMatch(text)) {
      return isUk
          ? 'Ім’я може містити лише літери'
          : 'Name may only contain letters';
    }
    return null;
  }

  /// Validates the email address (required, valid regex format)
  static String? validateEmail(String? value, {bool isUk = false}) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return isUk ? 'Введіть електронну пошту' : 'Enter your email address';
    }
    final emailRegex =
        RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$');
    if (!emailRegex.hasMatch(text)) {
      return isUk
          ? 'Некоректний формат пошти (напр.: user@domain.com)'
          : 'Invalid email format (example: user@domain.com)';
    }
    return null;
  }

  /// Validates the password for sign-in
  static String? validateLoginPassword(String? value, {bool isUk = false}) {
    final text = value ?? '';
    if (text.isEmpty) {
      return isUk ? 'Введіть пароль' : 'Enter your password';
    }
    if (text.length < 6) {
      return isUk
          ? 'Пароль має містити щонайменше 6 символів'
          : 'Password must be at least 6 characters';
    }
    return null;
  }

  /// Validates the password for registration
  static String? validatePassword(String? value, {bool isUk = false}) {
    final text = value ?? '';
    if (text.isEmpty) {
      return isUk ? 'Введіть пароль' : 'Enter your password';
    }
    if (text.length < 6) {
      return isUk
          ? 'Пароль має містити щонайменше 6 символів'
          : 'Password must be at least 6 characters';
    }
    return null;
  }

  /// Validates the password confirmation field
  static String? validateConfirmPassword(
    String? value,
    String password, {
    bool isUk = false,
  }) {
    final text = value ?? '';
    if (text.isEmpty) {
      return isUk ? 'Підтвердіть пароль' : 'Confirm your password';
    }
    if (text != password) {
      return isUk ? 'Паролі не співпадають' : 'Passwords do not match';
    }
    return null;
  }

  /// Validates the current password field
  static String? validateCurrentPassword(String? value, {bool isUk = false}) {
    final text = value ?? '';
    if (text.isEmpty) {
      return isUk ? 'Введіть поточний пароль' : 'Enter your current password';
    }
    return null;
  }

  /// Validates the new password (must differ from the current one)
  static String? validateNewPassword(
    String? value,
    String currentPassword, {
    bool isUk = false,
  }) {
    final text = value ?? '';
    if (text.isEmpty) {
      return isUk ? 'Введіть новий пароль' : 'Enter your new password';
    }
    if (text.length < 6) {
      return isUk
          ? 'Новий пароль має містити щонайменше 6 символів'
          : 'New password must be at least 6 characters';
    }
    if (text == currentPassword) {
      return isUk
          ? 'Новий пароль має відрізнятися від поточного'
          : 'New password must differ from current password';
    }
    return null;
  }

  /// Validates the profile photo URL (optional, but must be a valid HTTP/HTTPS URL)
  static String? validateAvatarUrl(String? value, {bool isUk = false}) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return null;
    }
    final uri = Uri.tryParse(text);
    if (uri == null || (!uri.isScheme('http') && !uri.isScheme('https')) || uri.host.isEmpty) {
      return isUk
          ? 'Введіть коректне HTTPS/HTTP посилання на зображення'
          : 'Enter a valid HTTPS/HTTP image URL';
    }
    return null;
  }
}
