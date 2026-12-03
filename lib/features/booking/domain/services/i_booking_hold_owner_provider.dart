import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/seat_hold_owner.dart';

/// Authoritative domain resolver deriving `trip_seats` hold ownership from the
/// active [SessionBloc] (for authenticated users) or the managed guest booking
/// checkout session UUID (for guest users).
///
/// Prevents UI callers from supplying arbitrary user IDs and rotates/clears
/// guest hold identity whenever an authenticated session logs out or expires.
abstract class IBookingHoldOwnerProvider {
  /// Returns the current caller's [SeatHoldOwner] when known without minting
  /// an uninitialized guest session ID (`null` when a guest has not acquired
  /// any hold yet).
  SeatHoldOwner? resolveOwnerForRead();

  /// Resolves an authoritative [SeatHoldOwner] for mutating/holding seats,
  /// verifying authenticated users still exist in local storage and lazily
  /// provisioning a consistent guest session UUID when unauthenticated.
  Future<Either<Failure, SeatHoldOwner>> resolveOwnerForWrite();

  /// Resolves or creates a fresh persistent guest [SeatHoldOwner] during an
  /// authenticated-to-guest checkout transition (`Decision 2`).
  ///
  /// Fails closed with [FailureType.validation] if the active session is still
  /// authenticated.
  Future<Either<Failure, SeatHoldOwner>> resolveOrCreateGuestOwner();

  /// Clears/rotates any active guest hold session identifier (e.g., on logout).
  void resetGuestSession();

  void dispose();
}
