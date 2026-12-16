import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_cancellation_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/demo_refund_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/demo_refund_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/demo_refund_state.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/refund_status_page.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class _MockDemoRefundBloc extends Mock implements DemoRefundBloc {}

class _MockSessionBloc extends Mock implements SessionBloc {}

DemoRefundState _buildLoadedState({
  DemoRefundStatus status = DemoRefundStatus.loaded,
  TicketRefundStatus refundStatus = TicketRefundStatus.refundPendingDemo,
  BookingPaymentStatus bookingPaymentStatus = BookingPaymentStatus.paid,
  int refundPercentage = 100,
  int refundAmountMinor = 100000,
  FailureType? failureType,
  String? failureCode,
  bool includeSummary = true,
}) {
  final cancelledAt = DateTime.utc(2026, 12, 20, 8, 0);
  return DemoRefundState(
    status: status,
    ticketNumber: 'TKT-REF-001',
    bookingNumber: 'JN-REF-001',
    originalTicketPriceMinor: 100000,
    bookingPaymentStatus: bookingPaymentStatus,
    cancellationSummary: includeSummary
        ? TicketCancellationSummaryEntity(
            refundPercentage: refundPercentage,
            refundAmountMinor: refundAmountMinor,
            refundStatus: refundStatus,
            cancelledAt: cancelledAt,
            reason: 'Travel postponed',
          )
        : null,
    failureType: failureType,
    failureCode: failureCode,
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(const DemoRefundReset());
  });

  late _MockDemoRefundBloc refundBloc;
  late _MockSessionBloc sessionBloc;

  setUp(() async {
    await getIt.reset();
    refundBloc = _MockDemoRefundBloc();
    sessionBloc = _MockSessionBloc();
    getIt.registerFactory<DemoRefundBloc>(() => refundBloc);
    getIt.registerSingleton<SessionBloc>(sessionBloc);

    when(() => refundBloc.add(any())).thenReturn(null);
    when(() => refundBloc.close()).thenAnswer((_) async {});
    when(() => sessionBloc.state).thenReturn(
      const SessionState.authenticated(userId: 'user-a', isPersistent: false),
    );
    when(
      () => sessionBloc.stream,
    ).thenAnswer((_) => const Stream<SessionState>.empty());
  });

  tearDown(() async {
    await getIt.reset();
  });

  Widget buildApp({
    required DemoRefundState state,
    Stream<DemoRefundState>? stream,
    Locale locale = const Locale('en'),
    ThemeMode themeMode = ThemeMode.light,
  }) {
    final controller = StreamController<DemoRefundState>.broadcast();
    addTearDown(controller.close);
    when(() => refundBloc.state).thenReturn(state);
    when(
      () => refundBloc.stream,
    ).thenAnswer((_) => stream ?? controller.stream);

    final router = GoRouter(
      initialLocation: RoutePath.refundStatus,
      routes: <RouteBase>[
        GoRoute(
          path: RoutePath.refundStatus,
          builder: (_, _) => const RefundStatusPage(
            args: RefundStatusArgs(ticketNumber: 'TKT-REF-001'),
          ),
        ),
        GoRoute(
          path: RoutePath.login,
          builder: (_, _) => const Scaffold(body: Text('Login Route')),
        ),
      ],
    );
    addTearDown(router.dispose);

    return ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, _) => MaterialApp.router(
        locale: locale,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: themeMode,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        routerConfig: router,
      ),
    );
  }

  testWidgets(
    'pending demo state renders Simulate Demo Refund Completion button and confirms via dialog',
    (WidgetTester tester) async {
      await tester.pumpWidget(buildApp(state: _buildLoadedState()));
      await tester.pumpAndSettle();

      expect(find.text('Demo Refund Pending'), findsOneWidget);
      final simulateButton = find.byKey(
        const Key('refund_status_simulate_button'),
      );
      expect(simulateButton, findsOneWidget);

      await tester.ensureVisible(simulateButton);
      await tester.tap(simulateButton);
      await tester.pumpAndSettle();

      // Dismiss dialog first -> must not trigger completion.
      await tester.tap(
        find.byKey(const Key('confirmation_dialog_cancel_button')),
      );
      await tester.pumpAndSettle();
      verifyNever(
        () => refundBloc.add(any(that: isA<DemoRefundCompletionRequested>())),
      );

      // Confirm -> dispatches DemoRefundCompletionRequested.
      await tester.tap(simulateButton);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('confirmation_dialog_confirm_button')),
      );
      await tester.pumpAndSettle();

      verify(
        () => refundBloc.add(
          const DemoRefundCompletionRequested(languageCode: 'en'),
        ),
      ).called(1);
    },
  );

  testWidgets('completed demo state hides simulate action and avoids bank settlement claims', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      buildApp(
        state: _buildLoadedState(
          status: DemoRefundStatus.success,
          refundStatus: TicketRefundStatus.refundCompletedDemo,
          bookingPaymentStatus: BookingPaymentStatus.refundedDemo,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Demo Refund Completed!'), findsOneWidget);
    expect(
      find.byKey(const Key('refund_status_simulate_button')),
      findsNothing,
    );
    expect(find.textContaining('business days'), findsNothing);
    expect(find.text('Refunded (Demo)'), findsOneWidget);
  });

  testWidgets('no_refund_applicable state hides simulate action and shows 0% explanation', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      buildApp(
        state: _buildLoadedState(
          refundStatus: TicketRefundStatus.noRefundApplicable,
          bookingPaymentStatus: BookingPaymentStatus.paid,
          refundPercentage: 0,
          refundAmountMinor: 0,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No Refund Applicable'), findsWidgets);
    expect(
      find.byKey(const Key('refund_status_simulate_button')),
      findsNothing,
    );
  });

  testWidgets('conflict failure retains summary card and surfaces inline error safely', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      buildApp(
        state: _buildLoadedState(
          status: DemoRefundStatus.failure,
          failureType: FailureType.conflict,
          failureCode: 'refund_already_completed',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('refund_status_summary_card')), findsOneWidget);
    expect(
      find.byKey(const Key('refund_status_inline_error_banner')),
      findsOneWidget,
    );
    expect(
      find.text('This demo refund has already been completed.'),
      findsWidgets,
    );
  });

  testWidgets('handles loading, error retry, and unauthenticated views cleanly', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      buildApp(state: const DemoRefundState(status: DemoRefundStatus.loading)),
    );
    expect(find.byKey(const Key('refund_status_loading_view')), findsOneWidget);

    await tester.pumpWidget(
      buildApp(
        state: _buildLoadedState(
          status: DemoRefundStatus.failure,
          failureType: FailureType.database,
          includeSummary: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('refund_status_error_view')), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    verify(
      () => refundBloc.add(
        const DemoRefundStarted(
          ticketNumber: 'TKT-REF-001',
          languageCode: 'en',
          forceRefresh: true,
        ),
      ),
    ).called(1);

    await tester.pumpWidget(
      buildApp(state: const DemoRefundState.unauthenticated()),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('refund_status_unauthenticated_view')),
      findsOneWidget,
    );
  });

  testWidgets('renders cleanly in Bangla & Dark mode at 320x640 without overflow', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      buildApp(
        state: _buildLoadedState(),
        locale: const Locale('bn'),
        themeMode: ThemeMode.dark,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('রিফান্ডের অবস্থা'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
