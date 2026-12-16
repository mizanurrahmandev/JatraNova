import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_e_ticket_pdf_exporter.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_e_ticket_usecase.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/e_ticket_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/e_ticket_state.dart';

/// State management for the passenger-facing E-Ticket Viewer (`Phase 2.4E Step 6`).
///
/// Always loads authoritative SQLite ticket state via [ILoadETicketUsecase],
/// revalidates QR decryption without creating replacement tokens, and coordinates
/// local `%PDF-1.4` export via [IETicketPdfExporter].
@injectable
class ETicketBloc extends Bloc<ETicketEvent, ETicketState> {
  ETicketBloc(
    this._loadETicketUsecase,
    this._pdfExporter,
    this._sessionBloc,
  ) : super(const ETicketState()) {
    on<ETicketStarted>(_onStarted);
    on<ETicketLocaleRefreshed>(_onLocaleRefreshed);
    on<ETicketDownloadPdfRequested>(_onDownloadPdfRequested);
    on<ETicketShareRequested>(_onShareRequested);
    on<ETicketNoticeAcknowledged>(_onNoticeAcknowledged);
    on<ETicketSessionChanged>(_onSessionChanged);

    _lastSessionIsAuth = _sessionBloc.state.isAuthenticated;
    _lastSessionUserId = _sessionBloc.state.userId?.trim();
    _sessionSubscription = _sessionBloc.stream.listen((SessionState next) {
      final nextIsAuth = next.isAuthenticated;
      final nextUserId = next.userId?.trim();
      if (nextIsAuth == _lastSessionIsAuth && nextUserId == _lastSessionUserId) {
        return;
      }
      _lastSessionIsAuth = nextIsAuth;
      _lastSessionUserId = nextUserId;
      if (!isClosed) {
        add(ETicketSessionChanged(next));
      }
    });
  }

  final ILoadETicketUsecase _loadETicketUsecase;
  final IETicketPdfExporter _pdfExporter;
  final SessionBloc _sessionBloc;

  StreamSubscription<SessionState>? _sessionSubscription;
  int _loadGeneration = 0;
  late bool _lastSessionIsAuth;
  String? _lastSessionUserId;

  Future<void> _onStarted(
    ETicketStarted event,
    Emitter<ETicketState> emit,
  ) async {
    await _load(
      emit: emit,
      args: event.args,
      languageCode: event.languageCode,
    );
  }

  Future<void> _onLocaleRefreshed(
    ETicketLocaleRefreshed event,
    Emitter<ETicketState> emit,
  ) async {
    final currentArgs = state.args;
    if (currentArgs == null) return;
    await _load(
      emit: emit,
      args: currentArgs,
      languageCode: event.languageCode,
    );
  }

  Future<void> _onSessionChanged(
    ETicketSessionChanged event,
    Emitter<ETicketState> emit,
  ) async {
    final currentArgs = state.args;
    if (currentArgs == null) return;
    await _load(
      emit: emit,
      args: currentArgs,
      languageCode: state.languageCode,
    );
  }

  Future<void> _load({
    required Emitter<ETicketState> emit,
    required ETicketViewerArgs args,
    required String languageCode,
  }) async {
    final generation = ++_loadGeneration;
    emit(
      state.copyWith(
        status: ETicketViewStatus.loading,
        args: () => args,
        languageCode: languageCode,
        fatalFailure: () => null,
        lastPdfExport: () => null,
        pdfFailure: () => null,
        isShareNotice: false,
      ),
    );

    final res = await _loadETicketUsecase(
      args: args,
      languageCode: languageCode,
    );

    if (generation != _loadGeneration || isClosed) return;

    res.fold(
      (Failure failure) {
        emit(
          state.copyWith(
            status: failure.type == FailureType.unauthorized
                ? ETicketViewStatus.accessDenied
                : ETicketViewStatus.failure,
            ticket: () => null,
            fatalFailure: () => failure,
          ),
        );
      },
      (ETicketLoadResult loadResult) {
        switch (loadResult.status) {
          case ETicketLoadStatus.found:
            final entity = loadResult.ticket;
            if (entity == null) {
              emit(
                state.copyWith(
                  status: ETicketViewStatus.failure,
                  ticket: () => null,
                  fatalFailure: () => const Failure(
                    type: FailureType.unknown,
                    code: 'ticket_lookup_failed',
                  ),
                ),
              );
              return;
            }
            emit(
              state.copyWith(
                status: ETicketViewStatus.loaded,
                ticket: () => entity,
                fatalFailure: () => null,
              ),
            );
          case ETicketLoadStatus.revokedExchanged:
            emit(
              state.copyWith(
                status: ETicketViewStatus.revokedExchanged,
                ticket: () => null,
              ),
            );
          case ETicketLoadStatus.accessDenied:
            emit(
              state.copyWith(
                status: ETicketViewStatus.accessDenied,
                ticket: () => null,
                fatalFailure: () => const Failure(
                  type: FailureType.unauthorized,
                  code: 'ticket_access_denied',
                ),
              ),
            );
          case ETicketLoadStatus.notFound:
            emit(
              state.copyWith(
                status: ETicketViewStatus.notFound,
                ticket: () => null,
              ),
            );
        }
      },
    );
  }

  Future<void> _onDownloadPdfRequested(
    ETicketDownloadPdfRequested event,
    Emitter<ETicketState> emit,
  ) async {
    await _exportPdf(emit: emit, isShare: false);
  }

  Future<void> _onShareRequested(
    ETicketShareRequested event,
    Emitter<ETicketState> emit,
  ) async {
    await _exportPdf(emit: emit, isShare: true);
  }

  Future<void> _exportPdf({
    required Emitter<ETicketState> emit,
    required bool isShare,
  }) async {
    final ticket = state.ticket;
    if (ticket == null ||
        state.isExportingPdf ||
        state.status != ETicketViewStatus.loaded) {
      return;
    }

    emit(
      state.copyWith(
        isExportingPdf: true,
        lastPdfExport: () => null,
        pdfFailure: () => null,
        isShareNotice: false,
      ),
    );

    final exportRes = await _pdfExporter.exportTicketPdf(
      ticket: ticket,
      languageCode: state.languageCode,
    );

    if (isClosed) return;

    exportRes.fold(
      (Failure failure) {
        emit(
          state.copyWith(
            isExportingPdf: false,
            lastPdfExport: () => null,
            pdfFailure: () => failure,
            isShareNotice: false,
          ),
        );
      },
      (ETicketPdfExportResult exportResult) {
        emit(
          state.copyWith(
            isExportingPdf: false,
            lastPdfExport: () => exportResult,
            pdfFailure: () => null,
            isShareNotice: isShare,
          ),
        );
      },
    );
  }

  void _onNoticeAcknowledged(
    ETicketNoticeAcknowledged event,
    Emitter<ETicketState> emit,
  ) {
    emit(
      state.copyWith(
        lastPdfExport: () => null,
        pdfFailure: () => null,
        isShareNotice: false,
      ),
    );
  }

  @override
  Future<void> close() async {
    await _sessionSubscription?.cancel();
    return super.close();
  }
}
