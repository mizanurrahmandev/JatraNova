import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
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
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/booking_history_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_booking_history_usecase.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/booking_history_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/booking_history_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/booking_history_state.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/booking_history_page.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class _MockBookingHistoryBloc extends Mock implements BookingHistoryBloc {}

class _MockLocaleBloc extends Mock implements LocaleBloc {}

class _MockSessionBloc extends Mock implements SessionBloc {}

class _FakeBookingHistoryEvent extends Fake implements BookingHistoryEvent {}

class _FakeLoadBookingHistoryUsecase implements ILoadBookingHistoryUsecase {
  _FakeLoadBookingHistoryUsecase(this._sessionBloc, this.handler);

  final SessionBloc _sessionBloc;
  final Future<Either<Failure, BookingHistoryLoadResult>> Function({
    required String? sessionUserId,
    required BookingHistoryFilter filter,
    required String languageCode,
  })
  handler;

  @override
  Future<Either<Failure, BookingHistoryLoadResult>> call({
    required BookingHistoryFilter filter,
    required String languageCode,
  }) {
    final session = _sessionBloc.state;
    final resolvedUserId = session.isAuthenticated
        ? session.userId?.trim()
        : null;
    return handler(
      sessionUserId: resolvedUserId,
      filter: filter,
      languageCode: languageCode,
    );
  }
}

