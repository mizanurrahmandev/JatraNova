import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_route_args.dart';

abstract class BookingReviewEvent extends Equatable {
  const BookingReviewEvent();

  @override
  List<Object?> get props => const <Object?>[];
}

class BookingReviewStarted extends BookingReviewEvent {
  const BookingReviewStarted(this.args, {this.languageCode = 'en'});

  final BookingReviewArgs args;
  final String languageCode;

  @override
  List<Object?> get props => <Object?>[args, languageCode];
}

class BookingReviewHoldTicked extends BookingReviewEvent {
  const BookingReviewHoldTicked();
}

class BookingReviewHoldRefreshRequested extends BookingReviewEvent {
  const BookingReviewHoldRefreshRequested();
}

class BookingReviewHoldExpired extends BookingReviewEvent {
  const BookingReviewHoldExpired();
}

class BookingReviewProceedRequested extends BookingReviewEvent {
  const BookingReviewProceedRequested();
}

class BookingReviewAcknowledgedPaymentBoundary extends BookingReviewEvent {
  const BookingReviewAcknowledgedPaymentBoundary();
}

class BookingReviewSessionChanged extends BookingReviewEvent {
  const BookingReviewSessionChanged(this.sessionState);

  final SessionState sessionState;

  @override
  List<Object?> get props => <Object?>[sessionState];
}
