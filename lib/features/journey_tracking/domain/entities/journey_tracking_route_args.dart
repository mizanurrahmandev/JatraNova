import 'package:equatable/equatable.dart';

/// Typed navigation/page arguments for Journey Tracking (`Step 3`).
class JourneyTrackingArgs extends Equatable {
  const JourneyTrackingArgs({
    required this.ticketNumber,
    this.guestMobile,
  });

  final String ticketNumber;
  final String? guestMobile;

  bool get isValid =>
      ticketNumber.trim().isNotEmpty &&
      (guestMobile == null || guestMobile!.trim().isNotEmpty);

  @override
  List<Object?> get props => <Object?>[ticketNumber, guestMobile];

  @override
  String toString() =>
      'JourneyTrackingArgs(ticketNumber: $ticketNumber, hasGuestMobile: ${guestMobile != null && guestMobile!.trim().isNotEmpty})';
}
