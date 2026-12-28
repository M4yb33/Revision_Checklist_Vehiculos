import 'package:flutter_test/flutter_test.dart';
import 'package:vehicle_inspection_app/core/utils/ecuadorian_id_validator.dart';

void main() {
  group('EcuadorianIdValidator.isValid', () {
    test('accepts mathematically valid fictitious Ecuadorian cedulas', () {
      const validCedulas = [
        '0100000017', // Province 01
        '0100000025', // Province 01
        '1700000019', // Province 17
        '2400000010', // Province 24 (check digit 0)
        '3000000012', // Province 30 (foreign residents)
        '0100000058', // Check digit 8
        '0100000041', // Check digit 1
        '0100000090', // Check digit 0
      ];

      for (final cedula in validCedulas) {
        expect(
          EcuadorianIdValidator.isValid(cedula),
          isTrue,
          reason: 'Expected $cedula to be valid',
        );
      }
    });

    test('rejects null, empty, or wrong length values', () {
      expect(EcuadorianIdValidator.isValid(null), isFalse);
      expect(EcuadorianIdValidator.isValid(''), isFalse);
      expect(EcuadorianIdValidator.isValid('010000001'), isFalse);
      expect(EcuadorianIdValidator.isValid('01000000170'), isFalse);
    });

    test('rejects non-numeric characters and whitespace', () {
      expect(EcuadorianIdValidator.isValid('010000001A'), isFalse);
      expect(EcuadorianIdValidator.isValid('01000-0017'), isFalse);
      expect(EcuadorianIdValidator.isValid(' 0100000017'), isFalse);
      expect(EcuadorianIdValidator.isValid('0100000017 '), isFalse);
    });

    test('rejects invalid province codes', () {
      expect(EcuadorianIdValidator.isValid('0000000010'), isFalse);
      expect(EcuadorianIdValidator.isValid('2500000018'), isFalse);
      expect(EcuadorianIdValidator.isValid('2900000019'), isFalse);
      expect(EcuadorianIdValidator.isValid('3100000012'), isFalse);
      expect(EcuadorianIdValidator.isValid('9900000015'), isFalse);
    });

    test('rejects third digit greater than 5', () {
      expect(EcuadorianIdValidator.isValid('0160000014'), isFalse);
      expect(EcuadorianIdValidator.isValid('1770000013'), isFalse);
      expect(EcuadorianIdValidator.isValid('1790000010'), isFalse);
    });

    test('rejects invalid Modulo 10 check digit', () {
      expect(EcuadorianIdValidator.isValid('0100000018'), isFalse);
      expect(EcuadorianIdValidator.isValid('1700000010'), isFalse);
      expect(EcuadorianIdValidator.isValid('3000000015'), isFalse);
    });
  });

  group('EcuadorianIdValidator.validateField', () {
    test('returns Spanish messages for empty and invalid inputs', () {
      expect(
        EcuadorianIdValidator.validateField(''),
        'Ingresa tu número de cédula.',
      );
      expect(
        EcuadorianIdValidator.validateField('   '),
        'Ingresa tu número de cédula.',
      );
      expect(
        EcuadorianIdValidator.validateField('0100000018'),
        'La cédula ingresada no es válida.',
      );
      expect(EcuadorianIdValidator.validateField('0100000017'), isNull);
    });
  });
}
