import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

void main() {
  group('AppLocalizations - Saved Passengers keys', () {
    test('resolves all Saved Passengers keys in English and Bangla', () async {
      for (final code in const <String>['en', 'bn']) {
        final l10n = await AppLocalizations.delegate.load(Locale(code));

        expect(l10n.savedPassengersTitle, isNotEmpty);
        expect(l10n.savedPassengersSubtitle, isNotEmpty);
        expect(l10n.addPassengerTitle, isNotEmpty);
        expect(l10n.editPassengerTitle, isNotEmpty);
        expect(l10n.deletePassengerTitle, isNotEmpty);
        expect(l10n.editActionLabel, isNotEmpty);
        expect(l10n.deleteActionLabel, isNotEmpty);
        expect(l10n.savePassengerLabel, isNotEmpty);
        expect(l10n.updatePassengerLabel, isNotEmpty);
        expect(l10n.displayNameOptionalLabel, isNotEmpty);
        expect(l10n.displayNameHint, isNotEmpty);
        expect(l10n.displayNameTooLongError, isNotEmpty);
        expect(l10n.mobileNumberLabel, isNotEmpty);
        expect(l10n.mobileBdHint, isNotEmpty);
        expect(l10n.relationshipOptionalLabel, isNotEmpty);
        expect(l10n.relationshipParentLabel, isNotEmpty);
        expect(l10n.relationshipSpouseLabel, isNotEmpty);
        expect(l10n.relationshipFriendLabel, isNotEmpty);
        expect(l10n.relationshipChildLabel, isNotEmpty);
        expect(l10n.relationshipSiblingLabel, isNotEmpty);
        expect(l10n.relationshipOtherLabel, isNotEmpty);
        expect(l10n.relationshipInvalidError, isNotEmpty);
        expect(l10n.savedPassengersEmptyTitle, isNotEmpty);
        expect(l10n.savedPassengersEmptySubtitle, isNotEmpty);
        expect(l10n.savedPassengerAddedMessage, isNotEmpty);
        expect(l10n.savedPassengerUpdatedMessage, isNotEmpty);
        expect(l10n.savedPassengerDeletedMessage, isNotEmpty);
        expect(l10n.savedPassengerDuplicateMobileError, isNotEmpty);
        expect(l10n.savedPassengerOwnMobileError, isNotEmpty);
        expect(l10n.savedPassengerNotFoundError, isNotEmpty);

        final confirmTitle = l10n.deletePassengerConfirmTitle('Rahim');
        final confirmDesc = l10n.deletePassengerConfirmDescription('Rahim');
        expect(confirmTitle, contains('Rahim'));
        expect(confirmDesc, contains('Rahim'));
        expect(confirmDesc.isNotEmpty, isTrue);

        expect(
          l10n.savedPassengerDuplicateMobileError,
          isNot(equals(l10n.savedPassengerOwnMobileError)),
        );
      }
    });
  });
}
