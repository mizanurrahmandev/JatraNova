import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/authentication/domain/validators/auth_input_normalizer.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_entity.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';

/// Normalized checkout contact fields for a single seat-occupying passenger
/// (`BK-02` / `BK-03`), intentionally excluding Saved Passenger management
/// metadata such as `display_name`, `relationship_label`, age, gender, or NID.
class NormalizedCheckoutPassengerFields {
  const NormalizedCheckoutPassengerFields({
    required this.fullName,
    required this.mobile,
    this.email,
  });

  final String fullName;
  final String mobile;
  final String? email;
}

/// Aggregated validation outcome exposing both the primary [Failure] and any
/// per-slot [Failure] map keyed by `passengerGroupIndex` (`1..4`).
class CheckoutSlotsValidationReport {
  const CheckoutSlotsValidationReport({
    this.normalizedPassengers = const <BookingDraftPassengerEntity>[],
    this.primaryFailure,
    this.slotErrors = const <int, Failure>{},
  });

  final List<BookingDraftPassengerEntity> normalizedPassengers;
  final Failure? primaryFailure;
  final Map<int, Failure> slotErrors;

  bool get isValid => primaryFailure == null && slotErrors.isEmpty;
}

/// Pure domain validator enforcing JatraNova Passenger Information rules
/// (`BK-01`, `BK-02`, `BK-03`) for both signed-in and guest checkouts.
abstract final class PassengerInfoValidator {
  static const int minFullNameLength = 2;
  static const int maxFullNameLength = 80;

  /// Validates and normalizes checkout passenger fields (`fullName`, canonical
  /// Bangladesh `mobile`, optional `email`) independently of
  /// `SavedPassengerValidator` management fields (`displayName`, relationship).
  static Either<Failure, NormalizedCheckoutPassengerFields>
  validatePassengerFields({
    required String fullName,
    required String mobile,
    String? email,
    bool enforceNameLengthBounds = true,
  }) {
    final trimmedFullName = fullName.trim();
    if (trimmedFullName.isEmpty) {
      return const Left<Failure, NormalizedCheckoutPassengerFields>(
        Failure(type: FailureType.validation, code: 'full_name_required'),
      );
    }
    if (enforceNameLengthBounds) {
      if (trimmedFullName.length < minFullNameLength) {
        return const Left<Failure, NormalizedCheckoutPassengerFields>(
          Failure(type: FailureType.validation, code: 'full_name_too_short'),
        );
      }
      if (trimmedFullName.length > maxFullNameLength) {
        return const Left<Failure, NormalizedCheckoutPassengerFields>(
          Failure(type: FailureType.validation, code: 'full_name_too_long'),
        );
      }
    }

    final trimmedMobile = mobile.trim();
    if (trimmedMobile.isEmpty) {
      return const Left<Failure, NormalizedCheckoutPassengerFields>(
        Failure(type: FailureType.validation, code: 'mobile_required'),
      );
    }
    final normalizedMobile = AuthInputNormalizer.normalizeBangladeshMobile(
      trimmedMobile,
    );
    if (normalizedMobile == null) {
      return const Left<Failure, NormalizedCheckoutPassengerFields>(
        Failure(type: FailureType.validation, code: 'mobile_invalid'),
      );
    }

    final normalizedEmailRaw = email == null
        ? ''
        : AuthInputNormalizer.normalizeEmail(email);
    final String? resolvedEmail = normalizedEmailRaw.isEmpty
        ? null
        : normalizedEmailRaw;
    if (resolvedEmail != null &&
        !AuthInputNormalizer.isValidEmail(resolvedEmail)) {
      return const Left<Failure, NormalizedCheckoutPassengerFields>(
        Failure(type: FailureType.validation, code: 'email_invalid'),
      );
    }

    return Right<Failure, NormalizedCheckoutPassengerFields>(
      NormalizedCheckoutPassengerFields(
        fullName: trimmedFullName,
        mobile: normalizedMobile,
        email: resolvedEmail,
      ),
    );
  }

  /// Validates all seat-occupying passenger slots against [passengerBreakdown],
  /// session ownership rules, and (for signed-in multi-seat bookings)
  /// [ownedSavedPassengers], returning normalized, index-sorted passenger
  /// entries ready for draft storage or booking confirmation.
  ///
  /// Slots listed in [preservedSnapshotSlotIndices] represent previously
  /// captured draft snapshots referencing an existing owned Saved Passenger
  /// whose profile fields may have been edited afterward; ownership, existence,
  /// uniqueness, and checkout field validity remain strictly enforced without
  /// rejecting pre-edit snapshot text.
  static Either<Failure, List<BookingDraftPassengerEntity>>
  validateCheckoutSlots({
    required PassengerBreakdown passengerBreakdown,
    required List<BookingDraftPassengerEntity> passengers,
    required bool isAuthenticated,
    UserEntity? authenticatedUser,
    List<SavedPassengerEntity> ownedSavedPassengers =
        const <SavedPassengerEntity>[],
    Set<int> preservedSnapshotSlotIndices = const <int>{},
  }) {
    final report = validateCheckoutSlotsDetailed(
      passengerBreakdown: passengerBreakdown,
      passengers: passengers,
      isAuthenticated: isAuthenticated,
      authenticatedUser: authenticatedUser,
      ownedSavedPassengers: ownedSavedPassengers,
      preservedSnapshotSlotIndices: preservedSnapshotSlotIndices,
    );
    if (report.primaryFailure != null) {
      return Left<Failure, List<BookingDraftPassengerEntity>>(
        report.primaryFailure!,
      );
    }
    return Right<Failure, List<BookingDraftPassengerEntity>>(
      report.normalizedPassengers,
    );
  }

