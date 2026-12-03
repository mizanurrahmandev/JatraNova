import 'package:equatable/equatable.dart';

/// Discriminator for mutually exclusive `trip_seats` hold ownership (`R-03`, `BK-04`).
enum SeatHoldOwnerKind { authenticated, guest }

/// Internal domain/data hold owner identity ensuring `hold_user_id` and
/// `hold_session_id` are never both populated.
class SeatHoldOwner extends Equatable {
  const SeatHoldOwner.authenticated(String this.userId)
    : kind = SeatHoldOwnerKind.authenticated,
      guestSessionId = null;

  const SeatHoldOwner.guest(String this.guestSessionId)
    : kind = SeatHoldOwnerKind.guest,
      userId = null;

  final SeatHoldOwnerKind kind;
  final String? userId;
  final String? guestSessionId;

  bool get isAuthenticated => kind == SeatHoldOwnerKind.authenticated;
  bool get isGuest => kind == SeatHoldOwnerKind.guest;

  bool matchesRow({String? rowHoldUserId, String? rowHoldSessionId}) {
    if (isAuthenticated) {
      return rowHoldUserId != null &&
          rowHoldUserId == userId &&
          rowHoldSessionId == null;
    }
    return rowHoldSessionId != null &&
        rowHoldSessionId == guestSessionId &&
        rowHoldUserId == null;
  }

  @override
  List<Object?> get props => <Object?>[kind, userId, guestSessionId];
}
