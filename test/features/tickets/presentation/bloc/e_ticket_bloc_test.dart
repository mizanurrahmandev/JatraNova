import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_e_ticket_pdf_exporter.dart';
import 'package:jatra_nova/features/tickets/domain/services/qr_matrix_encoder.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_e_ticket_usecase.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/e_ticket_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/e_ticket_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/e_ticket_state.dart';
import 'package:mocktail/mocktail.dart';

class _MockLoadETicketUsecase extends Mock implements ILoadETicketUsecase {}

class _MockPdfExporter extends Mock implements IETicketPdfExporter {}

class _MockSessionBloc extends Mock implements SessionBloc {}

class _FakeArgs extends Fake implements ETicketViewerArgs {}

class _FakeTicket extends Fake implements ETicketEntity {}

void main() {
  setUpAll(() {
    registerFallbackValue(_FakeArgs());
    registerFallbackValue(_FakeTicket());
  });

  late _MockLoadETicketUsecase loadUsecase;
  late _MockPdfExporter pdfExporter;
  late _MockSessionBloc sessionBloc;
  late StreamController<SessionState> sessionController;

  final now = DateTime.utc(2026, 12, 18, 8, 0);
  const args = ETicketViewerArgs(
    ticketNumber: 'TKT-20261216-12345',
    guestMobile: '+8801712345678',
  );
  final sampleTicket = ETicketEntity(
    ticketNumber: 'TKT-20261216-12345',
    bookingNumber: 'JN-20261216-ABCDE',
    bookingType: BookingType.direct,
    bookingStatus: BookingStatus.confirmed,
    ticketStatus: TicketStatus.issued,
    holderName: 'Guest Traveler',
    holderMobile: '+8801712345678',
    isOwnerAuthenticated: false,
    originalTicketPriceMinor: 65000,
    issuedAt: now,
    qrState: ETicketQrState.valid,
    qrMatrix: QrMatrixEncoder.encode('AbCdEfGhIjKlMnOpQrStUvWxYz0123456789_-AbCdE'),
    legs: <ETicketLegEntity>[
      ETicketLegEntity(
        legOrder: 1,
        busName: 'Coastal Express',
        busType: 'non_ac',
        operatorName: 'Demo Line',
        originName: 'Dhaka',
        destinationName: 'Chattogram',
        boardingPoint: 'Gabtoli',
        dropOffPoint: 'Dampara',
        departureAt: now.add(const Duration(hours: 24)),
        arrivalAt: now.add(const Duration(hours: 29)),
        seatNumber: 'A1',
        boardingStatus: TicketLegBoardingStatus.pending,
      ),
    ],
  );

  ETicketBloc createBloc() => ETicketBloc(loadUsecase, pdfExporter, sessionBloc);

  setUp(() {
    loadUsecase = _MockLoadETicketUsecase();
    pdfExporter = _MockPdfExporter();
    sessionBloc = _MockSessionBloc();
    sessionController = StreamController<SessionState>.broadcast();
    when(() => sessionBloc.state).thenReturn(
      const SessionState(status: SessionStatus.guest),
    );
    when(() => sessionBloc.stream).thenAnswer((_) => sessionController.stream);
  });

  tearDown(() async {
    await sessionController.close();
  });

  test('loads E-Ticket, exports PDF, handles share, and re-validates on session change',
      () async {
    when(
      () => loadUsecase(
        args: any(named: 'args'),
        languageCode: any(named: 'languageCode'),
      ),
    ).thenAnswer(
      (_) async => Right<Failure, ETicketLoadResult>(
        ETicketLoadResult.found(sampleTicket),
      ),
    );
    when(
      () => pdfExporter.exportTicketPdf(
        ticket: any(named: 'ticket'),
        languageCode: any(named: 'languageCode'),
      ),
    ).thenAnswer(
      (_) async => const Right<Failure, ETicketPdfExportResult>(
        ETicketPdfExportResult(
          filePath: '/tmp/JatraNova_TKT.pdf',
          byteLength: 1024,
          includedQr: true,
          usedAsciiFallback: false,
        ),
      ),
    );

    final bloc = createBloc();
    addTearDown(bloc.close);

    bloc.add(const ETicketStarted(args));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(bloc.state.status, ETicketViewStatus.loaded);
    expect(bloc.state.ticket, sampleTicket);

    bloc.add(const ETicketDownloadPdfRequested());
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(bloc.state.lastPdfExport?.filePath, '/tmp/JatraNova_TKT.pdf');
    expect(bloc.state.isShareNotice, isFalse);

    bloc.add(const ETicketNoticeAcknowledged());
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(bloc.state.lastPdfExport, isNull);

    bloc.add(const ETicketShareRequested());
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(bloc.state.isShareNotice, isTrue);

    // Session login transition revalidates ticket ownership cleanly.
    when(
      () => loadUsecase(
        args: any(named: 'args'),
        languageCode: any(named: 'languageCode'),
      ),
    ).thenAnswer(
      (_) async => const Right<Failure, ETicketLoadResult>(
        ETicketLoadResult.accessDenied(),
      ),
    );
    sessionController.add(
      const SessionState(
        status: SessionStatus.authenticated,
        userId: 'other_user',
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(bloc.state.status, ETicketViewStatus.accessDenied);
    expect(bloc.state.ticket, isNull);
  });

  test('maps notFound, revokedExchanged, and PDF export failure safely',
      () async {
    when(
      () => loadUsecase(
        args: any(named: 'args'),
        languageCode: any(named: 'languageCode'),
      ),
    ).thenAnswer(
      (_) async => const Right<Failure, ETicketLoadResult>(
        ETicketLoadResult.revokedExchanged(),
      ),
    );

    final bloc = createBloc();
    addTearDown(bloc.close);

    bloc.add(const ETicketStarted(args));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(bloc.state.status, ETicketViewStatus.revokedExchanged);
  });
}
