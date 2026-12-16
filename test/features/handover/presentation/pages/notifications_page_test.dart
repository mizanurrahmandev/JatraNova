import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/features/handover/domain/entities/notification_entities.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_route_args.dart';
import 'package:jatra_nova/features/handover/domain/services/handover_calculator.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_load_receiver_ticket_flex_requests_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_load_sender_ticket_flex_requests_usecase.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/notifications_bloc.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/notifications_event.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/notifications_state.dart';
import 'package:jatra_nova/features/handover/presentation/pages/notifications_page.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class _MockNotificationsBloc extends Mock implements NotificationsBloc {}

class _FakeLoadReceiverRequests
    implements ILoadReceiverTicketFlexRequestsUsecase {
  _FakeLoadReceiverRequests(this.items);
  final List<ReceiverTicketFlexRequestEntity> items;

  @override
  Future<Either<Failure, List<ReceiverTicketFlexRequestEntity>>> call({
    required String languageCode,
  }) async => Right<Failure, List<ReceiverTicketFlexRequestEntity>>(items);
}

class _FakeLoadSenderRequests implements ILoadSenderTicketFlexRequestsUsecase {
  _FakeLoadSenderRequests(this.items);
  final List<SenderTicketFlexRequestEntity> items;

  @override
  Future<Either<Failure, List<SenderTicketFlexRequestEntity>>> call({
    required String languageCode,
  }) async => Right<Failure, List<SenderTicketFlexRequestEntity>>(items);
}

NotificationEntity _makeNotif({
  required String id,
  bool isRead = false,
  NotificationCategory category = NotificationCategory.exchange,
  String? recordType = 'ticket_exchange_request',
  String? recordId = 'req-1',
}) {
  return NotificationEntity(
    id: id,
    title: 'Notification $id',
    message: 'Message for $id',
    category: category,
    isRead: isRead,
    createdAt: DateTime.utc(2026, 12, 16, 10),
    relatedRecordType: recordType,
    relatedRecordId: recordId,
  );
}

ReceiverTicketFlexRequestEntity _recvItem(String id) =>
    ReceiverTicketFlexRequestEntity(
      requestId: id,
      senderDisplayName: 'Rahim',
      status: TicketFlexStatus.approved,
      createdAt: DateTime.utc(2026, 12, 16, 9),
      updatedAt: DateTime.utc(2026, 12, 16, 9),
      operatorName: 'Green Line',
      busName: 'GL Coach',
      originName: 'Dhaka',
      destinationName: 'Rajshahi',
      seatNumber: 'A1',
      departureAt: DateTime.utc(2026, 12, 22, 10),
      arrivalAt: DateTime.utc(2026, 12, 22, 16),
      originalTicketPriceMinor: 100000,
      revenueSplitPreview: const TicketFlexRevenueSplit(
        originalTicketPriceMinor: 100000,
        operatorShareMinor: 30000,
        exchangerShareMinor: 50000,
        platformShareMinor: 20000,
      ),
    );

SenderTicketFlexRequestEntity _senderItem(String id) =>
    SenderTicketFlexRequestEntity(
      requestId: id,
      originalTicketNumber: 'TKT-1',
      bookingNumber: 'BK-1',
      receiverNameSnapshot: 'Karim',
      receiverMobileSnapshot: '+8801722222222',
      status: TicketFlexStatus.pending,
      createdAt: DateTime.utc(2026, 12, 16, 9),
      updatedAt: DateTime.utc(2026, 12, 16, 9),
      operatorName: 'Green Line',
      busName: 'GL Coach',
      originName: 'Dhaka',
      destinationName: 'Rajshahi',
      seatNumber: 'A1',
      departureAt: DateTime.utc(2026, 12, 22, 10),
      originalTicketPriceMinor: 100000,
    );

