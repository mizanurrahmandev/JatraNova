import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/features/authentication/domain/validators/auth_input_normalizer.dart';

void main() {
  group('AuthInputNormalizer - Bangladesh mobile', () {
    test('accepts local 01XXXXXXXXX format', () {
      expect(
        AuthInputNormalizer.normalizeBangladeshMobile('01711000001'),
        '01711000001',
      );
      expect(
        AuthInputNormalizer.normalizeBangladeshMobile('  01812345678  '),
        '01812345678',
      );
    });

    test('accepts +8801XXXXXXXXX and normalizes to 01XXXXXXXXX', () {
      expect(
        AuthInputNormalizer.normalizeBangladeshMobile('+8801711000001'),
        '01711000001',
      );
    });

    test('accepts 8801XXXXXXXXX and normalizes to 01XXXXXXXXX', () {
      expect(
        AuthInputNormalizer.normalizeBangladeshMobile('8801711000001'),
        '01711000001',
      );
    });

    test('all accepted formats normalize identically', () {
      const local = '01911223344';
      const plus880 = '+8801911223344';
      const raw880 = '8801911223344';

      final n1 = AuthInputNormalizer.normalizeBangladeshMobile(local);
      final n2 = AuthInputNormalizer.normalizeBangladeshMobile(plus880);
      final n3 = AuthInputNormalizer.normalizeBangladeshMobile(raw880);

      expect(n1, '01911223344');
      expect(n2, n1);
      expect(n3, n1);
    });

    test('rejects invalid prefixes (010, 011, 012, 02)', () {
      expect(
        AuthInputNormalizer.normalizeBangladeshMobile('01011000001'),
        isNull,
      );
      expect(
        AuthInputNormalizer.normalizeBangladeshMobile('01111000001'),
        isNull,
      );
      expect(
        AuthInputNormalizer.normalizeBangladeshMobile('01211000001'),
        isNull,
      );
      expect(
        AuthInputNormalizer.normalizeBangladeshMobile('02711000001'),
        isNull,
      );
      expect(
        AuthInputNormalizer.normalizeBangladeshMobile('+8801211000001'),
        isNull,
      );
    });

    test('rejects incorrect lengths', () {
      expect(
        AuthInputNormalizer.normalizeBangladeshMobile('0171100000'),
        isNull,
      );
      expect(
        AuthInputNormalizer.normalizeBangladeshMobile('017110000012'),
        isNull,
      );
      expect(
        AuthInputNormalizer.normalizeBangladeshMobile('+880171100000'),
        isNull,
      );
      expect(
        AuthInputNormalizer.normalizeBangladeshMobile('88017110000012'),
        isNull,
      );
    });

    test('rejects non-numeric characters and other country formats', () {
      expect(
        AuthInputNormalizer.normalizeBangladeshMobile('01711-000001'),
        isNull,
      );
      expect(
        AuthInputNormalizer.normalizeBangladeshMobile('01711 000001'),
        isNull,
      );
      expect(
        AuthInputNormalizer.normalizeBangladeshMobile('0171100000a'),
        isNull,
      );
      expect(
        AuthInputNormalizer.normalizeBangladeshMobile('+919876543210'),
        isNull,
      );
      expect(
        AuthInputNormalizer.normalizeBangladeshMobile('+14155552671'),
        isNull,
      );
    });
  });

  group('AuthInputNormalizer - Email', () {
    test('normalizes email to lowercase and trims whitespace', () {
      expect(
        AuthInputNormalizer.normalizeEmail('  Rahim.Ahmed@Example.COM  '),
        'rahim.ahmed@example.com',
      );
    });

    test('equivalent email forms normalize identically', () {
      const a = 'Karim@JatraNova.com';
      const b = '  karim@jatranova.com ';
      expect(
        AuthInputNormalizer.normalizeEmail(a),
        AuthInputNormalizer.normalizeEmail(b),
      );
    });

    test('validates email format', () {
      expect(AuthInputNormalizer.isValidEmail('user@example.com'), isTrue);
      expect(AuthInputNormalizer.isValidEmail('invalid-email'), isFalse);
      expect(AuthInputNormalizer.isValidEmail(''), isFalse);
    });
  });

  group('AuthInputNormalizer - Login identifier', () {
    test('parses email and BD mobile identifiers accurately', () {
      final emailParsed = AuthInputNormalizer.parseLoginIdentifier(
        ' User@Example.com ',
      );
      expect(emailParsed?.type, AuthIdentifierType.email);
      expect(emailParsed?.normalized, 'user@example.com');

      final mobileParsed = AuthInputNormalizer.parseLoginIdentifier(
        '+8801711000001',
      );
      expect(mobileParsed?.type, AuthIdentifierType.mobile);
      expect(mobileParsed?.normalized, '01711000001');

      expect(AuthInputNormalizer.parseLoginIdentifier('bad_input'), isNull);
    });
  });
}
