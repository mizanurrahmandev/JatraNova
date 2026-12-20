import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_state.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_route_args.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_cancellation_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_e_ticket_pdf_exporter.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_ticket_details_usecase.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_details_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_details_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_details_pdf_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_details_pdf_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_details_pdf_state.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_details_state.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/ticket_details_page.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class _MockTicketDetailsBloc extends Mock implements TicketDetailsBloc {}

class _MockTicketDetailsPdfBloc extends Mock implements TicketDetailsPdfBloc {}

class _MockLocaleBloc extends Mock implements LocaleBloc {}

class _MockSessionBloc extends Mock implements SessionBloc {}

class _FakeTicketDetailsEvent extends Fake implements TicketDetailsEvent {}

class _FakeTicketDetailsPdfEvent extends Fake
    implements TicketDetailsPdfEvent {}

class _FakeLoadTicketDetailsUsecase implements ILoadTicketDetailsUsecase {
  _FakeLoadTicketDetailsUsecase(this.handler);

  final Future<Either<Failure, TicketDetailsLoadResult>> Function({
    required String ticketNumber,
    String? guestMobile,
    required String languageCode,
  })
  handler;

  @override
  Future<Either<Failure, TicketDetailsLoadResult>> call({
    required String ticketNumber,
    String? guestMobile,
    required String languageCode,
  }) => handler(
    ticketNumber: ticketNumber,
    guestMobile: guestMobile,
    languageCode: languageCode,
  );
}

