import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/seat_hold_owner.dart';
import 'package:jatra_nova/features/booking/domain/repositories/i_booking_draft_repository.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_hold_owner_provider.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_handle_booking_auth_to_guest_transition_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_release_seat_holds_usecase.dart';

@Injectable(as: IHandleBookingAuthToGuestTransitionUsecase)
class HandleBookingAuthToGuestTransitionUsecaseImpl
    implements IHandleBookingAuthToGuestTransitionUsecase {
  HandleBookingAuthToGuestTransitionUsecaseImpl(
    this._releaseSeatHoldsUsecase,
    this._holdOwnerProvider,
    this._draftRepository,
    this._clock,
  );

  final IReleaseSeatHoldsUsecase _releaseSeatHoldsUsecase;
  final IBookingHoldOwnerProvider _holdOwnerProvider;
  final IBookingDraftRepository _draftRepository;
  final IBookingClock _clock;

  @override
  Future<Either<Failure, AuthToGuestTransitionResult>> call({
    required BookingDraftEntity draft,
    String? previousAuthenticatedUserId,
  }) async {
    final resolvedPreviousUserId =
        _nonEmpty(previousAuthenticatedUserId) ??
        (draft.ownerContext?.isAuthenticated == true
            ? _nonEmpty(draft.ownerContext?.userId)
            : null);

    var releasedAuthenticatedHolds = true;
    Failure? releaseFailure;

    final targets = draft.tripReleaseTargets;
    if (targets.isNotEmpty && resolvedPreviousUserId != null) {
      final releaseResult = await _releaseSeatHoldsUsecase
          .releaseAuthenticatedHoldsOnTransition(
            targets: targets,
            previousUserId: resolvedPreviousUserId,
          );
      releaseResult.fold(
        (Failure failure) {
          releasedAuthenticatedHolds = false;
          releaseFailure = failure;
        },
        (_) {
          releasedAuthenticatedHolds = true;
        },
      );
    }

    // Obtain persistent guest ownership strictly after confirming caller is
    // no longer authenticated; never reuse authenticated identity as guest ID.
    final guestOwnerResult = await _holdOwnerProvider
        .resolveOrCreateGuestOwner();
    final SeatHoldOwner? guestOwner = guestOwnerResult.fold(
      (_) => null,
      (o) => o,
    );
    if (guestOwner == null || guestOwner.guestSessionId == null) {
      return Left<Failure, AuthToGuestTransitionResult>(
        guestOwnerResult.fold((f) => f, (_) => throw StateError('Unreachable')),
      );
    }

    final transitionedDraft = draft.clearedSeatSelection(
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        _clock.nowUtcMs(),
        isUtc: true,
      ),
      ownerContext: () =>
          BookingDraftOwnerContext.guest(guestOwner.guestSessionId!),
      stripSavedPassengerIds: true,
    );

    final saveResult = await _draftRepository.updateDraft(transitionedDraft);
    return saveResult.fold(
      Left<Failure, AuthToGuestTransitionResult>.new,
      (BookingDraftEntity savedDraft) =>
          Right<Failure, AuthToGuestTransitionResult>(
            AuthToGuestTransitionResult(
              draft: savedDraft,
              guestOwner: guestOwner,
              releasedAuthenticatedHolds: releasedAuthenticatedHolds,
              releaseFailure: releaseFailure,
            ),
          ),
    );
  }

  String? _nonEmpty(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }
    return trimmed;
  }
}
