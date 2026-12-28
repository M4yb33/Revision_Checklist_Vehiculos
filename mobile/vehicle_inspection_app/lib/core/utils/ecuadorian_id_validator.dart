/// Client-side validator for 10-digit Ecuadorian national IDs (cédula).
///
/// Mirrors the official Modulo 10 rules enforced by the backend to provide immediate form
/// feedback without replacing server-side validation.
class EcuadorianIdValidator {
  EcuadorianIdValidator._();

  static const int _expectedLength = 10;
  static const int _minProvinceCode = 1;
  static const int _maxProvinceCode = 24;
  static const int _foreignResidentProvinceCode = 30;
  static const int _maxNaturalPersonThirdDigit = 5;

  static const List<int> _coefficients = [2, 1, 2, 1, 2, 1, 2, 1, 2];

  /// Returns `true` when [identification] is a mathematically valid Ecuadorian cedula.
  static bool isValid(String? identification) {
    if (identification == null || identification.length != _expectedLength) {
      return false;
    }

    final digits = List<int>.filled(_expectedLength, 0);
    for (var i = 0; i < _expectedLength; i++) {
      final codeUnit = identification.codeUnitAt(i);
      if (codeUnit < 0x30 || codeUnit > 0x39) {
        return false;
      }
      digits[i] = codeUnit - 0x30;
    }

    final province = digits[0] * 10 + digits[1];
    final validProvince =
        (province >= _minProvinceCode && province <= _maxProvinceCode) ||
        province == _foreignResidentProvinceCode;
    if (!validProvince) {
      return false;
    }

    if (digits[2] > _maxNaturalPersonThirdDigit) {
      return false;
    }

    var sum = 0;
    for (var i = 0; i < _coefficients.length; i++) {
      var product = digits[i] * _coefficients[i];
      if (product >= 10) {
        product -= 9;
      }
      sum += product;
    }

    final expectedCheckDigit = (10 - (sum % 10)) % 10;
    return digits[9] == expectedCheckDigit;
  }

  /// Returns a Spanish validation message for form fields, or `null` when valid.
  static String? validateField(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Ingresa tu número de cédula.';
    }
    if (!isValid(value)) {
      return 'La cédula ingresada no es válida.';
    }
    return null;
  }
}