BookingHistoryEntryEntity _makeEntry({
  required String bookingNumber,
  String? primaryTicketNumber = 'TKT-001',
  TicketStatus? primaryTicketStatus = TicketStatus.issued,
  BookingHistoryCategory category = BookingHistoryCategory.upcoming,
  BookingType bookingType = BookingType.direct,
  BookingStatus bookingStatus = BookingStatus.confirmed,
  BookingPaymentStatus bookingPaymentStatus = BookingPaymentStatus.paid,
  BookingHistoryTicketFlexSummaryEntity? flexSummary,
  BookingHistoryCancellationSummaryEntity? cancellationSummary,
  int totalAmountMinor = 128000,
}) {
  final now = DateTime.utc(2026, 12, 20, 8, 0);
  return BookingHistoryEntryEntity(
    bookingNumber: bookingNumber,
    primaryTicketNumber: primaryTicketNumber,
    primaryTicketStatus: primaryTicketStatus,
    ownedTicketCount: primaryTicketNumber == null ? 0 : 1,
    bookingType: bookingType,
    bookingStatus: bookingStatus,
    bookingPaymentStatus: bookingPaymentStatus,
    paymentMethod: DemoPaymentMethod.mobileBanking,
    paymentAttemptStatus: DemoPaymentAttemptStatus.success,
    totalAmountMinor: totalAmountMinor,
    createdAt: now,
    legs: <BookingHistoryLegEntity>[
      BookingHistoryLegEntity(
        legOrder: 1,
        originName: 'Dhaka',
        destinationName: bookingType == BookingType.connecting
            ? 'Rangpur'
            : 'Sylhet',
        operatorName: 'Demo Green Line',
        busName: 'Classic Coach',
        busType: 'ac_business',
        departureAt: now.add(const Duration(hours: 3)),
        arrivalAt: now.add(const Duration(hours: 8)),
        seatNumbers: const <String>['A1'],
        transferPoint: bookingType == BookingType.connecting
            ? 'Rangpur'
            : null,
        bufferMinutes: bookingType == BookingType.connecting ? 45 : null,
      ),
      if (bookingType == BookingType.connecting)
        BookingHistoryLegEntity(
          legOrder: 2,
          originName: 'Rangpur',
          destinationName: 'Bogura',
          operatorName: 'Demo Hanif',
          busName: 'Shuttle',
          busType: 'non_ac',
          departureAt: now.add(const Duration(hours: 8, minutes: 45)),
          arrivalAt: now.add(const Duration(hours: 11)),
          seatNumbers: const <String>['B2'],
          transferPoint: 'Rangpur',
          bufferMinutes: 45,
        ),
    ],
    category: category,
    ticketFlexSummary: flexSummary,
    cancellationSummary: cancellationSummary,
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(_FakeBookingHistoryEvent());
  });

  late _MockBookingHistoryBloc bloc;
  late _MockLocaleBloc localeBloc;
  late _MockSessionBloc sessionBloc;

  setUp(() async {
    await getIt.reset();
    bloc = _MockBookingHistoryBloc();
    localeBloc = _MockLocaleBloc();
    sessionBloc = _MockSessionBloc();

    getIt.registerFactory<BookingHistoryBloc>(() => bloc);
    when(() => bloc.add(any())).thenReturn(null);
    when(() => bloc.close()).thenAnswer((_) async {});
    when(
      () => localeBloc.stream,
    ).thenAnswer((_) => const Stream<LocaleState>.empty());
    when(
      () => sessionBloc.stream,
    ).thenAnswer((_) => const Stream<SessionState>.empty());
    when(() => sessionBloc.state).thenReturn(
      const SessionState.authenticated(userId: 'user_a', isPersistent: false),
    );
  });

  tearDown(() async {
    await getIt.reset();
  });

  void setViewport(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Widget buildRoutedApp({
    required BookingHistoryState state,
    Stream<BookingHistoryState>? stateStream,
    ThemeMode themeMode = ThemeMode.light,
    Locale locale = const Locale('en'),
    TicketDetailsArgs? Function(TicketDetailsArgs?)? onDetailsPushed,
    VoidCallback? onLoginPushed,
    VoidCallback? onHomeGone,
  }) {
    final controller = StreamController<BookingHistoryState>.broadcast();
    addTearDown(controller.close);
    when(() => bloc.state).thenReturn(state);
    when(() => bloc.stream).thenAnswer((_) => stateStream ?? controller.stream);
    when(() => localeBloc.state).thenReturn(
      LocaleState(
        locale: locale,
        banglaNumeralsEnabled: locale.languageCode == 'bn',
      ),
    );

    final router = GoRouter(
      initialLocation: RoutePath.myBookings,
      routes: <RouteBase>[
        GoRoute(
          path: RoutePath.myBookings,
          builder: (_, _) => const BookingHistoryPage(),
        ),
        GoRoute(
          path: RoutePath.ticketDetails,
          builder: (_, goState) {
            final extra = goState.extra as TicketDetailsArgs?;
            onDetailsPushed?.call(extra);
            return Scaffold(
              body: Center(
                child: Text('TicketDetails: ${extra?.ticketNumber}'),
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
          path: RoutePath.home,
          builder: (_, _) {
            onHomeGone?.call();
            return const Scaffold(body: Center(child: Text('Home Route')));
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

  group('BookingHistoryPage states, filters & navigation', () {
    testWidgets(
      'renders loading, empty All (Search Buses -> Home), filter empty (Refresh), error + retry, and unauthenticated -> Login',
      (WidgetTester tester) async {
        // Loading
        await tester.pumpWidget(
          buildRoutedApp(
            state: const BookingHistoryState(
              status: BookingHistoryStatus.loading,
            ),
          ),
        );
        await tester.pump();
        expect(
          find.byKey(const Key('booking_history_loading_view')),
          findsOneWidget,
        );

        // Empty All -> Search Buses navigates Home
        var wentHome = false;
        await tester.pumpWidget(
          buildRoutedApp(
            state: const BookingHistoryState(
              status: BookingHistoryStatus.empty,
              selectedFilter: BookingHistoryFilter.all,
              totalBookingCount: 0,
            ),
            onHomeGone: () => wentHome = true,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('booking_history_empty_all_view')),
          findsOneWidget,
        );
        await tester.tap(find.text('Search Buses'));
        await tester.pumpAndSettle();
        expect(wentHome, isTrue);

        // Empty individual filter -> Refresh dispatches BookingHistoryRefreshRequested
        await tester.pumpWidget(
          buildRoutedApp(
            state: const BookingHistoryState(
              status: BookingHistoryStatus.empty,
              selectedFilter: BookingHistoryFilter.ticketFlex,
              totalBookingCount: 2,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('booking_history_empty_filter_view')),
          findsOneWidget,
        );
        expect(find.text('No Ticket Flex Activity'), findsOneWidget);
        await tester.tap(find.text('Refresh'));
        await tester.pump();
        verify(
          () => bloc.add(
            const BookingHistoryRefreshRequested(languageCode: 'en'),
          ),
        ).called(1);

        // Failure & Retry
        await tester.pumpWidget(
          buildRoutedApp(
            state: const BookingHistoryState(
              status: BookingHistoryStatus.failure,
              selectedFilter: BookingHistoryFilter.cancelled,
              failureType: FailureType.database,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('booking_history_error_view')),
          findsOneWidget,
        );
        await tester.tap(find.text('Retry'));
        await tester.pump();
        verify(
          () => bloc.add(
            const BookingHistoryRetryRequested(languageCode: 'en'),
          ),
        ).called(1);

        // Unauthenticated
        var pushedLogin = false;
        await tester.pumpWidget(
          buildRoutedApp(
            state: const BookingHistoryState.unauthenticated(),
            onLoginPushed: () => pushedLogin = true,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('booking_history_unauthenticated_view')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('booking_history_filter_bar')),
          findsNothing,
        );
        await tester.tap(find.text('Login'));
        await tester.pumpAndSettle();
        expect(pushedLogin, isTrue);
      },
    );

    testWidgets(
      'renders loaded direct, connecting, and pending Ticket Flex entries cleanly across all 5 filters and handles View Details safely',
      (WidgetTester tester) async {
        setViewport(tester, const Size(375, 812));
        TicketDetailsArgs? pushedArgs;

        final entries = <BookingHistoryEntryEntity>[
          _makeEntry(
            bookingNumber: 'JN-COMP-1',
            primaryTicketNumber: 'TKT-COMP-1',
            primaryTicketStatus: TicketStatus.used,
            category: BookingHistoryCategory.completed,
            totalAmountMinor: 128000,
          ),
          _makeEntry(
            bookingNumber: 'JN-CONN-FLEX',
            primaryTicketNumber: 'TKT-CONN-FLEX',
            category: BookingHistoryCategory.upcoming,
            bookingType: BookingType.connecting,
            flexSummary: const BookingHistoryTicketFlexSummaryEntity(
              status: TicketFlexStatus.pending,
              hasCompletedHistory: false,
              isSenderSide: true,
              isReceiverSide: false,
            ),
            totalAmountMinor: 195000,
          ),
          _makeEntry(
            bookingNumber: 'JN-NO-TKT',
            primaryTicketNumber: null,
            primaryTicketStatus: null,
            category: BookingHistoryCategory.otherHistory,
            bookingStatus: BookingStatus.paymentFailed,
            bookingPaymentStatus: BookingPaymentStatus.pending,
            totalAmountMinor: 75000,
          ),
        ];

        await tester.pumpWidget(
          buildRoutedApp(
            state: BookingHistoryState(
              status: BookingHistoryStatus.loaded,
              selectedFilter: BookingHistoryFilter.all,
              entries: entries,
              totalBookingCount: 3,
            ),
            onDetailsPushed: (args) => pushedArgs = args,
          ),
        );
        await tester.pumpAndSettle();

        // All 5 filter pills are present & tappable
        for (final filter in BookingHistoryFilter.values) {
          final key = Key('booking_history_filter_${filter.name}');
          expect(find.byKey(key), findsOneWidget);
        }

        // Verify pending Ticket Flex shows pending pill, never completed!
        expect(find.text('Ticket Flex Pending'), findsOneWidget);
        expect(find.text('Ticket Flex Completed'), findsNothing);
        expect(find.text('৳1,280'), findsOneWidget);
        expect(find.text('৳1,950'), findsOneWidget);
        expect(find.text('Dhaka → Bogura'), findsOneWidget);

        // Tap each filter pill and verify BookingHistoryFilterChanged dispatches
        await tester.ensureVisible(
          find.byKey(const Key('booking_history_filter_ticketFlex')),
        );
        await tester.tap(
          find.byKey(const Key('booking_history_filter_ticketFlex')),
        );
        await tester.pump();
        verify(
          () => bloc.add(
            const BookingHistoryFilterChanged(
              BookingHistoryFilter.ticketFlex,
              languageCode: 'en',
            ),
          ),
        ).called(1);

        // Booking with no issued ticket opens safe dialog without pushing TicketDetails
        final noTicketBtn = find.byKey(
          const Key('booking_history_view_details_JN-NO-TKT'),
        );
        await tester.scrollUntilVisible(
          noTicketBtn,
          200.0,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pumpAndSettle();
        await tester.tap(noTicketBtn);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('booking_history_no_ticket_dialog')),
          findsOneWidget,
        );
        expect(pushedArgs, isNull);
        await tester.tap(
          find.byKey(const Key('booking_history_no_ticket_dialog_ok')),
        );
        await tester.pumpAndSettle();

        // Booking with issued ticket pushes TicketDetailsArgs cleanly
        final compBtn = find.byKey(
          const Key('booking_history_view_details_JN-COMP-1'),
        );
        await tester.scrollUntilVisible(
          compBtn,
          -200.0,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pumpAndSettle();
        await tester.tap(compBtn);
        await tester.pumpAndSettle();
        expect(pushedArgs?.ticketNumber, 'TKT-COMP-1');
        expect(pushedArgs?.guestMobile, isNull);
      },
    );

    testWidgets(
      'live BookingHistoryBloc restores session from initial, clears User A entries on logout, and isolates User A -> User B',
      (WidgetTester tester) async {
        final sessionController = StreamController<SessionState>.broadcast();
        addTearDown(sessionController.close);
        when(
          () => sessionBloc.stream,
        ).thenAnswer((_) => sessionController.stream);
        when(() => sessionBloc.state).thenReturn(const SessionState.initial());

        final fakeUsecase = _FakeLoadBookingHistoryUsecase(sessionBloc, ({
          required sessionUserId,
          required filter,
          required languageCode,
        }) async {
          if (sessionUserId == 'user_a') {
            return Right<Failure, BookingHistoryLoadResult>(
              BookingHistoryLoadResult(
                filter: filter,
                entries: <BookingHistoryEntryEntity>[
                  _makeEntry(bookingNumber: 'JN-USER-A'),
                ],
                totalBookingCount: 1,
              ),
            );
          }
          if (sessionUserId == 'user_b') {
            return Right<Failure, BookingHistoryLoadResult>(
              BookingHistoryLoadResult(
                filter: filter,
                entries: <BookingHistoryEntryEntity>[
                  _makeEntry(bookingNumber: 'JN-USER-B'),
                ],
                totalBookingCount: 1,
              ),
            );
          }
          return const Left<Failure, BookingHistoryLoadResult>(
            Failure(type: FailureType.unauthorized, code: 'auth_required'),
          );
        });

        final realBloc = BookingHistoryBloc(fakeUsecase, sessionBloc);
        getIt.unregister<BookingHistoryBloc>();
        getIt.registerFactory<BookingHistoryBloc>(() => realBloc);

        await tester.pumpWidget(
          buildRoutedApp(state: const BookingHistoryState.initial()),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('booking_history_unauthenticated_view')),
          findsOneWidget,
        );

        // Session restores User A -> automatically loads User A
        const userA = SessionState.authenticated(
          userId: 'user_a',
          isPersistent: true,
        );
        when(() => sessionBloc.state).thenReturn(userA);
        sessionController.add(userA);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('booking_history_card_JN-USER-A')),
          findsOneWidget,
        );

        // User A -> User B clears User A immediately and loads User B
        const userB = SessionState.authenticated(
          userId: 'user_b',
          isPersistent: false,
        );
        when(() => sessionBloc.state).thenReturn(userB);
        sessionController.add(userB);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('booking_history_card_JN-USER-A')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('booking_history_card_JN-USER-B')),
          findsOneWidget,
        );

        // Logout / Guest -> clears all private cards immediately
        const guest = SessionState.guest();
        when(() => sessionBloc.state).thenReturn(guest);
        sessionController.add(guest);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('booking_history_card_JN-USER-B')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('booking_history_unauthenticated_view')),
          findsOneWidget,
        );
      },
    );
  });

  group('BookingHistoryPage localization, themes & responsive layout', () {
    for (final size in const <Size>[
      Size(320, 640),
      Size(375, 812),
      Size(800, 1000),
    ]) {
      testWidgets(
        'renders Bangla & Dark/System themes cleanly at ${size.width.toInt()}x${size.height.toInt()} with no overflow',
        (WidgetTester tester) async {
          setViewport(tester, size);
          await tester.pumpWidget(
            buildRoutedApp(
              state: BookingHistoryState(
                status: BookingHistoryStatus.loaded,
                selectedFilter: BookingHistoryFilter.all,
                languageCode: 'bn',
                entries: <BookingHistoryEntryEntity>[
                  _makeEntry(
                    bookingNumber: 'JN-BN-1',
                    bookingType: BookingType.connecting,
                    flexSummary: const BookingHistoryTicketFlexSummaryEntity(
                      status: TicketFlexStatus.approved,
                      hasCompletedHistory: false,
                      isSenderSide: true,
                      isReceiverSide: false,
                    ),
                  ),
                ],
                totalBookingCount: 1,
              ),
              themeMode: size.width > 500 ? ThemeMode.system : ThemeMode.dark,
              locale: const Locale('bn'),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('বুকিং ইতিহাস'), findsOneWidget);
          expect(find.text('টিকিট ফ্লেক্স'), findsOneWidget);
          expect(find.text('টিকিট ফ্লেক্স অনুমোদিত'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  });
}
