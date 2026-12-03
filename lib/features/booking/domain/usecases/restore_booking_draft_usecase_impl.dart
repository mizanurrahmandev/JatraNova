import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/seat_hold_owner.dart';
import 'package:jatra_nova/features/booking/domain/repositories/i_booking_draft_repository.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_hold_owner_provider.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_handle_booking_auth_to_guest_transition_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_restore_booking_draft_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_verify_seat_holds_usecase.dart';

@Injectable(as: IRestoreBookingDraftUsecase)
class RestoreBookingDraftUsecaseImpl implements IRestoreBookingDraftUsecase {
  RestoreBookingDraftUsecaseImpl(
    this._draftRepository,
    this._holdOwnerProvider,
    this._verifySeatHoldsUsecase,
    this._authToGuestTransitionUsecase,
    this._clock,
  );

  final IBookingDraftRepository _draftRepository;
  final IBookingHoldOwnerProvider _holdOwnerProvider;
  final IVerifySeatHoldsUsecase _verifySeatHoldsUsecase;
  final IHandleBookingAuthToGuestTransitionUsecase
  _authToGuestTransitionUsecase;
  final IBookingClock _clock;

  @override
  Future<Either<Failure, BookingDraftRestoreResult>> call() async {
    final draftResult = await _draftRepository.getDraft();
    final Option<BookingDraftEntity?> loadedOption = draftResult.fold(
      (_) => const None<BookingDraftEntity?>(),
      Some<BookingDraftEntity?>.new,
    );
    if (loadedOption.isNone()) {
      return Left<Failure, BookingDraftRestoreResult>(
        draftResult.fold((f) => f, (_) => throw StateError('Unreachable')),
      );
    }

    final draft = loadedOption.getOrElse(() => null);
    if (draft == null) {
      return const Right<Failure, BookingDraftRestoreResult>(
        BookingDraftRestoreResult.noDraft(),
      );
    }

    final currentOwner = _holdOwnerProvider.resolveOwnerForRead();
    final draftOwner = draft.ownerContext;

    // 1. Authenticated draft when session is now guest (logout / expiry).
    if (draftOwner != null && draftOwner.isAuthenticated) {
      if (currentOwner == null || currentOwner.isGuest) {
        final transitionResult = await _authToGuestTransitionUsecase(
          draft: draft,
          previousAuthenticatedUserId: draftOwner.userId,
        );
        return transitionResult.map(
          (AuthToGuestTransitionResult t) => BookingDraftRestoreResult(
            status: BookingDraftRestoreStatus
                .transitionedToGuestRequiresSeatSelection,
            draft: t.draft,
            releasedPreviousHolds: t.releasedAuthenticatedHolds,
            releaseFailure: t.releaseFailure,
          ),
        );
      }

      // Different authenticated account signed in -> clear prior account PII.
      if (currentOwner.userId != draftOwner.userId) {
        final clearRes = await _draftRepository.clearDraft();
        return clearRes.map((_) => const BookingDraftRestoreResult.noDraft());
      }
    }

    // 2. Guest draft when caller is now authenticated -> switch ownership, clear guest holds.
    if (draftOwner != null &&
        draftOwner.isGuest &&
        currentOwner != null &&
        currentOwner.isAuthenticated) {
      return _persistClearedSeats(
        draft: draft,
        nextOwner: BookingDraftOwnerContext.fromSeatHoldOwner(currentOwner),
        holdValidationFailure: const Failure(
          type: FailureType.conflict,
          code: 'hold_ownership_conflict',
        ),
      );
    }

    // 3. No selected seats yet -> preserve draft without hold-expiry error.
    if (!draft.hasSelectedSeats) {
      return Right<Failure, BookingDraftRestoreResult>(
        BookingDraftRestoreResult(
          status: BookingDraftRestoreStatus.restoredWithoutHolds,
          draft: draft,
        ),
      );
    }

    // 4. Ownership verification for missing or mismatched guest/auth owner context.
    final bool ownerMatches = _doesOwnerMatch(
      draftOwner: draftOwner,
      currentOwner: currentOwner,
    );
    if (!ownerMatches) {
      return _persistClearedSeats(
        draft: draft,
        nextOwner: currentOwner != null
            ? BookingDraftOwnerContext.fromSeatHoldOwner(currentOwner)
            : null,
        holdValidationFailure: const Failure(
          type: FailureType.holdExpired,
          code: 'hold_expired',
        ),
      );
    }

    // 5. Require complete seat selection across all journey legs before verifying SQLite.
    if (!draft.hasCompleteSeatSelectionForHolds) {
      return _persistClearedSeats(
        draft: draft,
        holdValidationFailure: const Failure(
          type: FailureType.holdExpired,
          code: 'incomplete_seat_selection',
        ),
      );
    }

    // 5. Verify every seat in SQLite as single source of truth (never trust cached expiry).
    final verifyResult = await _verifySeatHoldsUsecase(
      seatsByTrip: draft.seatsByTrip,
    );
    final DateTime? authoritativeExpiry = verifyResult.fold(
      (_) => null,
      (DateTime expiry) => expiry,
    );
    if (authoritativeExpiry == null) {
      final failure = verifyResult.fold(
        (f) => f,
        (_) => throw StateError('Unreachable'),
      );
      return _persistClearedSeats(draft: draft, holdValidationFailure: failure);
    }

    // 6. All holds verified active -> sync authoritative SQLite expiry and restore.
    final syncedDraft = draft.copyWith(
      cachedHoldExpiry: () => authoritativeExpiry.toUtc(),
      updatedAt: _nowUtc(),
    );
    final updateResult = await _draftRepository.updateDraft(syncedDraft);
    return updateResult.map(
      (BookingDraftEntity savedDraft) => BookingDraftRestoreResult(
        status: BookingDraftRestoreStatus.restoredWithActiveHolds,
        draft: savedDraft,
        authoritativeHoldExpiry: authoritativeExpiry.toUtc(),
      ),
    );
  }

  bool _doesOwnerMatch({
    required BookingDraftOwnerContext? draftOwner,
    required SeatHoldOwner? currentOwner,
  }) {
    if (draftOwner == null || currentOwner == null) {
      return false;
    }
    if (draftOwner.isAuthenticated && currentOwner.isAuthenticated) {
      return draftOwner.userId == currentOwner.userId;
    }
    if (draftOwner.isGuest && currentOwner.isGuest) {
      return draftOwner.guestSessionId == currentOwner.guestSessionId;
    }
    return false;
  }

  Future<Either<Failure, BookingDraftRestoreResult>> _persistClearedSeats({
    required BookingDraftEntity draft,
    BookingDraftOwnerContext? nextOwner,
    required Failure holdValidationFailure,
  }) async {
    final clearedDraft = draft.clearedSeatSelection(
      updatedAt: _nowUtc(),
      ownerContext: nextOwner != null ? () => nextOwner : null,
    );
    final saveResult = await _draftRepository.updateDraft(clearedDraft);
    return saveResult.map(
      (BookingDraftEntity savedDraft) => BookingDraftRestoreResult(
        status: BookingDraftRestoreStatus.restoredWithoutHolds,
        draft: savedDraft,
        holdValidationFailure: holdValidationFailure,
      ),
    );
  }

  DateTime _nowUtc() =>
      DateTime.fromMillisecondsSinceEpoch(_clock.nowUtcMs(), isUtc: true);
}