  /// Validates all seat-occupying passenger slots and collects both the first
  /// overall failure and per-slot validation failures (`slotErrors`).
  static CheckoutSlotsValidationReport validateCheckoutSlotsDetailed({
    required PassengerBreakdown passengerBreakdown,
    required List<BookingDraftPassengerEntity> passengers,
    required bool isAuthenticated,
    UserEntity? authenticatedUser,
    List<SavedPassengerEntity> ownedSavedPassengers =
        const <SavedPassengerEntity>[],
    Set<int> preservedSnapshotSlotIndices = const <int>{},
  }) {
    if (!passengerBreakdown.isValid) {
      return const CheckoutSlotsValidationReport(
        primaryFailure: Failure(
          type: FailureType.validation,
          code: 'invalid_passenger_breakdown',
        ),
      );
    }

    final requiredSlots = passengerBreakdown.seatCount;
    if (passengers.length != requiredSlots) {
      return const CheckoutSlotsValidationReport(
        primaryFailure: Failure(
          type: FailureType.validation,
          code: 'passenger_slot_count_mismatch',
        ),
      );
    }

    if (isAuthenticated && authenticatedUser == null) {
      return const CheckoutSlotsValidationReport(
        primaryFailure: Failure(
          type: FailureType.unauthorized,
          code: 'authentication_required',
        ),
      );
    }

    final savedById = <String, SavedPassengerEntity>{
      for (final sp in ownedSavedPassengers)
        if (sp.id.trim().isNotEmpty) sp.id.trim(): sp,
    };
    final seenIndices = <int>{};
    final seenSavedIds = <String>{};
    final normalized = <BookingDraftPassengerEntity>[];
    final slotErrors = <int, Failure>{};
    Failure? firstFailure;

    for (final slot in passengers) {
      final slotResult = _validateSingleSlot(
        slot: slot,
        requiredSlots: requiredSlots,
        isAuthenticated: isAuthenticated,
        authenticatedUser: authenticatedUser,
        savedById: savedById,
        seenIndices: seenIndices,
        seenSavedIds: seenSavedIds,
        preservedSnapshotSlotIndices: preservedSnapshotSlotIndices,
      );

      slotResult.fold(
        (Failure failure) {
          firstFailure ??= failure;
          final index = slot.passengerGroupIndex;
          if (index >= 1 && index <= requiredSlots) {
            slotErrors.putIfAbsent(index, () => failure);
          }
        },
        normalized.add,
      );
    }

    if (firstFailure != null) {
      return CheckoutSlotsValidationReport(
        primaryFailure: firstFailure,
        slotErrors: Map<int, Failure>.unmodifiable(slotErrors),
      );
    }

    normalized.sort(
      (BookingDraftPassengerEntity a, BookingDraftPassengerEntity b) =>
          a.passengerGroupIndex.compareTo(b.passengerGroupIndex),
    );

    return CheckoutSlotsValidationReport(
      normalizedPassengers: List<BookingDraftPassengerEntity>.unmodifiable(
        normalized,
      ),
    );
  }

