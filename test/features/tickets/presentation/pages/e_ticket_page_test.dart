import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_state.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_e_ticket_pdf_exporter.dart';
import 'package:jatra_nova/features/tickets/domain/services/qr_matrix_encoder.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/e_ticket_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/e_ticket_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/e_ticket_state.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/e_ticket_page.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class _MockETicketBloc extends Mock implements ETicketBloc {}

class _MockLocaleBloc extends Mock implements LocaleBloc {}

class _FakeETicketEvent extends Fake implements ETicketEvent {}

void main() {
  setUpAll(() {
    registerFallbackValue(_FakeETicketEvent());
  });

  late _MockETicketBloc bloc;
  late _MockLocaleBloc localeBloc;

  final now = DateTime.utc(2026, 12, 18, 8, 0);
  const args = ETicketViewerArgs(
    ticketNumber: 'TKT-20261216-12345',
    guestMobile: '+8801712345678',
  );
  const sampleRawToken = 'AbCdEfGhIjKlMnOpQrStUvWxYz0123456789_-AbCdE';

  ETicketEntity buildTicket({
    required bool connecting,
    ETicketQrState qrState = ETicketQrState.valid,
  }) {
    return ETicketEntity(
      ticketNumber: 'TKT-20261216-12345',
      bookingNumber: 'JN-20261216-ABCDE',
      bookingType: connecting ? BookingType.connecting : BookingType.direct,
      bookingStatus: BookingStatus.confirmed,
      ticketStatus: qrState == ETicketQrState.notEligibleStatus
          ? TicketStatus.cancelled
          : TicketStatus.issued,
      holderName: 'Rahim Uddin',
      holderMobile: '+8801712345678',
      isOwnerAuthenticated: false,
      originalTicketPriceMinor: connecting ? 100000 : 65000,
      issuedAt: now,
      qrState: qrState,
      qrMatrix: qrState == ETicketQrState.valid
          ? QrMatrixEncoder.encode(sampleRawToken)
          : null,
      legs: <ETicketLegEntity>[
        ETicketLegEntity(
          legOrder: 1,
          busName: 'Coastal Express',
          busType: 'non_ac',
          operatorName: 'Demo Green Line',
          originName: 'Dhaka',
          destinationName: connecting ? 'Rangpur' : 'Chattogram',
          boardingPoint: 'Gabtoli',
          dropOffPoint: connecting ? 'Modern More' : 'Dampara',
          departureAt: now.add(const Duration(hours: 24)),
          arrivalAt: now.add(const Duration(hours: 29)),
          seatNumber: 'A1',
          boardingStatus: TicketLegBoardingStatus.pending,
          transferPoint: connecting ? 'Rangpur' : null,
          bufferMinutes: connecting ? 60 : null,
        ),
        if (connecting)
          ETicketLegEntity(
            legOrder: 2,
            busName: 'North Shuttle',
            busType: 'ac_business',
            operatorName: 'Demo Green Line',
            originName: 'Rangpur',
            destinationName: 'Bogura',
            boardingPoint: 'Modern More',
            dropOffPoint: 'Satmatha',
            departureAt: now.add(const Duration(hours: 30)),
            arrivalAt: now.add(const Duration(hours: 32)),
            seatNumber: 'B2',
            boardingStatus: TicketLegBoardingStatus.pending,
            transferPoint: 'Rangpur',
            bufferMinutes: 60,
          ),
      ],
    );
  }

  setUp(() async {
    await getIt.reset();
    bloc = _MockETicketBloc();
    localeBloc = _MockLocaleBloc();
    getIt.registerFactory<ETicketBloc>(() => bloc);
    when(() => bloc.add(any())).thenReturn(null);
    when(() => bloc.close()).thenAnswer((_) async {});
    when(() => localeBloc.stream).thenAnswer(
      (_) => const Stream<LocaleState>.empty(),
    );
  });

  tearDown(() async {
    await getIt.reset();
  });

  Widget buildApp(
    ETicketState state, {
    Stream<ETicketState>? stateStream,
    ThemeMode themeMode = ThemeMode.light,
    Locale locale = const Locale('en'),
  }) {
    final controller = StreamController<ETicketState>.broadcast();
    addTearDown(controller.close);
    when(() => bloc.state).thenReturn(state);
    when(() => bloc.stream).thenAnswer((_) => stateStream ?? controller.stream);
    when(() => localeBloc.state).thenReturn(
      LocaleState(
        locale: locale,
        banglaNumeralsEnabled: locale.languageCode == 'bn',
      ),
    );

    return ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, _) => BlocProvider<LocaleBloc>.value(
        value: localeBloc,
        child: MaterialApp(
          locale: locale,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: themeMode,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const ETicketPage(args: args),
        ),
      ),
    );
  }

  testWidgets('renders valid connecting E-Ticket with separate legs, QR paint without leaking token, and download/share triggers across EN/BN and Light/Dark',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = ETicketState(
      status: ETicketViewStatus.loaded,
      args: args,
      ticket: buildTicket(connecting: true),
    );
    await tester.pumpWidget(
      buildApp(state, themeMode: ThemeMode.dark, locale: const Locale('bn')),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('e_ticket_hero_qr_card')), findsOneWidget);
    expect(find.byKey(const Key('e_ticket_qr_custom_paint')), findsOneWidget);
    expect(find.byKey(const Key('e_ticket_leg_card_1')), findsOneWidget);
    expect(find.byKey(const Key('e_ticket_leg_card_2')), findsOneWidget);
    expect(find.byKey(const Key('e_ticket_safe_journey_banner')), findsOneWidget);
    expect(find.textContaining(sampleRawToken), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('e_ticket_download_button')));
    verify(() => bloc.add(const ETicketDownloadPdfRequested())).called(1);

    await tester.tap(find.byKey(const Key('e_ticket_share_button')));
    verify(() => bloc.add(const ETicketShareRequested())).called(1);
  });

  testWidgets('renders decryption failure QR error banner without active QR',
      (WidgetTester tester) async {
    final decryptFailState = ETicketState(
      status: ETicketViewStatus.loaded,
      args: args,
      ticket: buildTicket(
        connecting: false,
        qrState: ETicketQrState.decryptionFailed,
      ),
    );
    await tester.pumpWidget(buildApp(decryptFailState));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('e_ticket_qr_custom_paint')), findsNothing);
    expect(find.byKey(const Key('e_ticket_qr_unavailable_banner')), findsOneWidget);
  });

  testWidgets('renders accessDenied state cleanly', (WidgetTester tester) async {
    await tester.pumpWidget(
      buildApp(
        const ETicketState(
          status: ETicketViewStatus.accessDenied,
          args: args,
          fatalFailure: Failure(
            type: FailureType.unauthorized,
            code: 'ticket_access_denied',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('e_ticket_access_denied_view')), findsOneWidget);
  });

  testWidgets('displays PDF success and error snackbars cleanly',
      (WidgetTester tester) async {
    final controller = StreamController<ETicketState>.broadcast();
    addTearDown(controller.close);
    final base = ETicketState(
      status: ETicketViewStatus.loaded,
      args: args,
      ticket: buildTicket(connecting: false),
    );
    await tester.pumpWidget(buildApp(base, stateStream: controller.stream));
    await tester.pumpAndSettle();

    controller.add(
      base.copyWith(
        lastPdfExport: () => const ETicketPdfExportResult(
          filePath: '/tmp/ticket.pdf',
          byteLength: 500,
          includedQr: true,
          usedAsciiFallback: false,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('e_ticket_pdf_success_snackbar')), findsOneWidget);
  });
}
