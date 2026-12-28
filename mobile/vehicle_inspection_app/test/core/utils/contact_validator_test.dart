import 'package:flutter_test/flutter_test.dart';
import 'package:vehicle_inspection_app/core/utils/contact_validator.dart';

void main() {
  group('ContactValidator.validateEmail', () {
    test('accepts valid email and trims surrounding spaces', () {
      expect(ContactValidator.validateEmail('revisor@emapa.gob.ec'), isNull);
      expect(
        ContactValidator.validateEmail('  revisor@emapa.gob.ec  '),
        isNull,
      );
      expect(
        ContactValidator.normalizeEmail('  Revisor@EMAPA.gob.ec '),
        'revisor@emapa.gob.ec',
      );
    });

    test('rejects empty, internal spaces, invalid format, and >120 chars', () {
      expect(ContactValidator.validateEmail(''), isNotNull);
      expect(ContactValidator.validateEmail('   '), isNotNull);
      expect(ContactValidator.validateEmail('revi sor@emapa.gob.ec'), isNotNull);
      expect(ContactValidator.validateEmail('correo-invalido'), isNotNull);
      final tooLong = '${'a' * 110}@emapa.gob.ec';
      expect(ContactValidator.validateEmail(tooLong), isNotNull);
    });
  });

  group('ContactValidator.validateOptionalPhone', () {
    test('allows empty or null phone', () {
      expect(ContactValidator.validateOptionalPhone(null), isNull);
      expect(ContactValidator.validateOptionalPhone(''), isNull);
      expect(ContactValidator.validateOptionalPhone('   '), isNull);
      expect(ContactValidator.normalizePhone('   '), isNull);
    });

    test('accepts and normalizes Ecuadorian local mobile 09XXXXXXXX', () {
      expect(ContactValidator.validateOptionalPhone('0994445566'), isNull);
      expect(ContactValidator.validateOptionalPhone('099 444 5566'), isNull);
      expect(ContactValidator.validateOptionalPhone('099-444-5566'), isNull);
      expect(
        ContactValidator.normalizePhone(' 099 444-5566 '),
        '0994445566',
      );
    });

    test('accepts and normalizes Ecuadorian international mobile +5939XXXXXXXX',
        () {
      expect(ContactValidator.validateOptionalPhone('+593994445566'), isNull);
      expect(
        ContactValidator.validateOptionalPhone('+593 99 444 5566'),
        isNull,
      );
      expect(
        ContactValidator.normalizePhone('+593 (99) 444-5566'),
        '+593994445566',
      );
    });

    test('accepts and normalizes international E.164 numbers', () {
      expect(
        ContactValidator.validateOptionalPhone('+1 (415) 555-2671'),
        isNull,
      );
      expect(
        ContactValidator.normalizePhone('+1 (415) 555-2671'),
        '+14155552671',
      );
      expect(ContactValidator.validateOptionalPhone('+34 612 345 678'), isNull);
      expect(ContactValidator.validateOptionalPhone('+57 300 123 4567'), isNull);
    });

    test('rejects incomplete, wrong prefix, or arbitrary characters', () {
      expect(ContactValidator.validateOptionalPhone('09912345'), isNotNull);
      expect(ContactValidator.validateOptionalPhone('0812345678'), isNotNull);
      expect(ContactValidator.validateOptionalPhone('1234567890'), isNotNull);
      expect(
        ContactValidator.validateOptionalPhone('+5930994445566'),
        isNotNull,
      );
      expect(ContactValidator.validateOptionalPhone('+59391234'), isNotNull);
      expect(ContactValidator.validateOptionalPhone('+0123456789'), isNotNull);
      expect(ContactValidator.validateOptionalPhone('+12345'), isNotNull);
      expect(ContactValidator.validateOptionalPhone('099abc5566'), isNotNull);
    });
  });
}
