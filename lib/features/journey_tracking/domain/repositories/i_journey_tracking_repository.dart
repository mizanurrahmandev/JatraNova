import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/tracking_stage.dart';

/// Domain repository contract isolating Journey Tracking logic from SQLite
/// persistence and presentation state.
abstract class IJourneyTrackingRepository {
  /// Evaluates Journey Tracking eligibility for an authenticated owner.
  Future<Either<Failure, JourneyTrackingEligibilityResult>>
  checkAuthenticatedEligibility({
    required String authenticatedUserId,
    required String ticketNumber,
  });

  /// Evaluates read-only Journey Tracking eligibility for a verified guest
  /// lookup (`ticketNumber` + canonical [normalizedGuestMobile]).
  Future<Either<Failure, JourneyTrackingEligibilityResult>>
  checkGuestEligibility({
    required String ticketNumber,
    required String normalizedGuestMobile,
  });

  /// Loads booking-level Journey Tracking state for an authenticated ticket
  /// owner (`owner_user_id = ?`).
  Future<Either<Failure, JourneyTrackingLoadResult>> loadAuthenticatedTracking({
    required String authenticatedUserId,
    required String ticketNumber,
    required String languageCode,
    required int nowUtcMs,
  });

  /// Loads read-only booking-level Journey Tracking state for a guest lookup
  /// matching both [ticketNumber] and canonical [normalizedGuestMobile].
  Future<Either<Failure, JourneyTrackingLoadResult>> loadGuestTracking({
    required String ticketNumber,
    required String normalizedGuestMobile,
    required String languageCode,
    required int nowUtcMs,
  });

  /// Atomically advances the shared booking-level demo stage on `booking_legs`
  /// for an eligible authenticated owner.
  Future<Either<Failure, JourneyTrackingEntity>> advanceDemoTrackingStage({
    required String authenticatedUserId,
    required String ticketNumber,
    required String languageCode,
    required int nowUtcMs,
    DemoTrackingStage? expectedStage,
  });

  /// Atomically simulates +15 minutes delay on the active booking leg in
  /// `booking_legs` for an eligible authenticated owner.
  Future<Either<Failure, JourneyTrackingEntity>> simulateTrackingDelay({
    required String authenticatedUserId,
    required String ticketNumber,
    required String languageCode,
    required int nowUtcMs,
    DemoTrackingStage? expectedStage,
    int? expectedTotalDelayMinutes,
  });

  /// Atomically resets booking-level demo tracking stage and delay back to
  /// `scheduled` (`0` delay) without altering booking, seat, payment, ticket,
  /// or cancellation records.
  Future<Either<Failure, JourneyTrackingEntity>> resetDemoTracking({
    required String authenticatedUserId,
    required String ticketNumber,
    required String languageCode,
    required int nowUtcMs,
  });
}
