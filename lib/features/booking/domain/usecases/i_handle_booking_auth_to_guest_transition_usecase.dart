import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';

/// Coordinates the approved `Phase 2.4C Decision 2` transition when an
/// authenticated checkout becomes a guest checkout due to logout or session
/// expiry.
abstract class IHandleBookingAuthToGuestTransitionUsecase {
  Future<Either<Failure, AuthToGuestTransitionResult>> call({
    required BookingDraftEntity draft,
    String? previousAuthenticatedUserId,
  });
}
