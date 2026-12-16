import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';
import 'package:jatra_nova/features/booking/domain/validators/passenger_info_validator.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_entity.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';

void main() {
  final now = DateTime.utc(2026, 12, 15, 10, 0);
  final signedInUser = UserEntity(
    id: 'user_rahim',
    fullName: 'Md Rahim Uddin',
    mobile: '+8801711000001',
    email: 'rahim@example.com',
    createdAt: now,
    updatedAt: now,
  );

  final ownedSavedPassenger1 = SavedPassengerEntity(
    id: 'sp_1',
    userId: 'user_rahim',
    fullName: 'Sadia Akter',
    displayName: 'Sadia',
    mobile: '01811111111',
    relationshipLabel: 'spouse',
    createdAt: now,
    updatedAt: now,
  );

  final ownedSavedPassenger2 = SavedPassengerEntity(
    id: 'sp_2',
    userId: 'user_rahim',
    fullName: 'Tanvir Hasan',
    displayName: 'Tanvir',
    mobile: '01911111111',
    email: 'tanvir@example.com',
    relationshipLabel: 'sibling',
    createdAt: now,
    updatedAt: now,
  );

  final unownedSavedPassenger = SavedPassengerEntity(
    id: 'sp_other',
    userId: 'user_karim',
    fullName: 'Karim Family',
    displayName: 'Family',
    mobile: '01611111111',
    relationshipLabel: 'parent',
    createdAt: now,
    updatedAt: now,
  );

  group('PassengerInfoValidator.validatePassengerFields', () {
    test('normalizes required full name, canonical BD mobile, and optional email', () {
      final result = PassengerInfoValidator.validatePassengerFields(
        fullName: '  Nadia Chowdhury  ',
        mobile: '+8801712345678',
        email: '  ',
      );

      expect(result.isRight(), isTrue);
      final normalized = result.getOrElse(() => throw StateError('expected ok'));
      expect(normalized.fullName, 'Nadia Chowdhury');
      expect(normalized.mobile, '01712345678');
      expect(normalized.email, isNull);
    });

    test('validates required/length full name, BD mobile, and optional email', () {
      expect(
        PassengerInfoValidator.validatePassengerFields(
          fullName: 'A',
          mobile: '01712345678',
        ),
        const Left<Failure, NormalizedCheckoutPassengerFields>(
          Failure(type: FailureType.validation, code: 'full_name_too_short'),
        ),
      );

      expect(
        PassengerInfoValidator.validatePassengerFields(
          fullName: 'A' * 81,
          mobile: '01712345678',
        ),
        const Left<Failure, NormalizedCheckoutPassengerFields>(
          Failure(type: FailureType.validation, code: 'full_name_too_long'),
        ),
      );

      expect(
        PassengerInfoValidator.validatePassengerFields(
          fullName: 'Nadia Chowdhury',
          mobile: '12345',
        ),
        const Left<Failure, NormalizedCheckoutPassengerFields>(
          Failure(type: FailureType.validation, code: 'mobile_invalid'),
        ),
      );

      expect(
        PassengerInfoValidator.validatePassengerFields(
          fullName: 'Nadia Chowdhury',
          mobile: '01712345678',
          email: 'invalid-email',
        ),
        const Left<Failure, NormalizedCheckoutPassengerFields>(
          Failure(type: FailureType.validation, code: 'email_invalid'),
        ),
      );
    });
  });

  group('PassengerInfoValidator.validateCheckoutSlots', () {
    test('accepts matching guest slots with separate infant count', () {
      final result = PassengerInfoValidator.validateCheckoutSlots(
        passengerBreakdown: const PassengerBreakdown(
          adults: 2,
          children: 1,
          infants: 1,
        ),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 2,
            fullName: '  Sadia Akter ',
            mobile: '01812345678',
          ),
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Tariq Hasan',
            mobile: '+8801712345678',
            email: ' TARIQ@EXAMPLE.COM ',
          ),
          BookingDraftPassengerEntity(
            passengerGroupIndex: 3,
            fullName: 'Child Hasan',
            mobile: '8801712345678',
          ),
        ],
        isAuthenticated: false,
      );

      expect(result.isRight(), isTrue);
      final normalized = result.getOrElse(() => throw StateError('expected ok'));
      expect(normalized, hasLength(3));
      expect(normalized.map((p) => p.passengerGroupIndex).toList(), <int>[
        1,
        2,
        3,
      ]);
      expect(normalized[0].email, 'tariq@example.com');
      // Guests may share the same canonical mobile number (BK-03).
      expect(normalized[0].mobile, '01712345678');
      expect(normalized[2].mobile, '01712345678');
    });

    test('accepts signed-in Passenger 1 matching account and distinct owned Saved Passengers 2..N', () {
      final result = PassengerInfoValidator.validateCheckoutSlots(
        passengerBreakdown: const PassengerBreakdown(
          adults: 2,
          children: 1,
          infants: 1,
        ),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Md Rahim Uddin',
            mobile: '01711000001',
            email: 'RAHIM@EXAMPLE.COM',
          ),
          BookingDraftPassengerEntity(
            passengerGroupIndex: 2,
            fullName: 'Sadia Akter',
            mobile: '01811111111',
            savedPassengerId: 'sp_1',
          ),
          BookingDraftPassengerEntity(
            passengerGroupIndex: 3,
            fullName: 'Tanvir Hasan',
            mobile: '+8801911111111',
            email: 'TANVIR@EXAMPLE.COM',
            savedPassengerId: 'sp_2',
          ),
        ],
        isAuthenticated: true,
        authenticatedUser: signedInUser,
        ownedSavedPassengers: <SavedPassengerEntity>[
          ownedSavedPassenger1,
          ownedSavedPassenger2,
        ],
      );

      expect(result.isRight(), isTrue);
      final normalized = result.getOrElse(() => throw StateError('expected ok'));
      expect(normalized[0].savedPassengerId, isNull);
      expect(normalized[1].savedPassengerId, 'sp_1');
      expect(normalized[2].savedPassengerId, 'sp_2');
      expect(normalized[2].mobile, '01911111111');
      expect(normalized[2].email, 'tanvir@example.com');
    });

    test('rejects slot count mismatch including extra slot for infant', () {
      final result = PassengerInfoValidator.validateCheckoutSlots(
        passengerBreakdown: const PassengerBreakdown(
          adults: 1,
          children: 0,
          infants: 1,
        ),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Guest Adult',
            mobile: '01712345678',
          ),
          BookingDraftPassengerEntity(
            passengerGroupIndex: 2,
            fullName: 'Baby Infant',
            mobile: '01712345678',
          ),
        ],
        isAuthenticated: false,
      );

      expect(
        result,
        const Left<Failure, List<BookingDraftPassengerEntity>>(
          Failure(
            type: FailureType.validation,
            code: 'passenger_slot_count_mismatch',
          ),
        ),
      );
    });

    test('rejects invalid passengerBreakdown (>4 seats or 0 adults)', () {
      final result = PassengerInfoValidator.validateCheckoutSlots(
        passengerBreakdown: const PassengerBreakdown(adults: 3, children: 2),
        passengers: const <BookingDraftPassengerEntity>[],
        isAuthenticated: false,
      );

      expect(
        result,
        const Left<Failure, List<BookingDraftPassengerEntity>>(
          Failure(
            type: FailureType.validation,
            code: 'invalid_passenger_breakdown',
          ),
        ),
      );
    });

    test('rejects missing required full name or mobile number', () {
      final missingName = PassengerInfoValidator.validateCheckoutSlots(
        passengerBreakdown: const PassengerBreakdown(adults: 1),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: '   ',
            mobile: '01712345678',
          ),
        ],
        isAuthenticated: false,
      );
      expect(
        missingName,
        const Left<Failure, List<BookingDraftPassengerEntity>>(
          Failure(type: FailureType.validation, code: 'full_name_required'),
        ),
      );

      final missingMobile = PassengerInfoValidator.validateCheckoutSlots(
        passengerBreakdown: const PassengerBreakdown(adults: 1),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Guest User',
            mobile: '',
          ),
        ],
        isAuthenticated: false,
      );
      expect(
        missingMobile,
        const Left<Failure, List<BookingDraftPassengerEntity>>(
          Failure(type: FailureType.validation, code: 'mobile_required'),
        ),
      );
    });

    test('rejects invalid and duplicate passengerGroupIndex values', () {
      final outOfBounds = PassengerInfoValidator.validateCheckoutSlots(
        passengerBreakdown: const PassengerBreakdown(adults: 1),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 0,
            fullName: 'Guest User',
            mobile: '01712345678',
          ),
        ],
        isAuthenticated: false,
      );
      expect(
        outOfBounds,
        const Left<Failure, List<BookingDraftPassengerEntity>>(
          Failure(
            type: FailureType.validation,
            code: 'invalid_passenger_group_index',
          ),
        ),
      );

      final aboveFour = PassengerInfoValidator.validateCheckoutSlots(
        passengerBreakdown: const PassengerBreakdown(adults: 4),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Passenger One',
            mobile: '01712345671',
          ),
          BookingDraftPassengerEntity(
            passengerGroupIndex: 2,
            fullName: 'Passenger Two',
            mobile: '01712345672',
          ),
          BookingDraftPassengerEntity(
            passengerGroupIndex: 3,
            fullName: 'Passenger Three',
            mobile: '01712345673',
          ),
          BookingDraftPassengerEntity(
            passengerGroupIndex: 5,
            fullName: 'Passenger Five',
            mobile: '01712345675',
          ),
        ],
        isAuthenticated: false,
      );
      expect(
        aboveFour,
        const Left<Failure, List<BookingDraftPassengerEntity>>(
          Failure(
            type: FailureType.validation,
            code: 'invalid_passenger_group_index',
          ),
        ),
      );

      final duplicate = PassengerInfoValidator.validateCheckoutSlots(
        passengerBreakdown: const PassengerBreakdown(adults: 2),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Passenger One',
            mobile: '01712345671',
          ),
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Passenger Duplicate',
            mobile: '01712345672',
          ),
        ],
        isAuthenticated: false,
      );
      expect(
        duplicate,
        const Left<Failure, List<BookingDraftPassengerEntity>>(
          Failure(
            type: FailureType.validation,
            code: 'duplicate_passenger_group_index',
          ),
        ),
      );
    });

    test('rejects duplicate savedPassengerId or missing savedPassengerId for signed-in slots 2..N', () {
      final duplicateSaved = PassengerInfoValidator.validateCheckoutSlots(
        passengerBreakdown: const PassengerBreakdown(adults: 3),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Md Rahim Uddin',
            mobile: '01711000001',
            email: 'rahim@example.com',
          ),
          BookingDraftPassengerEntity(
            passengerGroupIndex: 2,
            fullName: 'Sadia Akter',
            mobile: '01811111111',
            savedPassengerId: 'sp_1',
          ),
          BookingDraftPassengerEntity(
            passengerGroupIndex: 3,
            fullName: 'Sadia Clone',
            mobile: '01811111112',
            savedPassengerId: 'sp_1',
          ),
        ],
        isAuthenticated: true,
        authenticatedUser: signedInUser,
        ownedSavedPassengers: <SavedPassengerEntity>[ownedSavedPassenger1],
      );
      expect(
        duplicateSaved,
        const Left<Failure, List<BookingDraftPassengerEntity>>(
          Failure(type: FailureType.validation, code: 'duplicate_saved_passenger'),
        ),
      );

      final missingSavedIdWithBlankSlot =
          PassengerInfoValidator.validateCheckoutSlots(
            passengerBreakdown: const PassengerBreakdown(adults: 2),
            passengers: const <BookingDraftPassengerEntity>[
              BookingDraftPassengerEntity(
                passengerGroupIndex: 1,
                fullName: 'Md Rahim Uddin',
                mobile: '01711000001',
                email: 'rahim@example.com',
              ),
              BookingDraftPassengerEntity(
                passengerGroupIndex: 2,
                fullName: '',
                mobile: '',
              ),
            ],
            isAuthenticated: true,
            authenticatedUser: signedInUser,
          );
      expect(
        missingSavedIdWithBlankSlot,
        const Left<Failure, List<BookingDraftPassengerEntity>>(
          Failure(type: FailureType.validation, code: 'saved_passenger_required'),
        ),
      );

      final missingSavedIdManualEntry =
          PassengerInfoValidator.validateCheckoutSlots(
            passengerBreakdown: const PassengerBreakdown(adults: 2),
            passengers: const <BookingDraftPassengerEntity>[
              BookingDraftPassengerEntity(
                passengerGroupIndex: 1,
                fullName: 'Md Rahim Uddin',
                mobile: '01711000001',
                email: 'rahim@example.com',
              ),
              BookingDraftPassengerEntity(
                passengerGroupIndex: 2,
                fullName: 'Manual Extra',
                mobile: '01811111111',
              ),
            ],
            isAuthenticated: true,
            authenticatedUser: signedInUser,
          );
      expect(
        missingSavedIdManualEntry,
        const Left<Failure, List<BookingDraftPassengerEntity>>(
          Failure(type: FailureType.validation, code: 'saved_passenger_required'),
        ),
      );
    });

    test('rejects invalid, unowned, or mismatched Saved Passenger references on signed-in slots 2..N', () {
      final invalidRef = PassengerInfoValidator.validateCheckoutSlots(
        passengerBreakdown: const PassengerBreakdown(adults: 2),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Md Rahim Uddin',
            mobile: '01711000001',
            email: 'rahim@example.com',
          ),
          BookingDraftPassengerEntity(
            passengerGroupIndex: 2,
            fullName: 'Missing Profile',
            mobile: '01811111111',
            savedPassengerId: 'sp_missing',
          ),
        ],
        isAuthenticated: true,
        authenticatedUser: signedInUser,
        ownedSavedPassengers: <SavedPassengerEntity>[ownedSavedPassenger1],
      );
      expect(
        invalidRef,
        const Left<Failure, List<BookingDraftPassengerEntity>>(
          Failure(
            type: FailureType.validation,
            code: 'invalid_saved_passenger_reference',
          ),
        ),
      );

      final unownedRef = PassengerInfoValidator.validateCheckoutSlots(
        passengerBreakdown: const PassengerBreakdown(adults: 2),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Md Rahim Uddin',
            mobile: '01711000001',
            email: 'rahim@example.com',
          ),
          BookingDraftPassengerEntity(
            passengerGroupIndex: 2,
            fullName: 'Karim Family',
            mobile: '01611111111',
            savedPassengerId: 'sp_other',
          ),
        ],
        isAuthenticated: true,
        authenticatedUser: signedInUser,
        ownedSavedPassengers: <SavedPassengerEntity>[
          ownedSavedPassenger1,
          unownedSavedPassenger,
        ],
      );
      expect(
        unownedRef,
        const Left<Failure, List<BookingDraftPassengerEntity>>(
          Failure(
            type: FailureType.unauthorized,
            code: 'unowned_saved_passenger_reference',
          ),
        ),
      );

      final mismatchedSnapshot = PassengerInfoValidator.validateCheckoutSlots(
        passengerBreakdown: const PassengerBreakdown(adults: 2),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Md Rahim Uddin',
            mobile: '01711000001',
            email: 'rahim@example.com',
          ),
          BookingDraftPassengerEntity(
            passengerGroupIndex: 2,
            fullName: 'Tampered Name',
            mobile: '01811111111',
            savedPassengerId: 'sp_1',
          ),
        ],
        isAuthenticated: true,
        authenticatedUser: signedInUser,
        ownedSavedPassengers: <SavedPassengerEntity>[ownedSavedPassenger1],
      );
      expect(
        mismatchedSnapshot,
        const Left<Failure, List<BookingDraftPassengerEntity>>(
          Failure(
            type: FailureType.validation,
            code: 'saved_passenger_mismatch',
          ),
        ),
      );
    });

    test('accepts read-only signed-in Passenger 1 even with a 1-char registered name', () {
      final shortNameUser = UserEntity(
        id: 'user_short',
        fullName: 'R',
        mobile: '01711000009',
        createdAt: now,
        updatedAt: now,
      );

      final result = PassengerInfoValidator.validateCheckoutSlots(
        passengerBreakdown: const PassengerBreakdown(adults: 1),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'R',
            mobile: '01711000009',
          ),
        ],
        isAuthenticated: true,
        authenticatedUser: shortNameUser,
      );

      expect(result.isRight(), isTrue);
    });

    test('rejects guest savedPassengerId references', () {
      final result = PassengerInfoValidator.validateCheckoutSlots(
        passengerBreakdown: const PassengerBreakdown(adults: 1),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Guest Passenger',
            mobile: '01712345678',
            savedPassengerId: 'sp_1',
          ),
        ],
        isAuthenticated: false,
      );
      expect(
        result,
        const Left<Failure, List<BookingDraftPassengerEntity>>(
          Failure(
            type: FailureType.validation,
            code: 'guest_saved_passenger_not_allowed',
          ),
        ),
      );
    });

    test('rejects signed-in Passenger 1 mismatch or non-null savedPassengerId', () {
      final mismatch = PassengerInfoValidator.validateCheckoutSlots(
        passengerBreakdown: const PassengerBreakdown(adults: 1),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Edited Name',
            mobile: '01711000001',
            email: 'rahim@example.com',
          ),
        ],
        isAuthenticated: true,
        authenticatedUser: signedInUser,
      );
      expect(
        mismatch,
        const Left<Failure, List<BookingDraftPassengerEntity>>(
          Failure(
            type: FailureType.validation,
            code: 'authenticated_passenger_1_mismatch',
          ),
        ),
      );

      final savedIdOnP1 = PassengerInfoValidator.validateCheckoutSlots(
        passengerBreakdown: const PassengerBreakdown(adults: 1),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Md Rahim Uddin',
            mobile: '01711000001',
            email: 'rahim@example.com',
            savedPassengerId: 'sp_1',
          ),
        ],
        isAuthenticated: true,
        authenticatedUser: signedInUser,
      );
      expect(
        savedIdOnP1,
        const Left<Failure, List<BookingDraftPassengerEntity>>(
          Failure(
            type: FailureType.validation,
            code: 'passenger_1_saved_id_not_allowed',
          ),
        ),
      );
    });

    test('enforces fixed slot count for max 4 adult+child passengers while excluding infants', () {
      final result = PassengerInfoValidator.validateCheckoutSlots(
        passengerBreakdown: const PassengerBreakdown(
          adults: 2,
          children: 2,
          infants: 2,
        ),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Adult One',
            mobile: '01711111111',
          ),
          BookingDraftPassengerEntity(
            passengerGroupIndex: 2,
            fullName: 'Adult Two',
            mobile: '01711111111',
          ),
          BookingDraftPassengerEntity(
            passengerGroupIndex: 3,
            fullName: 'Child One',
            mobile: '01711111111',
          ),
          BookingDraftPassengerEntity(
            passengerGroupIndex: 4,
            fullName: 'Child Two',
            mobile: '01711111111',
          ),
        ],
        isAuthenticated: false,
      );

      expect(result.isRight(), isTrue);
      expect(
        result.getOrElse(() => throw StateError('expected ok')),
        hasLength(4),
      );
    });

    test('rejects authenticated checkout when authenticatedUser is null', () {
      final result = PassengerInfoValidator.validateCheckoutSlots(
        passengerBreakdown: const PassengerBreakdown(adults: 1),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Md Rahim Uddin',
            mobile: '01711000001',
          ),
        ],
        isAuthenticated: true,
      );

      expect(
        result,
        const Left<Failure, List<BookingDraftPassengerEntity>>(
          Failure(
            type: FailureType.unauthorized,
            code: 'authentication_required',
          ),
        ),
      );
    });

    test('preserves valid captured draft snapshot when owned Saved Passenger was later edited, while still enforcing ownership and uniqueness', () {
      final editedSavedPassenger = SavedPassengerEntity(
        id: 'sp_1',
        userId: 'user_rahim',
        fullName: 'Sadia Rahman',
        displayName: 'Sadia',
        mobile: '01899999999',
        email: 'edited@example.com',
        createdAt: now,
        updatedAt: now,
      );

      // Preserved snapshot (index 2 in preservedSnapshotSlotIndices) succeeds
      // with pre-edit fields even though editedSavedPassenger changed later.
      final validPreserved = PassengerInfoValidator.validateCheckoutSlots(
        passengerBreakdown: const PassengerBreakdown(adults: 2),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Md Rahim Uddin',
            mobile: '01711000001',
            email: 'rahim@example.com',
          ),
          BookingDraftPassengerEntity(
            passengerGroupIndex: 2,
            fullName: 'Sadia Akter',
            mobile: '01811111111',
            savedPassengerId: 'sp_1',
          ),
        ],
        isAuthenticated: true,
        authenticatedUser: signedInUser,
        ownedSavedPassengers: <SavedPassengerEntity>[editedSavedPassenger],
        preservedSnapshotSlotIndices: const <int>{2},
      );
      expect(validPreserved.isRight(), isTrue);
      final normalized = validPreserved.getOrElse(
        () => throw StateError('expected ok'),
      );
      expect(normalized[1].fullName, 'Sadia Akter');
      expect(normalized[1].mobile, '01811111111');
      expect(normalized[1].savedPassengerId, 'sp_1');

      // Deleted reference still fails even when marked as preserved snapshot.
      final deletedRef = PassengerInfoValidator.validateCheckoutSlots(
        passengerBreakdown: const PassengerBreakdown(adults: 2),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Md Rahim Uddin',
            mobile: '01711000001',
            email: 'rahim@example.com',
          ),
          BookingDraftPassengerEntity(
            passengerGroupIndex: 2,
            fullName: 'Sadia Akter',
            mobile: '01811111111',
            savedPassengerId: 'sp_1',
          ),
        ],
        isAuthenticated: true,
        authenticatedUser: signedInUser,
        ownedSavedPassengers: const <SavedPassengerEntity>[],
        preservedSnapshotSlotIndices: const <int>{2},
      );
      expect(
        deletedRef,
        const Left<Failure, List<BookingDraftPassengerEntity>>(
          Failure(
            type: FailureType.validation,
            code: 'invalid_saved_passenger_reference',
          ),
        ),
      );

      // Unowned reference still fails unauthorized even with preserved flag.
      final unownedRef = PassengerInfoValidator.validateCheckoutSlots(
        passengerBreakdown: const PassengerBreakdown(adults: 2),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Md Rahim Uddin',
            mobile: '01711000001',
            email: 'rahim@example.com',
          ),
          BookingDraftPassengerEntity(
            passengerGroupIndex: 2,
            fullName: 'Karim Family',
            mobile: '01611111111',
            savedPassengerId: 'sp_other',
          ),
        ],
        isAuthenticated: true,
        authenticatedUser: signedInUser,
        ownedSavedPassengers: <SavedPassengerEntity>[unownedSavedPassenger],
        preservedSnapshotSlotIndices: const <int>{2},
      );
      expect(
        unownedRef,
        const Left<Failure, List<BookingDraftPassengerEntity>>(
          Failure(
            type: FailureType.unauthorized,
            code: 'unowned_saved_passenger_reference',
          ),
        ),
      );

      // Duplicate savedPassengerId still fails even with preserved flag.
      final duplicateRef = PassengerInfoValidator.validateCheckoutSlots(
        passengerBreakdown: const PassengerBreakdown(adults: 3),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Md Rahim Uddin',
            mobile: '01711000001',
            email: 'rahim@example.com',
          ),
          BookingDraftPassengerEntity(
            passengerGroupIndex: 2,
            fullName: 'Sadia Akter',
            mobile: '01811111111',
            savedPassengerId: 'sp_1',
          ),
          BookingDraftPassengerEntity(
            passengerGroupIndex: 3,
            fullName: 'Sadia Akter',
            mobile: '01811111111',
            savedPassengerId: 'sp_1',
          ),
        ],
        isAuthenticated: true,
        authenticatedUser: signedInUser,
        ownedSavedPassengers: <SavedPassengerEntity>[editedSavedPassenger],
        preservedSnapshotSlotIndices: const <int>{2, 3},
      );
      expect(
        duplicateRef,
        const Left<Failure, List<BookingDraftPassengerEntity>>(
          Failure(
            type: FailureType.validation,
            code: 'duplicate_saved_passenger',
          ),
        ),
      );
    });
  });
}