Widget _wrapRouter({
  required Widget child,
  required List<String> navigated,
  Locale locale = const Locale('en'),
  ThemeMode themeMode = ThemeMode.light,
}) {
  final router = GoRouter(
    initialLocation: RoutePath.notifications,
    routes: <RouteBase>[
      GoRoute(path: RoutePath.notifications, builder: (_, _) => child),
      GoRoute(
        path: RoutePath.ticketFlexIncoming,
        builder: (_, state) {
          final args = state.extra as TicketFlexIncomingArgs?;
          navigated.add('incoming:${args?.highlightRequestId}');
          return const Scaffold(body: Text('Incoming Screen'));
        },
      ),
      GoRoute(
        path: RoutePath.exchange,
        builder: (_, state) {
          final args = state.extra as TicketFlexHubArgs?;
          navigated.add(
            'hub:${args?.initialTab.name}:${args?.highlightRequestId}',
          );
          return const Scaffold(body: Text('Hub Screen'));
        },
      ),
      GoRoute(
        path: RoutePath.myBookings,
        builder: (_, _) {
          navigated.add('bookings');
          return const Scaffold(body: Text('Bookings Screen'));
        },
      ),
      GoRoute(
        path: RoutePath.myTickets,
        builder: (_, _) {
          navigated.add('myTickets');
          return const Scaffold(body: Text('My Tickets Screen'));
        },
      ),
    ],
  );

  return ScreenUtilInit(
    designSize: const Size(375, 812),
    builder: (_, _) => MaterialApp.router(
      locale: locale,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
    ),
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(const NotificationsReset());
  });

  testWidgets(
    'NotificationsPage renders unread count, mark-one-read without navigation, mark-all-read, deep links, missing target, and session switch clear',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1125, 2436);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final bloc = _MockNotificationsBloc();
      final controller = StreamController<NotificationsState>.broadcast();
      final loaded = NotificationsState(
        status: NotificationsStatus.loaded,
        notifications: <NotificationEntity>[
          _makeNotif(id: 'n-recv', isRead: false, recordId: 'req-recv'),
          _makeNotif(id: 'n-send', isRead: false, recordId: 'req-send'),
          _makeNotif(id: 'n-miss', isRead: true, recordId: 'req-missing'),
        ],
      );
      when(() => bloc.stream).thenAnswer((_) => controller.stream);
      when(() => bloc.state).thenReturn(loaded);
      when(() => bloc.close()).thenAnswer((_) async {});

      final navigated = <String>[];
      await tester.pumpWidget(
        _wrapRouter(
          navigated: navigated,
          child: NotificationsPage(
            notificationsBloc: bloc,
            loadReceiverRequestsUsecase: _FakeLoadReceiverRequests(
              <ReceiverTicketFlexRequestEntity>[_recvItem('req-recv')],
            ),
            loadSenderRequestsUsecase: _FakeLoadSenderRequests(
              <SenderTicketFlexRequestEntity>[_senderItem('req-send')],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('2 unread'), findsOneWidget);

      // Mark single read icon does NOT trigger navigation
      await tester.tap(find.byKey(const Key('notification_mark_read_n-recv')));
      await tester.pumpAndSettle();
      verify(
        () => bloc.add(
          const NotificationsMarkReadRequested(notificationId: 'n-recv'),
        ),
      ).called(1);
      expect(navigated, isEmpty);

      // Mark all read dispatches event cleanly
      await tester.tap(
        find.byKey(const Key('notifications_mark_all_read_button')),
      );
      await tester.pumpAndSettle();
      verify(
        () => bloc.add(const NotificationsMarkAllReadRequested()),
      ).called(1);

      // Tap missing target -> neutral missing snackbar without navigating
      await tester.tap(find.byKey(const Key('notification_card_n-miss')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('notifications_missing_target_snackbar')),
        findsOneWidget,
      );
      expect(navigated, isEmpty);

      // Tap receiver Ticket Flex notification -> routes to Incoming with highlightRequestId
      await tester.tap(find.byKey(const Key('notification_card_n-recv')));
      await tester.pumpAndSettle();
      expect(navigated, contains('incoming:req-recv'));

      // Pop back to inbox and tap sender notification -> routes to Outgoing tab
      final navigatorState = tester.state<NavigatorState>(
        find.byType(Navigator),
      );
      navigatorState.pop();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('notification_card_n-send')));
      await tester.pumpAndSettle();
      expect(navigated, contains('hub:outgoing:req-send'));

      navigatorState.pop();
      await tester.pumpAndSettle();

      // Session switch to unauthenticated clears prior notifications immediately
      const unauthState = NotificationsState.unauthenticated();
      when(() => bloc.state).thenReturn(unauthState);
      controller.add(unauthState);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('notifications_unauthenticated_view')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('notification_card_n-recv')), findsNothing);

      await controller.close();
    },
  );

  testWidgets(
    'NotificationsPage renders Bangla empty state in Dark theme without overflow',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(960, 1920);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final bloc = _MockNotificationsBloc();
      const emptyState = NotificationsState(status: NotificationsStatus.empty);
      when(
        () => bloc.stream,
      ).thenAnswer((_) => const Stream<NotificationsState>.empty());
      when(() => bloc.state).thenReturn(emptyState);
      when(() => bloc.close()).thenAnswer((_) async {});

      await tester.pumpWidget(
        _wrapRouter(
          navigated: <String>[],
          themeMode: ThemeMode.dark,
          locale: const Locale('bn'),
          child: NotificationsPage(notificationsBloc: bloc),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('notifications_empty_view')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
