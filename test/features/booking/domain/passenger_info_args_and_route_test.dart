import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/core/widgets/error_view.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_route_args.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_details_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/booking/domain/services/i_bus_layout_catalog.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_acquire_connecting_seat_hold_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_acquire_direct_seat_hold_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_get_connection_details_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_get_trip_details_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_get_trip_seat_map_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_release_seat_holds_usecase.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/passenger_info_bloc.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/passenger_info_state.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/seat_selection_bloc.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/seat_selection_event.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/seat_selection_state.dart';
import 'package:jatra_nova/features/booking/presentation/pages/passenger_information_page.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class _MockSessionBloc extends Mock implements SessionBloc {}

class _MockPassengerInfoBloc extends Mock implements PassengerInfoBloc {}

class _MockGetTripDetailsUsecase extends Mock
    implements IGetTripDetailsUsecase {}

class _MockGetConnectionDetailsUsecase extends Mock
    implements IGetConnectionDetailsUsecase {}

class _MockGetTripSeatMapUsecase extends Mock
    implements IGetTripSeatMapUsecase {}

class _MockAcquireDirectSeatHoldUsecase extends Mock
    implements IAcquireDirectSeatHoldUsecase {}

class _MockAcquireConnectingSeatHoldUsecase extends Mock
    implements IAcquireConnectingSeatHoldUsecase {}

class _MockReleaseSeatHoldsUsecase extends Mock
    implements IReleaseSeatHoldsUsecase {}

class _MockBusLayoutCatalog extends Mock implements IBusLayoutCatalog {}

class _FakeClock implements IBookingClock {
  @override
  int nowUtcMs() => 1700000000000;
}

