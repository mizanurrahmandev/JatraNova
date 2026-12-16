import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/tickets/domain/entities/booking_history_entities.dart';

abstract class BookingHistoryEvent extends Equatable {
  const BookingHistoryEvent();

  @override
  List<Object?> get props => const <Object?>[];
}

/// Initializes authenticated Booking History loading (`All` by default).
class BookingHistoryStarted extends BookingHistoryEvent {
  const BookingHistoryStarted({
    this.filter,
    this.languageCode = AppConstants.defaultLanguageCode,
  });

  final BookingHistoryFilter? filter;
  final String languageCode;

  @override
  List<Object?> get props => <Object?>[filter, languageCode];
}

/// Switches the active filter (`all`, `upcoming`, `completed`, `cancelled`,
/// `ticketFlex`) and reloads from SQLite when authenticated.
class BookingHistoryFilterChanged extends BookingHistoryEvent {
  const BookingHistoryFilterChanged(this.filter, {this.languageCode});

  final BookingHistoryFilter filter;
  final String? languageCode;

  @override
  List<Object?> get props => <Object?>[filter, languageCode];
}

/// Explicitly reloads the currently selected filter when authenticated.
class BookingHistoryRefreshRequested extends BookingHistoryEvent {
  const BookingHistoryRefreshRequested({this.languageCode});

  final String? languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

/// Retries loading after a failure while preserving the selected filter.
class BookingHistoryRetryRequested extends BookingHistoryEvent {
  const BookingHistoryRetryRequested({this.languageCode});

  final String? languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

/// Reloads localized booking metadata for the active filter when locale
/// changes.
class BookingHistoryLocaleChanged extends BookingHistoryEvent {
  const BookingHistoryLocaleChanged(this.languageCode);

  final String languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

/// Internal notification emitted when [SessionBloc] identity or authentication
/// status changes.
class BookingHistorySessionChanged extends BookingHistoryEvent {
  const BookingHistorySessionChanged(this.session);

  final SessionState session;

  @override
  List<Object?> get props => <Object?>[session];
}