TicketDetailsEntity _buildDetails({
  bool connecting = false,
  String ticketNumber = 'TKT-DET-001',
  String bookingNumber = 'JN-DET-001',
  String? holderEmail = 'rahim@jatranova.demo',
  bool hasActiveQr = true,
  bool canOpenETicket = true,
  bool canExportPdf = true,
  TicketStatus ticketStatus = TicketStatus.issued,
  BookingStatus bookingStatus = BookingStatus.confirmed,
  BookingPaymentStatus bookingPaymentStatus = BookingPaymentStatus.paid,
  TicketFlexStatus ticketFlexStatus = TicketFlexStatus.none,
  bool isTransferredReplacementTicket = false,
  TicketPaymentSummaryEntity? paymentSummary,
  TicketCancellationSummaryEntity? cancellationSummary,
}) {
  final base = DateTime.utc(2026, 12, 20, 8, 0);
  return TicketDetailsEntity(
    ticketNumber: ticketNumber,
    bookingNumber: bookingNumber,
    passengerGroupIndex: 1,
    ticketStatus: ticketStatus,
    bookingStatus: bookingStatus,
    bookingType: connecting ? BookingType.connecting : BookingType.direct,
    bookingPaymentStatus: bookingPaymentStatus,
    originalTicketPriceMinor: connecting ? 125000 : 85000,
    bookingTotalAmountMinor: connecting ? 250000 : 85000,
    issuedAt: base,
    bookingCreatedAt: base.subtract(const Duration(hours: 2)),
    holderName: 'Rahim Uddin',
    holderMobile: '+8801712345678',
    holderEmail: holderEmail,
    legs: <GuestTicketLegEntity>[
      GuestTicketLegEntity(
        legOrder: 1,
        busName: 'Padma Classic',
        busType: 'non_ac',
        operatorName: 'Demo Green Line',
        originName: 'Dhaka',
        destinationName: connecting ? 'Rangpur' : 'Rajshahi',
        boardingPoint: 'Gabtoli Terminal',
        dropOffPoint: connecting ? 'Modern More' : 'Shiroil Counter',
        departureAt: base.add(const Duration(hours: 4)),
        arrivalAt: base.add(const Duration(hours: 9)),
        seatNumber: 'A1',
        boardingStatus: TicketLegBoardingStatus.pending,
        transferPoint: connecting ? 'Rangpur' : null,
        bufferMinutes: connecting ? 45 : null,
      ),
      if (connecting)
        GuestTicketLegEntity(
          legOrder: 2,
          busName: 'North Express',
          busType: 'ac_business',
          operatorName: 'Demo Hanif Coach',
          originName: 'Rangpur',
          destinationName: 'Bogura',
          boardingPoint: 'Modern More',
          dropOffPoint: 'Satmatha Hub',
          departureAt: base.add(const Duration(hours: 9, minutes: 45)),
          arrivalAt: base.add(const Duration(hours: 12)),
          seatNumber: 'B2',
          boardingStatus: TicketLegBoardingStatus.boarded,
          transferPoint: 'Rangpur',
          bufferMinutes: 45,
        ),
    ],
    hasActiveQr: hasActiveQr,
    canOpenETicket: canOpenETicket,
    canExportPdf: canExportPdf,
    ticketFlexStatus: ticketFlexStatus,
    isTransferredReplacementTicket: isTransferredReplacementTicket,
    paymentSummary: paymentSummary,
    cancellationSummary: cancellationSummary,
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(_FakeTicketDetailsEvent());
    registerFallbackValue(_FakeTicketDetailsPdfEvent());
  });

  late _MockTicketDetailsBloc detailsBloc;
  late _MockTicketDetailsPdfBloc pdfBloc;
  late _MockLocaleBloc localeBloc;
  late _MockSessionBloc sessionBloc;

  setUp(() async {
    await getIt.reset();
    detailsBloc = _MockTicketDetailsBloc();
    pdfBloc = _MockTicketDetailsPdfBloc();
    localeBloc = _MockLocaleBloc();
    sessionBloc = _MockSessionBloc();

    getIt.registerFactory<TicketDetailsBloc>(() => detailsBloc);
    getIt.registerFactory<TicketDetailsPdfBloc>(() => pdfBloc);
    getIt.registerSingleton<SessionBloc>(sessionBloc);

    when(() => detailsBloc.add(any())).thenReturn(null);
    when(() => detailsBloc.close()).thenAnswer((_) async {});
    when(() => pdfBloc.add(any())).thenReturn(null);
    when(() => pdfBloc.close()).thenAnswer((_) async {});
    when(
      () => localeBloc.stream,
    ).thenAnswer((_) => const Stream<LocaleState>.empty());
    when(
      () => sessionBloc.stream,
    ).thenAnswer((_) => const Stream<SessionState>.empty());
    when(
      () => sessionBloc.state,
    ).thenReturn(
      const SessionState.authenticated(userId: 'user-a', isPersistent: false),
    );
  });

  tearDown(() async {
    await getIt.reset();
  });

  Widget buildRoutedApp({
    required TicketDetailsState detailsState,
    TicketDetailsPdfState pdfState = const TicketDetailsPdfState(),
    Stream<TicketDetailsPdfState>? pdfStream,
    TicketDetailsArgs args = const TicketDetailsArgs(ticketNumber: 'TKT-DET-001'),
    ThemeMode themeMode = ThemeMode.light,
    Locale locale = const Locale('en'),
    ETicketViewerArgs? Function(ETicketViewerArgs?)? onETicketPushed,
    VoidCallback? onLoginPushed,
  }) {
    final detailsController = StreamController<TicketDetailsState>.broadcast();
    final pdfController = StreamController<TicketDetailsPdfState>.broadcast();
    addTearDown(detailsController.close);
    addTearDown(pdfController.close);

    when(() => detailsBloc.state).thenReturn(detailsState);
    when(
      () => detailsBloc.stream,
    ).thenAnswer((_) => detailsController.stream);
    when(() => pdfBloc.state).thenReturn(pdfState);
    when(
      () => pdfBloc.stream,
    ).thenAnswer((_) => pdfStream ?? pdfController.stream);
    when(() => localeBloc.state).thenReturn(
      LocaleState(
        locale: locale,
        banglaNumeralsEnabled: locale.languageCode == 'bn',
      ),
    );

    final router = GoRouter(
      initialLocation: RoutePath.ticketDetails,
      routes: <RouteBase>[
        GoRoute(
          path: RoutePath.ticketDetails,
          builder: (_, _) => TicketDetailsPage(args: args),
        ),
        GoRoute(
          path: RoutePath.eTicket,
          builder: (_, state) {
            final extra = state.extra as ETicketViewerArgs?;
            onETicketPushed?.call(extra);
            return Scaffold(
              body: Center(
                child: Text('E-Ticket Route: ${extra?.ticketNumber}'),
              ),
            );
          },
        ),
        GoRoute(
          path: RoutePath.cancelTicket,
          builder: (BuildContext ctx, GoRouterState state) {
            final extra = state.extra as CancelTicketArgs?;
            return Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text('Cancel Route: ${extra?.ticketNumber}'),
                    ElevatedButton(
                      key: const Key('fake_cancel_complete_btn'),
                      onPressed: () => GoRouter.of(ctx).pop('open_refund_status'),
                      child: const Text('Complete'),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        GoRoute(
          path: RoutePath.refundStatus,
          builder: (BuildContext ctx, GoRouterState state) {
            final extra = state.extra as RefundStatusArgs?;
            return Scaffold(
              body: Center(
                child: Text('Refund Route: ${extra?.ticketNumber}'),
              ),
            );
          },
        ),
        GoRoute(
          path: RoutePath.login,
          builder: (_, _) {
            onLoginPushed?.call();
            return const Scaffold(body: Center(child: Text('Login Route')));
          },
        ),
        GoRoute(
          path: RoutePath.journeyTracking,
          builder: (_, GoRouterState state) {
            final extra = state.extra as JourneyTrackingArgs?;
            return Scaffold(
              body: Center(
                child: Text(
                  'Tracking Route: ${extra?.ticketNumber} | hasGuest=${extra?.guestMobile != null}',
                ),
              ),
            );
          },
        ),
      ],
    );
    addTearDown(router.dispose);

    return ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, _) => MultiBlocProvider(
        providers: <BlocProvider<dynamic>>[
          BlocProvider<LocaleBloc>.value(value: localeBloc),
          BlocProvider<SessionBloc>.value(value: sessionBloc),
        ],
        child: MaterialApp.router(
          locale: locale,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: themeMode,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
  }

  void setViewport(WidgetTester tester, Size logicalSize) {
    tester.view.physicalSize = logicalSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  group('TicketDetailsPage rendering & content', () {
    testWidgets(
      'renders loaded direct ticket, hides optional sections when null, copies booking & ticket number to clipboard',
      (WidgetTester tester) async {
        setViewport(tester, const Size(375, 812));
        final copiedTexts = <String>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
              if (call.method == 'Clipboard.setData') {
                final args = call.arguments as Map<dynamic, dynamic>;
                copiedTexts.add(args['text'] as String);
              }
              return null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final details = _buildDetails(
          connecting: false,
          holderEmail: null,
          paymentSummary: null,
          cancellationSummary: null,
        );
        await tester.pumpWidget(
          buildRoutedApp(
            detailsState: TicketDetailsState(
              status: TicketDetailsStatus.loaded,
              ticketNumber: details.ticketNumber,
              details: details,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('ticket_details_header_card')), findsOneWidget);
        expect(find.byKey(const Key('ticket_details_route_card')), findsOneWidget);
        expect(find.byKey(const Key('ticket_details_journey_section')), findsOneWidget);
        expect(find.byKey(const Key('ticket_details_leg_card_1')), findsOneWidget);
        expect(find.byKey(const Key('ticket_details_leg_card_2')), findsNothing);
        expect(find.byKey(const Key('ticket_details_passenger_card')), findsOneWidget);
        expect(find.byKey(const Key('ticket_details_fare_card')), findsOneWidget);
        expect(find.byKey(const Key('ticket_details_refund_section_title')), findsNothing);
        expect(find.text('Email'), findsNothing);
        expect(find.text('৳850'), findsOneWidget);
        expect(find.byKey(const Key('ticket_details_qr_ready_banner')), findsOneWidget);
        expect(find.byKey(const Key('ticket_details_view_e_ticket_button')), findsOneWidget);
        expect(find.byKey(const Key('ticket_details_download_pdf_button')), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('ticket_details_copy_booking_id_button')),
        );
        await tester.pump();
        expect(copiedTexts, contains('JN-DET-001'));
        expect(find.byKey(const Key('ticket_details_copied_snackbar')), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('ticket_details_copy_ticket_number_button')),
        );
        await tester.pump();
        expect(copiedTexts, contains('TKT-DET-001'));

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'renders connecting journey with independent legs, payment & refund summaries, Ticket Flex badge, and no invented passenger types',
      (WidgetTester tester) async {
        setViewport(tester, const Size(375, 812));
        final now = DateTime.utc(2026, 12, 20, 9, 0);
        final details = _buildDetails(
          connecting: true,
          bookingStatus: BookingStatus.partiallyCancelled,
          bookingPaymentStatus: BookingPaymentStatus.partiallyRefundedDemo,
          ticketFlexStatus: TicketFlexStatus.pending,
          paymentSummary: TicketPaymentSummaryEntity(
            method: DemoPaymentMethod.mobileBanking,
            attemptStatus: DemoPaymentAttemptStatus.success,
            amountMinor: 250000,
            completedAt: now,
          ),
          cancellationSummary: TicketCancellationSummaryEntity(
            refundPercentage: 50,
            refundAmountMinor: 62500,
            refundStatus: TicketRefundStatus.refundCompletedDemo,
            cancelledAt: now.add(const Duration(hours: 1)),
            reason: 'Schedule change',
          ),
        );

        await tester.pumpWidget(
          buildRoutedApp(
            detailsState: TicketDetailsState(
              status: TicketDetailsStatus.loaded,
              ticketNumber: details.ticketNumber,
              details: details,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('ticket_details_leg_card_1')), findsOneWidget);
        expect(find.byKey(const Key('ticket_details_leg_card_2')), findsOneWidget);
        expect(find.text('Demo Green Line'), findsOneWidget);
        expect(find.text('Demo Hanif Coach'), findsOneWidget);
        expect(find.text('A1'), findsOneWidget);
        expect(find.text('B2'), findsOneWidget);
        expect(
          find.byKey(const Key('ticket_details_leg_transfer_1')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('ticket_details_flex_badge')), findsOneWidget);
        expect(find.text('Ticket Flex Pending'), findsWidgets);
        expect(find.text('Ticket Exchange'), findsNothing);
        expect(find.text('Partially Cancelled'), findsOneWidget);
        expect(find.text('Partially Refunded (Demo)'), findsOneWidget);
        expect(find.text('Mobile Banking (Demo)'), findsOneWidget);
        expect(find.text('৳1,250'), findsOneWidget);
        expect(find.text('৳2,500'), findsOneWidget);
        expect(find.text('৳625'), findsOneWidget);
        expect(find.text('Adult'), findsNothing);
        expect(find.text('Child'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'respects canOpenETicket, canExportPdf, and hasActiveQr eligibility flags',
      (WidgetTester tester) async {
        final details = _buildDetails(
          ticketStatus: TicketStatus.cancelled,
          bookingStatus: BookingStatus.cancelled,
          hasActiveQr: false,
          canOpenETicket: false,
          canExportPdf: false,
        );

        await tester.pumpWidget(
          buildRoutedApp(
            detailsState: TicketDetailsState(
              status: TicketDetailsStatus.loaded,
              ticketNumber: details.ticketNumber,
              details: details,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('ticket_details_qr_inactive_banner')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('ticket_details_qr_ready_banner')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('ticket_details_view_e_ticket_button')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('ticket_details_download_pdf_button')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('ticket_details_share_button')),
          findsNothing,
        );
      },
    );
  });

  group('TicketDetailsPage navigation, PDF export, and states', () {
    testWidgets(
      'View E-Ticket strips guestMobile when authenticated and preserves it in-memory for guests',
      (WidgetTester tester) async {
        ETicketViewerArgs? capturedAuthArgs;
        final details = _buildDetails();

        await tester.pumpWidget(
          buildRoutedApp(
            args: const TicketDetailsArgs(
              ticketNumber: 'TKT-DET-001',
              guestMobile: '+8801712345678',
            ),
            detailsState: TicketDetailsState(
              status: TicketDetailsStatus.loaded,
              ticketNumber: details.ticketNumber,
              details: details,
            ),
            onETicketPushed: (extra) => capturedAuthArgs = extra,
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('ticket_details_view_e_ticket_button')),
        );
        await tester.tap(
          find.byKey(const Key('ticket_details_view_e_ticket_button')),
        );
        await tester.pumpAndSettle();
        expect(capturedAuthArgs?.ticketNumber, 'TKT-DET-001');
        expect(capturedAuthArgs?.guestMobile, isNull);
        expect(capturedAuthArgs?.bookingNumberHint, 'JN-DET-001');

        // Guest flow keeps in-memory guestMobile when navigating to E-Ticket.
        when(() => sessionBloc.state).thenReturn(const SessionState.guest());
        ETicketViewerArgs? capturedGuestArgs;
        await tester.pumpWidget(
          buildRoutedApp(
            args: const TicketDetailsArgs(
              ticketNumber: 'TKT-DET-001',
              guestMobile: '+8801712345678',
            ),
            detailsState: TicketDetailsState(
              status: TicketDetailsStatus.loaded,
              ticketNumber: details.ticketNumber,
              details: details,
            ),
            onETicketPushed: (extra) => capturedGuestArgs = extra,
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('ticket_details_view_e_ticket_button')),
        );
        await tester.tap(
          find.byKey(const Key('ticket_details_view_e_ticket_button')),
        );
        await tester.pumpAndSettle();
        expect(capturedGuestArgs?.guestMobile, '+8801712345678');
      },
    );

    testWidgets(
      'Download PDF dispatches TicketDetailsPdfExportRequested and shows distinct success/error snackbars',
      (WidgetTester tester) async {
        final pdfController =
            StreamController<TicketDetailsPdfState>.broadcast();
        addTearDown(pdfController.close);
        final details = _buildDetails();

        await tester.pumpWidget(
          buildRoutedApp(
            detailsState: TicketDetailsState(
              status: TicketDetailsStatus.loaded,
              ticketNumber: details.ticketNumber,
              details: details,
            ),
            pdfStream: pdfController.stream,
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('ticket_details_download_pdf_button')),
        );
        await tester.tap(
          find.byKey(const Key('ticket_details_download_pdf_button')),
        );
        await tester.pump();

        verify(
          () => pdfBloc.add(
            const TicketDetailsPdfExportRequested(
              ticketNumber: 'TKT-DET-001',
              languageCode: 'en',
              isShare: false,
            ),
          ),
        ).called(1);

        pdfController.add(
          const TicketDetailsPdfState(
            lastPdfExport: ETicketPdfExportResult(
              filePath: '/tmp/JatraNova_TKT-DET-001.pdf',
              byteLength: 512,
              includedQr: true,
              usedAsciiFallback: false,
            ),
          ),
        );
        await tester.pump();
        expect(
          find.byKey(const Key('ticket_details_pdf_success_snackbar')),
          findsOneWidget,
        );

        pdfController.add(
          const TicketDetailsPdfState(
            failure: Failure(type: FailureType.database, code: 'write_failed'),
          ),
        );
        await tester.pump();
        expect(
          find.byKey(const Key('ticket_details_pdf_error_snackbar')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'renders loading, notFound, unauthenticated, revokedExchanged, and failure states with retry',
      (WidgetTester tester) async {
        // Loading
        await tester.pumpWidget(
          buildRoutedApp(
            detailsState: const TicketDetailsState(
              status: TicketDetailsStatus.loading,
              ticketNumber: 'TKT-DET-001',
            ),
          ),
        );
        await tester.pump();
        expect(
          find.byKey(const Key('ticket_details_loading_view')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('ticket_details_header_card')), findsNothing);

        // Not Found
        await tester.pumpWidget(
          buildRoutedApp(
            detailsState: const TicketDetailsState(
              status: TicketDetailsStatus.notFound,
              ticketNumber: 'TKT-MISSING',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('ticket_details_not_found_view')),
          findsOneWidget,
        );

        // Unauthenticated
        var loginPushed = false;
        await tester.pumpWidget(
          buildRoutedApp(
            detailsState: const TicketDetailsState(
              status: TicketDetailsStatus.unauthenticated,
            ),
            onLoginPushed: () => loginPushed = true,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('ticket_details_unauthenticated_view')),
          findsOneWidget,
        );
        await tester.tap(find.text('Login'));
        await tester.pumpAndSettle();
        expect(loginPushed, isTrue);

        // Revoked / Exchanged neutral Ticket Flex state
        await tester.pumpWidget(
          buildRoutedApp(
            detailsState: const TicketDetailsState(
              status: TicketDetailsStatus.revokedExchanged,
              ticketNumber: 'TKT-FLEX',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('ticket_details_revoked_view')),
          findsOneWidget,
        );
        expect(find.text('Ticket No Longer Active'), findsOneWidget);
        expect(find.textContaining('Ticket Flex'), findsWidgets);
        expect(find.textContaining('Ticket Exchange'), findsNothing);
        expect(
          find.byKey(const Key('ticket_details_view_e_ticket_button')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('ticket_details_download_pdf_button')),
          findsNothing,
        );

        // Failure & Retry
        await tester.pumpWidget(
          buildRoutedApp(
            detailsState: const TicketDetailsState(
              status: TicketDetailsStatus.failure,
              ticketNumber: 'TKT-DET-001',
              failureType: FailureType.database,
              failureCode: 'sqlite_io_error_secret',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('ticket_details_error_view')),
          findsOneWidget,
        );
        expect(find.textContaining('sqlite_io_error_secret'), findsNothing);
        await tester.tap(find.text('Retry'));
        await tester.pump();
        verify(
          () => detailsBloc.add(
            const TicketDetailsRetryRequested(languageCode: 'en'),
          ),
        ).called(1);
      },
    );

    testWidgets(
      'live TicketDetailsBloc immediately removes User A ticket details on session change and ignores stale delayed response',
      (WidgetTester tester) async {
        final sessionController = StreamController<SessionState>.broadcast();
        addTearDown(sessionController.close);
        when(
          () => sessionBloc.stream,
        ).thenAnswer((_) => sessionController.stream);
        when(() => sessionBloc.state).thenReturn(
          const SessionState.authenticated(
            userId: 'user-a',
            isPersistent: false,
          ),
        );

        final delayedUserACompleter =
            Completer<Either<Failure, TicketDetailsLoadResult>>();
        var firstCall = true;
        final fakeUsecase = _FakeLoadTicketDetailsUsecase(({
          required String ticketNumber,
          String? guestMobile,
          required String languageCode,
        }) {
          final userId = sessionBloc.state.userId;
          if (userId == 'user-a' && firstCall) {
            firstCall = false;
            return Future<Either<Failure, TicketDetailsLoadResult>>.value(
              Right<Failure, TicketDetailsLoadResult>(
                TicketDetailsLoadResult.found(
                  _buildDetails(ticketNumber: 'TKT-USER-A', bookingNumber: 'JN-USER-A'),
                ),
              ),
            );
          }
          if (userId == 'user-a') {
            return delayedUserACompleter.future;
          }
          return Future<Either<Failure, TicketDetailsLoadResult>>.value(
            const Right<Failure, TicketDetailsLoadResult>(
              TicketDetailsLoadResult.notFound(),
            ),
          );
        });

        final realBloc = TicketDetailsBloc(fakeUsecase, sessionBloc);
        getIt.unregister<TicketDetailsBloc>();
        getIt.registerFactory<TicketDetailsBloc>(() => realBloc);

        await tester.pumpWidget(
          buildRoutedApp(
            args: const TicketDetailsArgs(ticketNumber: 'TKT-USER-A'),
            detailsState: const TicketDetailsState(),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('JN-USER-A'), findsOneWidget);

        // Trigger a refresh for User A that stays in-flight, then switch to User B.
        realBloc.add(const TicketDetailsRefreshRequested(languageCode: 'en'));
        await tester.pump();

        const userB = SessionState.authenticated(
          userId: 'user-b',
          isPersistent: false,
        );
        when(() => sessionBloc.state).thenReturn(userB);
        sessionController.add(userB);
        await tester.pumpAndSettle();

        expect(find.text('JN-USER-A'), findsNothing);
        expect(
          find.byKey(const Key('ticket_details_not_found_view')),
          findsOneWidget,
        );

        // Late User A result arrives and must never reappear.
        delayedUserACompleter.complete(
          Right<Failure, TicketDetailsLoadResult>(
            TicketDetailsLoadResult.found(
              _buildDetails(ticketNumber: 'TKT-USER-A', bookingNumber: 'JN-USER-A'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('JN-USER-A'), findsNothing);
        expect(
          find.byKey(const Key('ticket_details_not_found_view')),
          findsOneWidget,
        );
      },
    );
  });

  group('TicketDetailsPage localization, themes, and responsive layout', () {
    final viewports = <Size>[
      const Size(320, 640),
      const Size(375, 812),
      const Size(800, 1000),
    ];

    for (final size in viewports) {
      testWidgets(
        'renders cleanly without overflow at ${size.width.toInt()}x${size.height.toInt()} in Bangla & Dark/System themes',
        (WidgetTester tester) async {
          setViewport(tester, size);
          final details = _buildDetails(
            connecting: true,
            ticketFlexStatus: TicketFlexStatus.approved,
          );
          await tester.pumpWidget(
            buildRoutedApp(
              detailsState: TicketDetailsState(
                status: TicketDetailsStatus.loaded,
                ticketNumber: details.ticketNumber,
                details: details,
              ),
              themeMode: size.width > 500 ? ThemeMode.system : ThemeMode.dark,
              locale: const Locale('bn'),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('টিকিটের বিস্তারিত'), findsOneWidget);
          expect(find.text('টিকিট ফ্লেক্স অনুমোদিত'), findsWidgets);
          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  group('TicketDetailsPage cancellation & refund action visibility and navigation', () {
    testWidgets(
      'shows Cancel Ticket only for eligible authenticated owner and refreshes + opens Refund Status on cancellation pop',
      (WidgetTester tester) async {
        final eligibleDetails = _buildDetails();
        await tester.pumpWidget(
          buildRoutedApp(
            detailsState: TicketDetailsState(
              status: TicketDetailsStatus.loaded,
              ticketNumber: eligibleDetails.ticketNumber,
              details: eligibleDetails,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final cancelBtn = find.byKey(
          const Key('ticket_details_cancel_ticket_button'),
        );
        expect(cancelBtn, findsOneWidget);
        expect(
          find.byKey(const Key('ticket_details_view_refund_status_button')),
          findsNothing,
        );

        await tester.ensureVisible(cancelBtn);
        await tester.tap(cancelBtn);
        await tester.pumpAndSettle();

        expect(find.text('Cancel Route: TKT-DET-001'), findsOneWidget);

        await tester.tap(find.byKey(const Key('fake_cancel_complete_btn')));
        await tester.pumpAndSettle();

        verify(
          () => detailsBloc.add(
            const TicketDetailsRefreshRequested(languageCode: 'en'),
          ),
        ).called(1);
        expect(find.text('Refund Route: TKT-DET-001'), findsOneWidget);
      },
    );

    testWidgets(
      'hides Cancel Ticket for guests, transferred replacement tickets, and pending/approved Ticket Flex; shows View Refund Status when cancelled',
      (WidgetTester tester) async {
        // Guest lookup -> read-only (no Cancel Ticket, no View Refund Status even if cancelled).
        final cancelledDetails = _buildDetails(
          ticketStatus: TicketStatus.cancelled,
          bookingStatus: BookingStatus.cancelled,
          hasActiveQr: false,
          canOpenETicket: false,
          cancellationSummary: TicketCancellationSummaryEntity(
            refundPercentage: 100,
            refundAmountMinor: 85000,
            refundStatus: TicketRefundStatus.refundPendingDemo,
            cancelledAt: DateTime.utc(2026, 12, 18),
          ),
        );
        await tester.pumpWidget(
          buildRoutedApp(
            args: const TicketDetailsArgs(
              ticketNumber: 'TKT-DET-001',
              guestMobile: '01712345678',
            ),
            detailsState: TicketDetailsState(
              status: TicketDetailsStatus.loaded,
              ticketNumber: cancelledDetails.ticketNumber,
              details: cancelledDetails,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('ticket_details_cancel_ticket_button')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('ticket_details_view_refund_status_button')),
          findsNothing,
        );

        // Authenticated owner viewing cancelled ticket -> View Refund Status shown, Cancel hidden.
        await tester.pumpWidget(
          buildRoutedApp(
            detailsState: TicketDetailsState(
              status: TicketDetailsStatus.loaded,
              ticketNumber: cancelledDetails.ticketNumber,
              details: cancelledDetails,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('ticket_details_cancel_ticket_button')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('ticket_details_view_refund_status_button')),
          findsOneWidget,
        );

        // Transferred replacement ticket -> Cancel Ticket hidden (`D7B`).
        final transferred = _buildDetails(isTransferredReplacementTicket: true);
        await tester.pumpWidget(
          buildRoutedApp(
            detailsState: TicketDetailsState(
              status: TicketDetailsStatus.loaded,
              ticketNumber: transferred.ticketNumber,
              details: transferred,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('ticket_details_cancel_ticket_button')),
          findsNothing,
        );

        // Active pending Ticket Flex request -> Cancel Ticket hidden (`D4`).
        final activeFlex = _buildDetails(
          ticketFlexStatus: TicketFlexStatus.pending,
        );
        await tester.pumpWidget(
          buildRoutedApp(
            detailsState: TicketDetailsState(
              status: TicketDetailsStatus.loaded,
              ticketNumber: activeFlex.ticketNumber,
              details: activeFlex,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('ticket_details_cancel_ticket_button')),
          findsNothing,
        );
      },
    );
  });

  group('TicketDetailsPage Journey Tracking Entry', () {
    testWidgets(
      'shows Track Journey when isTrackingEligible is true and navigates with auth or verified guest args, and hides when false',
      (WidgetTester tester) async {
        setViewport(tester, const Size(412, 915));
        final eligible = _buildDetails(ticketNumber: 'TKT-TRK-OK');

        // 1. Ineligible state -> hidden
        await tester.pumpWidget(
          buildRoutedApp(
            detailsState: TicketDetailsState(
              status: TicketDetailsStatus.loaded,
              ticketNumber: eligible.ticketNumber,
              details: eligible,
              isTrackingEligible: false,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('ticket_details_track_journey_button')),
          findsNothing,
        );

        // 2. Eligible authenticated owner -> shown and omits guestMobile
        await tester.pumpWidget(
          buildRoutedApp(
            detailsState: TicketDetailsState(
              status: TicketDetailsStatus.loaded,
              ticketNumber: eligible.ticketNumber,
              details: eligible,
              isTrackingEligible: true,
            ),
          ),
        );
        await tester.pumpAndSettle();
        final trackButton = find.byKey(
          const Key('ticket_details_track_journey_button'),
        );
        expect(trackButton, findsOneWidget);
        await tester.ensureVisible(trackButton);
        await tester.tap(trackButton);
        await tester.pumpAndSettle();

        expect(
          find.text('Tracking Route: TKT-TRK-OK | hasGuest=false'),
          findsOneWidget,
        );

        // 3. Eligible verified guest -> shown and forwards guestMobile cleanly
        when(() => sessionBloc.state).thenReturn(const SessionState.guest());
        await tester.pumpWidget(
          buildRoutedApp(
            args: const TicketDetailsArgs(
              ticketNumber: 'TKT-TRK-GST',
              guestMobile: '+8801712345678',
            ),
            detailsState: TicketDetailsState(
              status: TicketDetailsStatus.loaded,
              ticketNumber: 'TKT-TRK-GST',
              details: _buildDetails(ticketNumber: 'TKT-TRK-GST'),
              isTrackingEligible: true,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(trackButton);
        await tester.tap(trackButton);
        await tester.pumpAndSettle();

        expect(
          find.text('Tracking Route: TKT-TRK-GST | hasGuest=true'),
          findsOneWidget,
        );
      },
    );
  });
}
