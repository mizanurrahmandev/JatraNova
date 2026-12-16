import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:jatra_nova/core/utils/bloc_session_helpers.dart';

export 'package:jatra_nova/core/utils/bloc_session_helpers.dart'
    show normalizeAuthenticatedSessionUserId;

/// Concurrent event transformer matching [MyTicketsBloc], [TicketDetailsBloc],
/// and [BookingHistoryBloc] so session transitions, resets, and ticket switches
/// process immediately while monotonic generation guards reject stale futures.
Stream<E> concurrentTicketBlocEvents<E>(
  Stream<E> events,
  EventMapper<E> mapper,
) => concurrentSessionBlocEvents<E>(events, mapper);
