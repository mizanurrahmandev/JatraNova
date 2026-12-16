import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_hold_owner_provider.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_clear_booking_draft_usecase.dart';
import 'package:jatra_nova/features/booking/domain/validators/seat_hold_input_validator.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_entities.dart';
import 'package:jatra_nova/features/payment/domain/repositories/i_demo_payment_repository.dart';
import 'package:jatra_nova/features/payment/domain/usecases/i_execute_demo_payment_usecase.dart';

@LazySingleton(as: IExecuteDemoPaymentUsecase)
class ExecuteDemoPaymentUsecaseImpl implements IExecuteDemoPaymentUsecase {
  ExecuteDemoPaymentUsecaseImpl(
    this._paymentRepository,
    this._holdOwnerProvider,
    this._clearBookingDraftUsecase,
  );

  final IDemoPaymentRepository _paymentRepository;
  final IBookingHoldOwnerProvider _holdOwnerProvider;
  final IClearBookingDraftUsecase _clearBookingDraftUsecase;

  @override
  Future<Either<Failure, DemoPaymentResult>> call({
    required DemoPaymentAttemptRequest request,
    required String languageCode,
  }) async {
    final validationFailure = _validateRequest(request);
    if (validationFailure != null) {
      return Left<Failure, DemoPaymentResult>(validationFailure);
    }

    final owner = _holdOwnerProvider.resolveOwnerForRead();
    if (owner == null) {
      return const Left<Failure, DemoPaymentResult>(
        Failure(type: FailureType.holdExpired, code: 'hold_expired'),
      );
    }

    if (owner.isGuest) {
      for (final p in request.passengers) {
        if (p.savedPassengerId != null &&
            p.savedPassengerId!.trim().isNotEmpty) {
          return const Left<Failure, DemoPaymentResult>(
            Failure(
              type: FailureType.validation,
              code: 'guest_saved_passenger_not_allowed',
            ),
          );
        }
      }
    } else {
      final seenSavedIds = <String>{};
      for (final p in request.passengers) {
        final savedId = p.savedPassengerId?.trim();
        if (p.passengerGroupIndex == 1) {
          if (savedId != null && savedId.isNotEmpty) {
            return const Left<Failure, DemoPaymentResult>(
              Failure(
                type: FailureType.validation,
                code: 'passenger_1_saved_id_not_allowed',
              ),
            );
          }
        } else {
          if (savedId == null || savedId.isEmpty) {
            return const Left<Failure, DemoPaymentResult>(
              Failure(
                type: FailureType.validation,
                code: 'saved_passenger_required',
              ),
            );
          }
          if (!seenSavedIds.add(savedId)) {
            return const Left<Failure, DemoPaymentResult>(
              Failure(
                type: FailureType.validation,
                code: 'duplicate_saved_passenger',
              ),
            );
          }
        }
      }
    }

    final result = await _paymentRepository.executeDemoPayment(
      request: request,
      owner: owner,
      languageCode: languageCode,
    );

    // Clear persistent Booking Draft only after SQLite atomic confirmation
    // succeeds; retain draft on failed/cancelled attempts for safe retry.
    return await result.fold(
      (Failure failure) async => Left<Failure, DemoPaymentResult>(failure),
      (DemoPaymentResult paymentResult) async {
        if (paymentResult.isConfirmed) {
          await _clearBookingDraftUsecase();
        }
        return Right<Failure, DemoPaymentResult>(paymentResult);
      },
    );
  }

  Failure? _validateRequest(DemoPaymentAttemptRequest request) {
    if (request.bookingId.trim().isEmpty ||
        request.idempotencyKey.trim().isEmpty ||
        request.leg1TripId.trim().isEmpty ||
        request.expectedTotalAmountMinor < 0) {
      return const Failure(
        type: FailureType.validation,
        code: 'demo_payment_invalid_args',
      );
    }
    if (!request.passengerBreakdown.isValid) {
      return const Failure(
        type: FailureType.validation,
        code: 'invalid_passenger_breakdown',
      );
    }
    if (request.isConnecting) {
      final leg2 = request.leg2TripId?.trim();
      if (leg2 == null || leg2.isEmpty || leg2 == request.leg1TripId.trim()) {
        return const Failure(
          type: FailureType.validation,
          code: 'demo_payment_invalid_args',
        );
      }
    } else {
      if ((request.leg2TripId?.trim().isNotEmpty ?? false) ||
          request.leg2SelectedSeatIds.isNotEmpty) {
        return const Failure(
          type: FailureType.validation,
          code: 'demo_payment_invalid_args',
        );
      }
    }

    final leg1Valid = SeatHoldInputValidator.normalizeAndValidateSeatIds(
      request.leg1SelectedSeatIds,
    );
    if (leg1Valid.isLeft() ||
        request.leg1SelectedSeatIds.length != request.seatCount) {
      return const Failure(
        type: FailureType.validation,
        code: 'demo_payment_invalid_args',
      );
    }
    if (request.isConnecting) {
      final leg2Valid = SeatHoldInputValidator.normalizeAndValidateSeatIds(
        request.leg2SelectedSeatIds,
      );
      if (leg2Valid.isLeft() ||
          request.leg2SelectedSeatIds.length != request.seatCount) {
        return const Failure(
          type: FailureType.validation,
          code: 'demo_payment_invalid_args',
        );
      }
    }

    if (request.passengers.length != request.seatCount) {
      return const Failure(
        type: FailureType.validation,
        code: 'demo_payment_invalid_args',
      );
    }
    final seenIndices = <int>{};
    for (final p in request.passengers) {
      if (p.passengerGroupIndex < 1 ||
          p.passengerGroupIndex > request.seatCount ||
          !seenIndices.add(p.passengerGroupIndex)) {
        return const Failure(
          type: FailureType.validation,
          code: 'demo_payment_invalid_args',
        );
      }
      if (p.fullName.trim().isEmpty || p.mobile.trim().isEmpty) {
        return const Failure(
          type: FailureType.validation,
          code: 'passenger_info_required',
        );
      }
    }
    return null;
  }
}
