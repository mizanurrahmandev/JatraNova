import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_e_ticket_pdf_exporter.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_e_ticket_usecase.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_details_pdf_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_details_pdf_state.dart';

/// Coordinates local `%PDF-1.4` ticket exports initiated from Ticket Details by
/// delegating directly to [ILoadETicketUsecase] and [IETicketPdfExporter] with
/// strict [SessionBloc] identity isolation.
@injectable
class TicketDetailsPdfBloc
    extends Bloc<TicketDetailsPdfEvent, TicketDetailsPdfState> {
  TicketDetailsPdfBloc(
    this._loadETicketUsecase,
    this._pdfExporter,
    this._sessionBloc,
  ) : super(const TicketDetailsPdfState()) {
    on<TicketDetailsPdfExportRequested>(_onExportRequested);
    on<TicketDetailsPdfNoticeAcknowledged>(_onNoticeAcknowledged);
    on<TicketDetailsPdfSessionChanged>(_onSessionChanged);

    _lastSessionIsAuth = _sessionBloc.state.isAuthenticated;
    _lastSessionUserId = _normalizedUserId(_sessionBloc.state);
    _sessionSubscription = _sessionBloc.stream.listen((SessionState next) {
      final nextIsAuth = next.isAuthenticated;
      final nextUserId = _normalizedUserId(next);
      if (nextIsAuth == _lastSessionIsAuth &&
          nextUserId == _lastSessionUserId) {
        return;
      }
      _lastSessionIsAuth = nextIsAuth;
      _lastSessionUserId = nextUserId;
      if (!isClosed) {
        add(TicketDetailsPdfSessionChanged(next));
      }
    });
  }

  final ILoadETicketUsecase _loadETicketUsecase;
  final IETicketPdfExporter _pdfExporter;
  final SessionBloc _sessionBloc;

  StreamSubscription<SessionState>? _sessionSubscription;
  int _requestGeneration = 0;
  late bool _lastSessionIsAuth;
  String? _lastSessionUserId;

  static String? _normalizedUserId(SessionState session) {
    final trimmed = session.userId?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  bool _sessionMatches(bool expectedAuth, String? expectedUserId) {
    return _sessionBloc.state.isAuthenticated == expectedAuth &&
        _normalizedUserId(_sessionBloc.state) == expectedUserId;
  }

  Future<void> _onExportRequested(
    TicketDetailsPdfExportRequested event,
    Emitter<TicketDetailsPdfState> emit,
  ) async {
    if (state.isExporting) return;

    final trimmedTicket = event.ticketNumber.trim();
    if (trimmedTicket.isEmpty) {
      emit(
        const TicketDetailsPdfState(
          failure: Failure(
            type: FailureType.validation,
            code: 'invalid_ticket_number',
          ),
        ),
      );
      return;
    }

    final expectedAuth = _sessionBloc.state.isAuthenticated;
    final expectedUserId = _normalizedUserId(_sessionBloc.state);
    final effectiveGuestMobile = expectedAuth ? null : event.guestMobile?.trim();

    if (expectedAuth && expectedUserId == null) {
      emit(
        const TicketDetailsPdfState(
          failure: Failure(
            type: FailureType.unauthorized,
            code: 'ticket_access_denied',
          ),
        ),
      );
      return;
    }
    if (!expectedAuth &&
        (effectiveGuestMobile == null || effectiveGuestMobile.isEmpty)) {
      emit(
        const TicketDetailsPdfState(
          failure: Failure(
            type: FailureType.unauthorized,
            code: 'ticket_access_denied',
          ),
        ),
      );
      return;
    }

    final generation = ++_requestGeneration;
    emit(const TicketDetailsPdfState(isExporting: true));

    final loadResult = await _loadETicketUsecase(
      args: ETicketViewerArgs(
        ticketNumber: trimmedTicket,
        guestMobile: effectiveGuestMobile,
      ),
      languageCode: event.languageCode,
    );

    if (isClosed ||
        generation != _requestGeneration ||
        !_sessionMatches(expectedAuth, expectedUserId)) {
      return;
    }

    ETicketLoadResult? loaded;
    Failure? loadFailure;
    loadResult.fold(
      (Failure failure) => loadFailure = failure,
      (ETicketLoadResult res) => loaded = res,
    );

    if (loadFailure != null) {
      emit(TicketDetailsPdfState(failure: loadFailure));
      return;
    }

    if (loaded == null ||
        loaded!.status != ETicketLoadStatus.found ||
        loaded!.ticket == null) {
      final failure = switch (loaded?.status) {
        ETicketLoadStatus.accessDenied => const Failure(
          type: FailureType.unauthorized,
          code: 'ticket_access_denied',
        ),
        ETicketLoadStatus.revokedExchanged => const Failure(
          type: FailureType.notEligible,
          code: 'ticket_revoked_exchanged',
        ),
        _ => const Failure(
          type: FailureType.notFound,
          code: 'ticket_not_found',
        ),
      };
      emit(TicketDetailsPdfState(failure: failure));
      return;
    }

    final exportRes = await _pdfExporter.exportTicketPdf(
      ticket: loaded!.ticket!,
      languageCode: event.languageCode,
    );

    if (isClosed ||
        generation != _requestGeneration ||
        !_sessionMatches(expectedAuth, expectedUserId)) {
      return;
    }

    exportRes.fold(
      (Failure failure) => emit(TicketDetailsPdfState(failure: failure)),
      (ETicketPdfExportResult result) => emit(
        TicketDetailsPdfState(
          lastPdfExport: result,
          isShareNotice: event.isShare,
        ),
      ),
    );
  }

  void _onNoticeAcknowledged(
    TicketDetailsPdfNoticeAcknowledged event,
    Emitter<TicketDetailsPdfState> emit,
  ) {
    if (state.lastPdfExport == null && state.failure == null) {
      return;
    }
    emit(
      state.copyWith(
        lastPdfExport: () => null,
        failure: () => null,
        isShareNotice: false,
      ),
    );
  }

  void _onSessionChanged(
    TicketDetailsPdfSessionChanged event,
    Emitter<TicketDetailsPdfState> emit,
  ) {
    _requestGeneration++;
    emit(const TicketDetailsPdfState());
  }

  @override
  Future<void> close() async {
    await _sessionSubscription?.cancel();
    return super.close();
  }
}