void main() {
  group('SeatSelectionArgs & PassengerInfoArgs', () {
    test(
      'preserves exact adults, children, and infants across direct SeatSelectionArgs and PassengerInfoArgs',
      () {
        const breakdown = PassengerBreakdown(adults: 2, children: 2, infants: 1);
        const seatArgs = SeatSelectionArgs(
          isConnecting: false,
          leg1TripId: 'trip_1',
          requiredSeatCount: 4,
          infantCount: 1,
          passengerBreakdown: breakdown,
        );

        expect(seatArgs.passengerBreakdown, breakdown);
        expect(seatArgs.hasConsistentPassengerBreakdown, isTrue);

        const infoArgs = PassengerInfoArgs(
          isConnecting: false,
          leg1TripId: 'trip_1',
          passengerBreakdown: breakdown,
          leg1SelectedSeatIds: <String>['s1', 's2', 's3', 's4'],
        );

        expect(infoArgs.isValid, isTrue);
        expect(infoArgs.journeyType, BookingJourneyType.direct);
        expect(infoArgs.requiredSeatCount, 4);
        expect(infoArgs.infantCount, 1);
        expect(infoArgs.toSeatSelectionArgs(), seatArgs);
      },
    );

    test(
      'preserves connecting journey args, validation, and backward compatibility',
      () {
        const legacySeatArgs = SeatSelectionArgs(
          isConnecting: true,
          leg1TripId: 'trip_leg1',
          leg2TripId: 'trip_leg2',
          requiredSeatCount: 2,
          infantCount: 1,
        );
        expect(legacySeatArgs.passengerBreakdown, isNull);
        expect(legacySeatArgs.hasConsistentPassengerBreakdown, isTrue);

        const inconsistentSeatArgs = SeatSelectionArgs(
          isConnecting: false,
          leg1TripId: 'trip_1',
          requiredSeatCount: 3,
          infantCount: 0,
          passengerBreakdown: PassengerBreakdown(adults: 1, children: 1),
        );
        expect(inconsistentSeatArgs.hasConsistentPassengerBreakdown, isFalse);

        const breakdown = PassengerBreakdown(adults: 1, children: 1, infants: 1);
        const validConnecting = PassengerInfoArgs(
          isConnecting: true,
          leg1TripId: 'trip_leg1',
          leg2TripId: 'trip_leg2',
          passengerBreakdown: breakdown,
          leg1SelectedSeatIds: <String>['l1_s1', 'l1_s2'],
          leg2SelectedSeatIds: <String>['l2_s1', 'l2_s2'],
        );
        expect(validConnecting.isValid, isTrue);
        expect(validConnecting.journeyType, BookingJourneyType.connecting);
        expect(
          validConnecting.toSeatSelectionArgs().passengerBreakdown,
          breakdown,
        );

        const missingLeg2 = PassengerInfoArgs(
          isConnecting: true,
          leg1TripId: 'trip_leg1',
          passengerBreakdown: breakdown,
          leg1SelectedSeatIds: <String>['l1_s1', 'l1_s2'],
          leg2SelectedSeatIds: <String>['l2_s1', 'l2_s2'],
        );
        expect(missingLeg2.isValid, isFalse);

        const sameLegIds = PassengerInfoArgs(
          isConnecting: true,
          leg1TripId: 'trip_1',
          leg2TripId: 'trip_1',
          passengerBreakdown: breakdown,
          leg1SelectedSeatIds: <String>['s1', 's2'],
          leg2SelectedSeatIds: <String>['s3', 's4'],
        );
        expect(sameLegIds.isValid, isFalse);

        const duplicateSeat = PassengerInfoArgs(
          isConnecting: false,
          leg1TripId: 'trip_1',
          passengerBreakdown: breakdown,
          leg1SelectedSeatIds: <String>['s1', 's1'],
        );
        expect(duplicateSeat.isValid, isFalse);

        const wrongCount = PassengerInfoArgs(
          isConnecting: true,
          leg1TripId: 'trip_leg1',
          leg2TripId: 'trip_leg2',
          passengerBreakdown: breakdown,
          leg1SelectedSeatIds: <String>['l1_s1', 'l1_s2'],
          leg2SelectedSeatIds: <String>['l2_s1'],
        );
        expect(wrongCount.isValid, isFalse);

        const draftRestoreArgs = PassengerInfoArgs(
          isConnecting: false,
          leg1TripId: 'trip_1',
          passengerBreakdown: breakdown,
          restoreFromDraft: true,
        );
        expect(draftRestoreArgs.isValid, isTrue);
      },
    );
  });

  group('SeatSelectionBloc PassengerBreakdown preservation', () {
    late _MockGetTripDetailsUsecase getTripDetails;
    late _MockGetConnectionDetailsUsecase getConnectionDetails;
    late _MockGetTripSeatMapUsecase getTripSeatMap;
    late _MockAcquireDirectSeatHoldUsecase acquireDirect;
    late _MockAcquireConnectingSeatHoldUsecase acquireConnecting;
    late _MockReleaseSeatHoldsUsecase releaseHolds;
    late _MockBusLayoutCatalog catalog;

    setUp(() {
      getTripDetails = _MockGetTripDetailsUsecase();
      getConnectionDetails = _MockGetConnectionDetailsUsecase();
      getTripSeatMap = _MockGetTripSeatMapUsecase();
      acquireDirect = _MockAcquireDirectSeatHoldUsecase();
      acquireConnecting = _MockAcquireConnectingSeatHoldUsecase();
      releaseHolds = _MockReleaseSeatHoldsUsecase();
      catalog = _MockBusLayoutCatalog();
    });

    SeatSelectionBloc buildBloc() => SeatSelectionBloc(
      getTripDetails,
      getConnectionDetails,
      getTripSeatMap,
      acquireDirect,
      acquireConnecting,
      releaseHolds,
      catalog,
      _FakeClock(),
    );

    test(
      'preserves PassengerBreakdown with children > 0 on SeatSelectionLoaded',
      () async {
        const op = TripOperatorEntity(
          id: 'op1',
          name: 'Green Line',
          isVerified: true,
          allowsExchange: true,
          exchangeCutoffMinutes: 120,
          cancellationPolicy: CancellationPolicyEntity(
            gte24HoursPercent: 100,
            gte6HoursPercent: 75,
            lt6HoursPercent: 0,
          ),
        );
        final trip = TripDetailsEntity(
          tripId: 'trip_1',
          routeId: 'r1',
          operator: op,
          busName: 'Coach 1',
          busType: 'non_ac',
          origin: const TripStopPointEntity(
            stopId: 's1',
            cityCode: 'DAC',
            cityName: 'Dhaka',
            terminalPoint: 'Gabtoli',
          ),
          destination: const TripStopPointEntity(
            stopId: 's2',
            cityCode: 'CGP',
            cityName: 'Chattogram',
            terminalPoint: 'Dampara',
          ),
          departureAt: DateTime.utc(2026, 12, 16, 8),
          arrivalAt: DateTime.utc(2026, 12, 16, 14),
          facilities: const <String>[],
          fareMinor: 80000,
          totalSeats: 1,
          availableSeats: 1,
        );
        const seatMap = TripSeatMapEntity(
          tripId: 'trip_1',
          seats: <TripSeatEntity>[
            TripSeatEntity(
              id: 'seat_a1',
              tripId: 'trip_1',
              seatNumber: 'A1',
              status: SeatAvailabilityStatus.available,
            ),
          ],
        );
        const layout = BusLayout(
          id: 'layout_1',
          version: '1.0.0',
          coachTypeKey: 'non_ac',
          rendererKind: LayoutRendererKind.grid,
          decks: <DeckLayout>[
            DeckLayout(
              id: 'deck_1',
              deckOrder: 0,
              labelKey: 'main_deck',
              rendererKind: LayoutRendererKind.grid,
              rows: 1,
              columns: 1,
              elements: <LayoutElement>[
                LayoutElement(
                  id: 'el_a1',
                  type: LayoutElementType.seat,
                  seatCode: 'A1',
                  row: 0,
                  column: 0,
                ),
              ],
            ),
          ],
        );

        when(
          () => getTripDetails(tripId: 'trip_1', languageCode: 'en'),
        ).thenAnswer((_) async => Right<Failure, TripDetailsEntity>(trip));
        when(() => getTripSeatMap(tripId: 'trip_1')).thenAnswer(
          (_) async => const Right<Failure, TripSeatMapEntity>(seatMap),
        );
        when(
          () => catalog.resolveLayoutForCoachType('non_ac'),
        ).thenAnswer((_) async => const Right<Failure, BusLayout>(layout));

        final bloc = buildBloc();
        addTearDown(bloc.close);

        bloc.add(
          const SeatSelectionStarted(
            isConnecting: false,
            leg1TripId: 'trip_1',
            requiredSeatCount: 2,
            infantCount: 1,
            passengerBreakdown: PassengerBreakdown(
              adults: 1,
              children: 1,
              infants: 1,
            ),
            languageCode: 'en',
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.status, SeatSelectionStatus.loaded);
        expect(
          bloc.state.passengerBreakdown,
          const PassengerBreakdown(adults: 1, children: 1, infants: 1),
        );
      },
    );

    test(
      'fails validation if PassengerBreakdown disagrees with requiredSeatCount or infantCount',
      () async {
        final bloc = buildBloc();
        addTearDown(bloc.close);

        bloc.add(
          const SeatSelectionStarted(
            isConnecting: false,
            leg1TripId: 'trip_1',
            requiredSeatCount: 3,
            infantCount: 0,
            passengerBreakdown: PassengerBreakdown(
              adults: 1,
              children: 1,
              infants: 0,
            ),
            languageCode: 'en',
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.status, SeatSelectionStatus.failure);
        expect(bloc.state.fatalFailure?.code, 'invalid_seat_selection_args');
      },
    );
  });

  group('RoutePath.passengerInfo routing and validation', () {
    late _MockSessionBloc sessionBloc;

    setUp(() async {
      await getIt.reset();
      sessionBloc = _MockSessionBloc();
      when(() => sessionBloc.state).thenReturn(const SessionState.guest());
      when(
        () => sessionBloc.stream,
      ).thenAnswer((_) => const Stream<SessionState>.empty());

      final passengerInfoBloc = _MockPassengerInfoBloc();
      when(() => passengerInfoBloc.state).thenReturn(
        const PassengerInfoState(status: PassengerInfoStatus.loading),
      );
      when(
        () => passengerInfoBloc.stream,
      ).thenAnswer((_) => const Stream<PassengerInfoState>.empty());
      when(() => passengerInfoBloc.isClosed).thenReturn(false);
      when(() => passengerInfoBloc.close()).thenAnswer((_) async {});
      getIt.registerFactory<PassengerInfoBloc>(() => passengerInfoBloc);
    });

    tearDown(() async {
      await getIt.reset();
    });

    Widget wrapRouter(AppRoute appRoute) {
      return ScreenUtilInit(
        designSize: const Size(
          AppConstants.designWidth,
          AppConstants.designHeight,
        ),
        builder: (_, _) => MaterialApp.router(
          routerConfig: appRoute.router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      );
    }

    testWidgets(
      'navigates cleanly to RoutePath.passengerInfo with valid args and fails closed on invalid args',
      (WidgetTester tester) async {
        final appRoute = AppRoute(sessionBloc);
        const validArgs = PassengerInfoArgs(
          isConnecting: false,
          leg1TripId: 'trip_1',
          passengerBreakdown: PassengerBreakdown(
            adults: 1,
            children: 1,
            infants: 0,
          ),
          leg1SelectedSeatIds: <String>['s1', 's2'],
        );
        appRoute.router.go(RoutePath.passengerInfo, extra: validArgs);
        await tester.pumpWidget(wrapRouter(appRoute));
        await tester.pump();
        await tester.pump();

        expect(find.byType(PassengerInformationPage), findsOneWidget);
        expect(find.text('Passenger Details'), findsOneWidget);
        expect(find.byType(ErrorView), findsNothing);

        appRoute.router.go(RoutePath.passengerInfo);
        await tester.pump();
        await tester.pump();

        expect(
          find.byKey(const Key('invalid_route_args_error_view')),
          findsOneWidget,
        );
      },
    );
  });
}
