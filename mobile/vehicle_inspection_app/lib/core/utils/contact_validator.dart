/// Contact field validation and normalization matching the Spring Boot backend
/// (`UpdateProfileRequest` and `ContactPhoneValidator`).
class ContactValidator {
  ContactValidator._();

  static const int maxEmailLength = 120;

  static final RegExp _emailPattern = RegExp(
    r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
  );
  static final RegExp _allowedPhoneChars = RegExp(r'^\+?[0-9\s()\-]+$');
  static final RegExp _ecuadorLocalMobile = RegExp(r'^09\d{8}$');
  static final RegExp _ecuadorIntlMobile = RegExp(r'^\+5939\d{8}$');
  static final RegExp _e164International = RegExp(r'^\+[1-9]\d{7,14}$');

  /// Normalizes an email address by trimming leading/trailing spaces and
  /// converting to lowercase.
  static String normalizeEmail(String raw) => raw.trim().toLowerCase();

  /// Validates an inspector email address in Spanish.
  static String? validateEmail(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'El correo electrónico es obligatorio.';
    }
    if (RegExp(r'\s').hasMatch(trimmed)) {
      return 'El correo electrónico no debe contener espacios.';
    }
    if (trimmed.length > maxEmailLength) {
      return 'El correo electrónico no puede superar $maxEmailLength caracteres.';
    }
    if (!_emailPattern.hasMatch(trimmed)) {
      return 'Ingresa un correo electrónico válido.';
    }
    return null;
  }

  /// Strips spaces, dashes, and parentheses so the backend receives a clean
  /// normalized phone string (`09XXXXXXXX`, `+5939XXXXXXXX`, or E.164).
  /// Returns `null` when empty.
  static String? normalizePhone(String? raw) {
    if (raw == null) {
      return null;
    }
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    return trimmed.replaceAll(RegExp(r'[\s()\-]'), '');
  }

  /// Validates an optional phone number distinguishing:
  /// - Ecuadorian local mobile: `09XXXXXXXX` (10 digits)
  /// - Ecuadorian international mobile: `+5939XXXXXXXX`
  /// - Other international numbers: E.164 (`+[1-9]` followed by 7–14 digits)
  static String? validateOptionalPhone(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) {
      return null;
    }
    if (!_allowedPhoneChars.hasMatch(trimmed)) {
      return 'El teléfono solo puede incluir dígitos, espacios, guiones, paréntesis y + inicial.';
    }
    final normalized = normalizePhone(trimmed);
    if (normalized == null) {
      return null;
    }
    if (normalized.startsWith('+593')) {
      if (!_ecuadorIntlMobile.hasMatch(normalized)) {
        return 'Para Ecuador con +593 usa un móvil válido (+5939XXXXXXXX).';
      }
      return null;
    }
    if (normalized.startsWith('+')) {
      if (!_e164International.hasMatch(normalized)) {
        return 'Ingresa un número internacional válido en formato E.164 (ej. +14155552671).';
      }
      return null;
    }
    if (!_ecuadorLocalMobile.hasMatch(normalized)) {
      return 'Ingresa un móvil ecuatoriano válido (09XXXXXXXX) o incluye el código de país (+).';
    }
    return null;
  }
}
