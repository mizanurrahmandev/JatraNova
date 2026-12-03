import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_relationship.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Shared localization helpers for mapping stable Saved Passengers relationship
/// keys and failure types/codes to translated user-facing copy.
abstract final class SavedPassengerL10nMapper {
  static String? resolveRelationshipLabel(
    AppLocalizations l10n,
    String? relationshipKey,
  ) {
    return switch (relationshipKey) {
      SavedPassengerRelationships.parent => l10n.relationshipParentLabel,
      SavedPassengerRelationships.spouse => l10n.relationshipSpouseLabel,
      SavedPassengerRelationships.friend => l10n.relationshipFriendLabel,
      SavedPassengerRelationships.child => l10n.relationshipChildLabel,
      SavedPassengerRelationships.sibling => l10n.relationshipSiblingLabel,
      SavedPassengerRelationships.other => l10n.relationshipOtherLabel,
      _ => null,
    };
  }

  static String resolveFailureMessage(
    AppLocalizations l10n, {
    FailureType? failureType,
    String? failureCode,
  }) {
    if (failureType == FailureType.conflict) {
      return l10n.savedPassengerDuplicateMobileError;
    }
    if (failureType == FailureType.validation) {
      return switch (failureCode) {
        'own_mobile_not_allowed' => l10n.savedPassengerOwnMobileError,
        'full_name_required' => l10n.fullNameRequiredError,
        'full_name_too_short' => l10n.fullNameTooShortError,
        'full_name_too_long' => l10n.fullNameTooLongError,
        'display_name_too_long' => l10n.displayNameTooLongError,
        'mobile_required' => l10n.phoneRequiredError,
        'mobile_invalid' => l10n.phoneInvalidError,
        'email_invalid' => l10n.emailInvalidError,
        'relationship_invalid' => l10n.relationshipInvalidError,
        _ => l10n.errorValidation,
      };
    }
    return switch (failureType) {
      FailureType.notFound => l10n.savedPassengerNotFoundError,
      FailureType.unauthorized => l10n.errorUnauthorized,
      FailureType.database => l10n.errorDatabase,
      _ => l10n.errorGeneric,
    };
  }
}
