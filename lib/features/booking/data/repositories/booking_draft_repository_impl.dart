import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/data/datasources/booking_draft_local_datasource.dart';
import 'package:jatra_nova/features/booking/data/models/booking_draft_model.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';
import 'package:jatra_nova/features/booking/domain/repositories/i_booking_draft_repository.dart';

@LazySingleton(as: IBookingDraftRepository)
class BookingDraftRepositoryImpl implements IBookingDraftRepository {
  BookingDraftRepositoryImpl(this._localDataSource);

  final IBookingDraftLocalDataSource _localDataSource;

  @override
  Future<Either<Failure, BookingDraftEntity?>> getDraft() async {
    try {
      final draft = await _localDataSource.readDraft();
      return Right<Failure, BookingDraftEntity?>(draft);
    } on BookingDraftFormatException {
      return const Left<Failure, BookingDraftEntity?>(
        Failure(type: FailureType.validation, code: 'booking_draft_corrupted'),
      );
    } catch (_) {
      return const Left<Failure, BookingDraftEntity?>(
        Failure(
          type: FailureType.database,
          code: 'booking_draft_storage_failed',
        ),
      );
    }
  }

  @override
  Future<Either<Failure, BookingDraftEntity>> saveDraft(
    BookingDraftEntity draft,
  ) => _writeValidatedDraft(draft);

  @override
  Future<Either<Failure, BookingDraftEntity>> updateDraft(
    BookingDraftEntity draft,
  ) => _writeValidatedDraft(draft);

  Future<Either<Failure, BookingDraftEntity>> _writeValidatedDraft(
    BookingDraftEntity draft,
  ) async {
    final validationError = _validateDraft(draft);
    if (validationError != null) {
      return Left<Failure, BookingDraftEntity>(validationError);
    }

    try {
      final stored = await _localDataSource.writeDraft(draft);
      return Right<Failure, BookingDraftEntity>(stored);
    } catch (_) {
      return const Left<Failure, BookingDraftEntity>(
        Failure(
          type: FailureType.database,
          code: 'booking_draft_storage_failed',
        ),
      );
    }
  }

  @override
  Future<Either<Failure, Unit>> clearDraft() async {
    try {
      await _localDataSource.clearDraft();
      return const Right<Failure, Unit>(unit);
    } catch (_) {
      return const Left<Failure, Unit>(
        Failure(
          type: FailureType.database,
          code: 'booking_draft_storage_failed',
        ),
      );
    }
  }

  Failure? _validateDraft(BookingDraftEntity draft) {
    if (draft.schemaVersion != BookingDraftEntity.currentSchemaVersion) {
      return const Failure(
        type: FailureType.validation,
        code: 'booking_draft_invalid',
      );
    }
    final leg1Trip = draft.leg1TripId.trim();
    if (leg1Trip.isEmpty) {
      return const Failure(type: FailureType.validation, code: 'invalid_trip');
    }
    if (draft.isConnecting) {
      final leg2Trip = draft.leg2TripId?.trim() ?? '';
      if (leg2Trip.isEmpty || leg2Trip == leg1Trip) {
        return const Failure(
          type: FailureType.validation,
          code: 'invalid_connecting_journey',
        );
      }
    } else if (draft.leg2SelectedSeatIds.isNotEmpty ||
        (draft.leg2TripId != null && draft.leg2TripId!.trim().isNotEmpty)) {
      return const Failure(
        type: FailureType.validation,
        code: 'booking_draft_invalid',
      );
    }

    if (!draft.passengerBreakdown.isValid) {
      return const Failure(
        type: FailureType.validation,
        code: 'invalid_passenger_breakdown',
      );
    }

    if (!_areValidSeatIds(draft.leg1SelectedSeatIds, draft.seatCount) ||
        !_areValidSeatIds(draft.leg2SelectedSeatIds, draft.seatCount)) {
      return const Failure(
        type: FailureType.validation,
        code: 'invalid_seat_selection',
      );
    }

    final seenSlots = <int>{};
    for (final passenger in draft.passengers) {
      if (passenger.passengerGroupIndex < 1 ||
          passenger.passengerGroupIndex > draft.seatCount ||
          !seenSlots.add(passenger.passengerGroupIndex)) {
        return const Failure(
          type: FailureType.validation,
          code: 'invalid_passenger_slot',
        );
      }
    }

    final owner = draft.ownerContext;
    if (owner != null) {
      if (owner.toSeatHoldOwner() == null) {
        return const Failure(
          type: FailureType.validation,
          code: 'invalid_draft_owner',
        );
      }
      if (owner.isGuest &&
          draft.passengers.any(
            (BookingDraftPassengerEntity p) =>
                p.savedPassengerId != null &&
                p.savedPassengerId!.trim().isNotEmpty,
          )) {
        return const Failure(
          type: FailureType.validation,
          code: 'guest_cannot_reference_saved_passengers',
        );
      }
    }

    return null;
  }

  bool _areValidSeatIds(List<String> seatIds, int maxSeats) {
    if (seatIds.length > maxSeats) {
      return false;
    }
    final seen = <String>{};
    for (final rawId in seatIds) {
      final trimmed = rawId.trim();
      if (trimmed.isEmpty || !seen.add(trimmed)) {
        return false;
      }
    }
    return true;
  }
}