  static Either<Failure, BookingDraftPassengerEntity> _validateSingleSlot({
    required BookingDraftPassengerEntity slot,
    required int requiredSlots,
    required bool isAuthenticated,
    required UserEntity? authenticatedUser,
    required Map<String, SavedPassengerEntity> savedById,
    required Set<int> seenIndices,
    required Set<String> seenSavedIds,
    required Set<int> preservedSnapshotSlotIndices,
  }) {
    final index = slot.passengerGroupIndex;
    if (index < 1 ||
        index > PassengerSeatPolicy.maxSeatOccupyingPassengers ||
        index > requiredSlots) {
      return const Left<Failure, BookingDraftPassengerEntity>(
        Failure(
          type: FailureType.validation,
          code: 'invalid_passenger_group_index',
        ),
      );
    }

    if (!seenIndices.add(index)) {
      return const Left<Failure, BookingDraftPassengerEntity>(
        Failure(
          type: FailureType.validation,
          code: 'duplicate_passenger_group_index',
        ),
      );
    }

    final rawSavedId = slot.savedPassengerId?.trim();
    final savedPassengerId = (rawSavedId == null || rawSavedId.isEmpty)
        ? null
        : rawSavedId;

    if (!isAuthenticated) {
      if (savedPassengerId != null) {
        return const Left<Failure, BookingDraftPassengerEntity>(
          Failure(
            type: FailureType.validation,
            code: 'guest_saved_passenger_not_allowed',
          ),
        );
      }

      return validatePassengerFields(
        fullName: slot.fullName,
        mobile: slot.mobile,
        email: slot.email,
      ).map(
        (NormalizedCheckoutPassengerFields validated) =>
            BookingDraftPassengerEntity(
              passengerGroupIndex: index,
              fullName: validated.fullName,
              mobile: validated.mobile,
              email: validated.email,
            ),
      );
    }

    final account = authenticatedUser!;
    if (index == 1) {
      if (savedPassengerId != null) {
        return const Left<Failure, BookingDraftPassengerEntity>(
          Failure(
            type: FailureType.validation,
            code: 'passenger_1_saved_id_not_allowed',
          ),
        );
      }

      final fieldCheck = validatePassengerFields(
        fullName: slot.fullName,
        mobile: slot.mobile,
        email: slot.email,
        enforceNameLengthBounds: false,
      );
      final NormalizedCheckoutPassengerFields? validated = fieldCheck.fold(
        (_) => null,
        (NormalizedCheckoutPassengerFields value) => value,
      );
      if (validated == null) {
        return Left<Failure, BookingDraftPassengerEntity>(
          fieldCheck.fold(
            (Failure f) => f,
            (_) => throw StateError('Unreachable'),
          ),
        );
      }

      final expectedMobile =
          AuthInputNormalizer.normalizeBangladeshMobile(account.mobile) ??
          account.mobile.trim();
      final rawAccountEmail = account.email?.trim() ?? '';
      final expectedEmail = rawAccountEmail.isEmpty
          ? null
          : AuthInputNormalizer.normalizeEmail(rawAccountEmail);

      if (validated.fullName != account.fullName.trim() ||
          validated.mobile != expectedMobile ||
          validated.email != expectedEmail) {
        return const Left<Failure, BookingDraftPassengerEntity>(
          Failure(
            type: FailureType.validation,
            code: 'authenticated_passenger_1_mismatch',
          ),
        );
      }

      return Right<Failure, BookingDraftPassengerEntity>(
        BookingDraftPassengerEntity(
          passengerGroupIndex: index,
          fullName: validated.fullName,
          mobile: validated.mobile,
          email: validated.email,
        ),
      );
    }

    if (savedPassengerId == null) {
      return const Left<Failure, BookingDraftPassengerEntity>(
        Failure(
          type: FailureType.validation,
          code: 'saved_passenger_required',
        ),
      );
    }
    if (!seenSavedIds.add(savedPassengerId)) {
      return const Left<Failure, BookingDraftPassengerEntity>(
        Failure(
          type: FailureType.validation,
          code: 'duplicate_saved_passenger',
        ),
      );
    }

    final matchedSaved = savedById[savedPassengerId];
    if (matchedSaved == null) {
      return const Left<Failure, BookingDraftPassengerEntity>(
        Failure(
          type: FailureType.validation,
          code: 'invalid_saved_passenger_reference',
        ),
      );
    }
    if (matchedSaved.userId.trim() != account.id.trim()) {
      return const Left<Failure, BookingDraftPassengerEntity>(
        Failure(
          type: FailureType.unauthorized,
          code: 'unowned_saved_passenger_reference',
        ),
      );
    }

    final fieldCheck = validatePassengerFields(
      fullName: slot.fullName,
      mobile: slot.mobile,
      email: slot.email,
    );
    final NormalizedCheckoutPassengerFields? validated = fieldCheck.fold(
      (_) => null,
      (NormalizedCheckoutPassengerFields value) => value,
    );
    if (validated == null) {
      return Left<Failure, BookingDraftPassengerEntity>(
        fieldCheck.fold((Failure f) => f, (_) => throw StateError('Unreachable')),
      );
    }

    final expectedSpMobile =
        AuthInputNormalizer.normalizeBangladeshMobile(matchedSaved.mobile) ??
        matchedSaved.mobile.trim();
    final rawSpEmail = matchedSaved.email?.trim() ?? '';
    final expectedSpEmail = rawSpEmail.isEmpty
        ? null
        : AuthInputNormalizer.normalizeEmail(rawSpEmail);

    final isPreservedSnapshot = preservedSnapshotSlotIndices.contains(index);
    if (!isPreservedSnapshot &&
        (validated.fullName != matchedSaved.fullName.trim() ||
            validated.mobile != expectedSpMobile ||
            validated.email != expectedSpEmail)) {
      return const Left<Failure, BookingDraftPassengerEntity>(
        Failure(
          type: FailureType.validation,
          code: 'saved_passenger_mismatch',
        ),
      );
    }

    return Right<Failure, BookingDraftPassengerEntity>(
      BookingDraftPassengerEntity(
        passengerGroupIndex: index,
        fullName: validated.fullName,
        mobile: validated.mobile,
        email: validated.email,
        savedPassengerId: savedPassengerId,
      ),
    );
  }
}
