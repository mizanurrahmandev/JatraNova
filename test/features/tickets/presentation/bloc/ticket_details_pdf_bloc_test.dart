import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_e_ticket_pdf_exporter.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_e_ticket_usecase.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_details_pdf_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_details_pdf_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_details_pdf_state.dart';
import 'package:mocktail/mocktail.dart';

class _MockSessionBloc extends Mock implements SessionBloc {}

class _FakeLoadETicketUsecase implements ILoadETicketUsecase {
  _FakeLoadETicketUsecase(this.handler);

  final Future<Either<Failure, ETicketLoadResult>> Function(
    ETicketViewerArgs args,
    String languageCode,
  )
  handler;

  final List<ETicketViewerArgs> calls = <ETicketViewerArgs>[];

  @override
  Future<Either<Failure, ETicketLoadResult>> call({
    required ETicketViewerArgs args,
    required String languageCode,
  }) {
    calls.add(args);
    return handler(args, languageCode);
  }
}

class _FakePdfExporter implements IETicketPdfExporter {
  _FakePdfExporter(this.handler);

  final Future<Either<Failure, ETicketPdfExportResult>> Function(
    ETicketEntity ticket,
    String languageCode,
  )
  handler;

  @override
  ({List<int> bytes, bool includedQr, bool usedAsciiFallback}) buildPdfBytes({
    required ETicketEntity ticket,
    required String languageCode,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<Either<Failure, ETicketPdfExportResult>> exportTicketPdf({
    required ETicketEntity ticket,
    required String languageCode,
  }) => handler(ticket, languageCode);
}

ETicketEntity _sampleETicket() {
  final now = DateTime.utc(2026, 12, 18, 8, 0);
  return ETicketEntity(
    ticketNumber: 'TKT-100',
    bookingNumber: 'JN-100',
    bookingType: BookingType.direct,
    bookingStatus: BookingStatus.confirmed,
    ticketStatus: TicketStatus.issued,
    holderName: 'Rahim',
    holderMobile: '+8801712345678',
    isOwnerAuthenticated: true,
    originalTicketPriceMinor: 65000,
    issuedAt: now,
    qrState: ETicketQrState.notEligibleStatus,
    legs: <ETicketLegEntity>[
      ETicketLegEntity(
        legOrder: 1,
        busName: 'Demo Express',
        busType: 'non_ac',
        operatorName: 'Demo Line',
        originName: 'Dhaka',
        destinationName: 'Bogura',
        boardingPoint: 'Gabtoli',
        dropOffPoint: 'Satmatha',
        departureAt: now.add(const Duration(hours: 2)),
        arrivalAt: now.add(const Duration(hours: 7)),
        seatNumber: 'A1',
        boardingStatus: TicketLegBoardingStatus.pending,
      ),
    ],
  );
}

void main() {
  late _MockSessionBloc sessionBloc;
  late StreamController<SessionState> sessionController;

  setUp(() {
    sessionBloc = _MockSessionBloc();
    sessionController = StreamController<SessionState>.broadcast();
    when(() => sessionBloc.stream).thenAnswer((_) => sessionController.stream);
    when(() => sessionBloc.state).thenReturn(
      const SessionState.authenticated(userId: 'user-a', isPersistent: false),
    );
  });

  tearDown(() async {
    await sessionController.close();
  });

  test('exports PDF successfully and clears notice on acknowledge', () async {
    final loadUsecase = _FakeLoadETicketUsecase(
      (_, _) async => Right<Failure, ETicketLoadResult>(
        ETicketLoadResult.found(_sampleETicket()),
      ),
    );
    final exporter = _FakePdfExporter(
      (_, _) async => const Right<Failure, ETicketPdfExportResult>(
        ETicketPdfExportResult(
          filePath: '/tmp/JatraNova_TKT-100.pdf',
          byteLength: 1024,
          includedQr: false,
          usedAsciiFallback: false,
        ),
      ),
    );

    final bloc = TicketDetailsPdfBloc(loadUsecase, exporter, sessionBloc);
    addTearDown(bloc.close);

    bloc.add(
      const TicketDetailsPdfExportRequested(
        ticketNumber: 'TKT-100',
        guestMobile: '+8801712345678',
        languageCode: 'en',
        isShare: true,
      ),
    );

    await expectLater(
      bloc.stream,
      emitsInOrder(<TicketDetailsPdfState>[
        const TicketDetailsPdfState(isExporting: true),
        const TicketDetailsPdfState(
          isExporting: false,
          lastPdfExport: ETicketPdfExportResult(
            filePath: '/tmp/JatraNova_TKT-100.pdf',
            byteLength: 1024,
            includedQr: false,
            usedAsciiFallback: false,
          ),
          isShareNotice: true,
        ),
      ]),
    );

    // Strips guestMobile in authenticated mode.
    expect(loadUsecase.calls.single.guestMobile, isNull);

    bloc.add(const TicketDetailsPdfNoticeAcknowledged());
    await expectLater(
      bloc.stream,
      emits(const TicketDetailsPdfState()),
    );
  });

  test('rejects guest export when guestMobile is absent', () async {
    when(() => sessionBloc.state).thenReturn(const SessionState.guest());
    final loadUsecase = _FakeLoadETicketUsecase(
      (_, _) async => Right<Failure, ETicketLoadResult>(
        ETicketLoadResult.found(_sampleETicket()),
      ),
    );
    final exporter = _FakePdfExporter(
      (_, _) async => const Left<Failure, ETicketPdfExportResult>(
        Failure(type: FailureType.unknown, code: 'unused'),
      ),
    );

    final bloc = TicketDetailsPdfBloc(loadUsecase, exporter, sessionBloc);
    addTearDown(bloc.close);

    bloc.add(
      const TicketDetailsPdfExportRequested(
        ticketNumber: 'TKT-100',
        languageCode: 'en',
      ),
    );

    await expectLater(
      bloc.stream,
      emits(
        const TicketDetailsPdfState(
          failure: Failure(
            type: FailureType.unauthorized,
            code: 'ticket_access_denied',
          ),
        ),
      ),
    );
    expect(loadUsecase.calls, isEmpty);
  });

  test('drops in-flight PDF export if session identity changes', () async {
    final completer = Completer<Either<Failure, ETicketLoadResult>>();
    final loadUsecase = _FakeLoadETicketUsecase((_, _) => completer.future);
    final exporter = _FakePdfExporter(
      (_, _) async => const Right<Failure, ETicketPdfExportResult>(
        ETicketPdfExportResult(
          filePath: '/tmp/JatraNova_TKT-100.pdf',
          byteLength: 1024,
          includedQr: false,
          usedAsciiFallback: false,
        ),
      ),
    );

    final bloc = TicketDetailsPdfBloc(loadUsecase, exporter, sessionBloc);
    addTearDown(bloc.close);

    final states = <TicketDetailsPdfState>[];
    final sub = bloc.stream.listen(states.add);
    addTearDown(sub.cancel);

    bloc.add(
      const TicketDetailsPdfExportRequested(
        ticketNumber: 'TKT-100',
        languageCode: 'en',
      ),
    );
    await pumpEventQueue();
    expect(bloc.state.isExporting, isTrue);

    const userB = SessionState.authenticated(
      userId: 'user-b',
      isPersistent: false,
    );
    when(() => sessionBloc.state).thenReturn(userB);
    sessionController.add(userB);
    await pumpEventQueue();

    completer.complete(
      Right<Failure, ETicketLoadResult>(
        ETicketLoadResult.found(_sampleETicket()),
      ),
    );
    await pumpEventQueue();

    expect(bloc.state, const TicketDetailsPdfState());
    expect(states.last, const TicketDetailsPdfState());
  });
}
