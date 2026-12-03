import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

void main() {
  group('AppLocalizations - Authentication & Session keys', () {
    test('resolves all required authentication keys in English', () async {
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));

      expect(l10n.emailOrMobileHint, isNotEmpty);
      expect(l10n.identifierRequiredError, isNotEmpty);
      expect(l10n.identifierInvalidError, isNotEmpty);
      expect(l10n.confirmPasswordHint, isNotEmpty);
      expect(l10n.confirmPasswordRequiredError, isNotEmpty);
      expect(l10n.passwordMismatchError, isNotEmpty);
      expect(l10n.rememberMeLabel, isNotEmpty);
      expect(l10n.invalidCredentialsError, isNotEmpty);
      expect(l10n.emailAlreadyExistsError, isNotEmpty);
      expect(l10n.mobileAlreadyExistsError, isNotEmpty);
      expect(l10n.accountAlreadyExistsError, isNotEmpty);
      expect(l10n.registrationSuccessMessage, isNotEmpty);
      expect(l10n.sessionExpiredNotice, isNotEmpty);
      expect(l10n.errorGeneric, isNotEmpty);
    });

    test('resolves all required authentication keys in Bangla', () async {
      final l10n = await AppLocalizations.delegate.load(const Locale('bn'));

      expect(l10n.emailOrMobileHint, isNotEmpty);
      expect(l10n.identifierRequiredError, isNotEmpty);
      expect(l10n.identifierInvalidError, isNotEmpty);
      expect(l10n.confirmPasswordHint, isNotEmpty);
      expect(l10n.confirmPasswordRequiredError, isNotEmpty);
      expect(l10n.passwordMismatchError, isNotEmpty);
      expect(l10n.rememberMeLabel, isNotEmpty);
      expect(l10n.invalidCredentialsError, isNotEmpty);
      expect(l10n.emailAlreadyExistsError, isNotEmpty);
      expect(l10n.mobileAlreadyExistsError, isNotEmpty);
      expect(l10n.accountAlreadyExistsError, isNotEmpty);
      expect(l10n.registrationSuccessMessage, isNotEmpty);
      expect(l10n.sessionExpiredNotice, isNotEmpty);
      expect(l10n.errorGeneric, isNotEmpty);

      expect(
        l10n.emailAlreadyExistsError,
        isNot(equals(l10n.mobileAlreadyExistsError)),
      );
    });
  });
}
