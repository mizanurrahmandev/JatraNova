import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/features/authentication/data/services/salted_sha256_password_hasher.dart';
import 'package:jatra_nova/features/authentication/domain/services/i_password_hasher.dart';

void main() {
  late IPasswordHasher hasher;

  setUp(() {
    hasher = SaltedSha256PasswordHasher();
  });

  group('SaltedSha256PasswordHasher - hashPassword', () {
    test(
      'produces approved versioned format v1\$<base64Salt>\$<sha256Hex>',
      () {
        const password = 'SecretPassword123!';
        final stored = hasher.hashPassword(password);
        final parts = stored.split(r'$');

        expect(parts.length, 3);
        expect(parts[0], 'v1');
        expect(parts[1], isNotEmpty);
        expect(parts[2].length, 64);
        expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(parts[2]), isTrue);
      },
    );

    test('generates a unique salt for every hash call', () {
      const password = 'SamePassword123!';
      final hashes = List<String>.generate(
        20,
        (_) => hasher.hashPassword(password),
      );
      final salts = hashes.map((h) => h.split(r'$')[1]).toSet();

      expect(hashes.toSet().length, 20);
      expect(salts.length, 20);
    });

    test('hash output does not contain the original raw password', () {
      const password = 'UniqueRawPassword987!';
      final stored = hasher.hashPassword(password);

      expect(stored.contains(password), isFalse);
    });

    test('salt decodes to exactly 16 bytes', () {
      final stored = hasher.hashPassword('AnotherSecret456');
      final saltBase64 = stored.split(r'$')[1];
      final decoded = base64Decode(saltBase64);

      expect(decoded.length, 16);
    });

    test('hash component has expected 64-char SHA-256 hex length', () {
      final stored = hasher.hashPassword('MyDemoPass!');
      final hashHex = stored.split(r'$')[2];

      expect(hashHex.length, 64);
    });

    test(
      'throws ArgumentError without exposing password when input is empty',
      () {
        expect(() => hasher.hashPassword(''), throwsA(isA<ArgumentError>()));
      },
    );
  });

  group('SaltedSha256PasswordHasher - verifyPassword', () {
    test('returns true for matching password', () {
      const password = 'CorrectHorseBatteryStaple';
      final stored = hasher.hashPassword(password);

      expect(hasher.verifyPassword(password, stored), isTrue);
    });

    test('returns false for incorrect password', () {
      final stored = hasher.hashPassword('CorrectPassword1');

      expect(hasher.verifyPassword('WrongPassword2', stored), isFalse);
    });

    test('verifies different passwords with different salts independently', () {
      const passwordA = 'AlphaPass123';
      const passwordB = 'BetaPass456';
      final storedA = hasher.hashPassword(passwordA);
      final storedB = hasher.hashPassword(passwordB);

      expect(hasher.verifyPassword(passwordA, storedA), isTrue);
      expect(hasher.verifyPassword(passwordB, storedB), isTrue);
      expect(hasher.verifyPassword(passwordA, storedB), isFalse);
      expect(hasher.verifyPassword(passwordB, storedA), isFalse);
    });

    test('returns false for malformed credential strings', () {
      expect(hasher.verifyPassword('pass123', 'not-a-valid-hash'), isFalse);
      expect(hasher.verifyPassword('pass123', 'v1\$a\$b\$c'), isFalse);
    });

    test('returns false for missing credential components', () {
      final valid = hasher.hashPassword('pass123');
      final parts = valid.split(r'$');

      expect(hasher.verifyPassword('pass123', 'v1\$\$${parts[2]}'), isFalse);
      expect(hasher.verifyPassword('pass123', 'v1\$${parts[1]}\$'), isFalse);
      expect(
        hasher.verifyPassword('pass123', '\$${parts[1]}\$${parts[2]}'),
        isFalse,
      );
      expect(
        hasher.verifyPassword('pass123', '${parts[1]}\$${parts[2]}'),
        isFalse,
      );
    });

    test('returns false for invalid Base64 salt or wrong salt byte length', () {
      final valid = hasher.hashPassword('pass123');
      final parts = valid.split(r'$');

      expect(
        hasher.verifyPassword('pass123', 'v1\$!!!not_base64!!!\$${parts[2]}'),
        isFalse,
      );

      final shortSalt = base64Encode(List<int>.filled(8, 1));
      expect(
        hasher.verifyPassword('pass123', 'v1\$$shortSalt\$${parts[2]}'),
        isFalse,
      );
    });

    test('returns false for invalid hash encoding', () {
      final valid = hasher.hashPassword('pass123');
      final parts = valid.split(r'$');

      expect(
        hasher.verifyPassword('pass123', 'v1\$${parts[1]}\$short'),
        isFalse,
      );
      expect(
        hasher.verifyPassword('pass123', 'v1\$${parts[1]}\$${'z' * 64}'),
        isFalse,
      );
      expect(
        hasher.verifyPassword(
          'pass123',
          'v1\$${parts[1]}\$${parts[2].toUpperCase()}',
        ),
        isFalse,
      );
    });

    test('returns false for unsupported version', () {
      final valid = hasher.hashPassword('pass123');
      final parts = valid.split(r'$');

      expect(
        hasher.verifyPassword('pass123', 'v2\$${parts[1]}\$${parts[2]}'),
        isFalse,
      );
    });

    test('returns false safely for empty password or empty storedHash', () {
      final valid = hasher.hashPassword('pass123');

      expect(hasher.verifyPassword('', valid), isFalse);
      expect(hasher.verifyPassword('pass123', ''), isFalse);
      expect(hasher.verifyPassword('', ''), isFalse);
    });
  });
}
