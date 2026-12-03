import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/data/services/demo_bus_layout_catalog_impl.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_details_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_acquire_connecting_seat_hold_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_acquire_direct_seat_hold_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_get_connection_details_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_get_trip_details_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_get_trip_seat_map_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_release_seat_holds_usecase.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/seat_selection_bloc.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/seat_selection_event.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/seat_selection_state.dart';
import 'package:mocktail/mocktail.dart';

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

class _FakeClock implements IBookingClock {
  _FakeClock(this.currentUtcMs);

  int currentUtcMs;

  @override
  int nowUtcMs() => currentUtcMs;
}

void main() {
  late _MockGetTripDetailsUsecase getTripDetails;
  late _MockGetConnectionDetailsUsecase getConnectionDetails;
  late _MockGetTripSeatMapUsecase getTripSeatMap;
  late _MockAcquireDirectSeatHoldUsecase acquireDirect;
  late _MockAcquireConnectingSeatHoldUsecase acquireConnecting;
  late _MockReleaseSeatHoldsUsecase releaseHolds;
  late DemoBusLayoutCatalogImpl layoutCatalog;
  late _FakeClock clock;

  final baseNowUtcMs = DateTime.utc(2026, 12, 2, 12, 0).millisecondsSinceEpoch;

  TripDetailsEntity buildTrip({
    required String tripId,
    String busType = 'non_ac',
    int fareMinor = 75000,
    String originName = 'Dhaka',
    String destName = 'Chattogram',
  }) {
    return TripDetailsEntity(
      tripId: tripId,
      routeId: 'route_1',
      operator: const TripOperatorEntity(
        id: 'op_demo_jatranova',
        name: 'JatraNova Demo Coach',
        isVerified: true,
        allowsExchange: true,
        exchangeCutoffMinutes: 120,
        cancellationPolicy: CancellationPolicyEntity(
          gte24HoursPercent: 100,
          gte6HoursPercent: 75,
          lt6HoursPercent: 0,
        ),
      ),
      busName: 'Demo Bus',
      busType: busType,
      origin: TripStopPointEntity(
        stopId: 'stop_origin',
        cityCode: 'ORI',
        cityName: originName,
        terminalPoint: 'Counter A',
      ),
      destination: TripStopPointEntity(
        stopId: 'stop_dest',
        cityCode: 'DST',
        cityName: destName,
        terminalPoint: 'Counter B',
      ),
      departureAt: DateTime(2026, 12, 3, 8, 0),
      arrivalAt: DateTime(2026, 12, 3, 14, 0),
      facilities: const <String>['ac'],
      fareMinor: fareMinor,
      totalSeats: 16,
      availableSeats: 13,
    );
  }

  TripSeatMapEntity buildSeatMap(
    String tripId, {
    Set<String> heldBySelf = const <String>{},
    DateTime? holdExpiry,
  }) {
    const cols = <String>['A', 'B', 'C', 'D'];
    final seats = <TripSeatEntity>[];
    for (var i = 0; i < 16; i++) {
      final row = (i ~/ 4) + 1;
      final code = '${cols[i % 4]}$row';
      final seatId = '${tripId}_seat_$code';
      SeatAvailabilityStatus status;
      if (heldBySelf.contains(seatId)) {
        status = SeatAvailabilityStatus.heldBySelf;
      } else if (i == 0) {
        status = SeatAvailabilityStatus.blocked;
      } else if (i == 1) {
        status = SeatAvailabilityStatus.booked;
      } else if (i == 2) {
        status = SeatAvailabilityStatus.heldByOther;
      } else {
        status = SeatAvailabilityStatus.available;
      }
      seats.add(
        TripSeatEntity(
          id: seatId,
          tripId: tripId,
          seatNumber: code,
          status: status,
          holdExpiry: status == SeatAvailabilityStatus.heldBySelf
              ? holdExpiry
              : null,
        ),
      );
    }
    return TripSeatMapEntity(
      tripId: tripId,
      seats: seats,
      activeHoldExpiry: heldBySelf.isNotEmpty ? holdExpiry : null,
    );
  }

  SeatSelectionBloc createBloc() => SeatSelectionBloc(
    getTripDetails,
    getConnectionDetails,
    getTripSeatMap,
    acquireDirect,
    acquireConnecting,
    releaseHolds,
    layoutCatalog,
    clock,
  );

  setUp(() {
    getTripDetails = _MockGetTripDetailsUsecase();
    getConnectionDetails = _MockGetConnectionDetailsUsecase();
    getTripSeatMap = _MockGetTripSeatMapUsecase();
    acquireDirect = _MockAcquireDirectSeatHoldUsecase();
    acquireConnecting = _MockAcquireConnectingSeatHoldUsecase();
    releaseHolds = _MockReleaseSeatHoldsUsecase();
    layoutCatalog = DemoBusLayoutCatalogImpl();
    clock = _FakeClock(baseNowUtcMs);
  });

  group('SeatSelectionBloc', () {
    test(
      'enforces required seatCount (infants excluded), ignores blocked/booked/foreign seats, does not start countdown on local select, and starts 5-min countdown only after hold succeeds',
      () async {
        const tripId = 'trip_dac_cgp_d0';
        final expiry = DateTime.fromMillisecondsSinceEpoch(
          baseNowUtcMs + 300000,
          isUtc: true,
        ).toLocal();
        when(
          () => getTripDetails(tripId: tripId, languageCode: 'en'),
        ).thenAnswer(
          (_) async =>
              Right<Failure, TripDetailsEntity>(buildTrip(tripId: tripId)),
        );
        when(() => getTripSeatMap(tripId: tripId)).thenAnswer(
          (_) async => Right<Failure, TripSeatMapEntity>(buildSeatMap(tripId)),
        );
        when(
          () => acquireDirect(
            tripId: tripId,
            seatIds: const <String>[
              'trip_dac_cgp_d0_seat_D1',
              'trip_dac_cgp_d0_seat_A2',
            ],
          ),
        ).thenAnswer(
          (_) async => Right<Failure, TripSeatMapEntity>(
            buildSeatMap(
              tripId,
              heldBySelf: const <String>{
                'trip_dac_cgp_d0_seat_D1',
                'trip_dac_cgp_d0_seat_A2',
              },
              holdExpiry: expiry,
            ),
          ),
        );
        final bloc = createBloc();
        addTearDown(bloc.close);

        bloc.add(
          const SeatSelectionStarted(
            isConnecting: false,
            leg1TripId: 'trip_dac_cgp_d0',
            requiredSeatCount: 2,
            infantCount: 1,
            languageCode: 'en',
          ),
        );
        await Future<void>.delayed(Duration.zero);
        // Unavailable taps ignored
        bloc.add(
          const SeatSelectionSeatToggled(
            legIndex: 0,
            seatId: 'trip_dac_cgp_d0_seat_A1',
          ),
        );
        bloc.add(
          const SeatSelectionSeatToggled(
            legIndex: 0,
            seatId: 'trip_dac_cgp_d0_seat_B1',
          ),
        );
        bloc.add(
          const SeatSelectionSeatToggled(
            legIndex: 0,
            seatId: 'trip_dac_cgp_d0_seat_C1',
          ),
        );
        // Valid 1st & 2nd seat taps + attempt 3rd exceeding requiredSeatCount=2
        bloc.add(
          const SeatSelectionSeatToggled(
            legIndex: 0,
            seatId: 'trip_dac_cgp_d0_seat_D1',
          ),
        );
        bloc.add(
          const SeatSelectionSeatToggled(
            legIndex: 0,
            seatId: 'trip_dac_cgp_d0_seat_A2',
          ),
        );
        bloc.add(
          const SeatSelectionSeatToggled(
            legIndex: 0,
            seatId: 'trip_dac_cgp_d0_seat_B2',
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.hasActiveHold, isFalse);
        expect(bloc.state.remainingHoldSeconds, 0);

        // Confirm & acquire hold
        bloc.add(const SeatSelectionConfirmHoldRequested());
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.status, SeatSelectionStatus.holdConfirmed);
        expect(bloc.state.requiredSeatCount, 2);
        expect(bloc.state.infantCount, 1);
        expect(bloc.state.hasActiveHold, isTrue);
        expect(bloc.state.remainingHoldSeconds, 300);
        expect(bloc.state.selectedLeg1SeatIds, const <String>[
          'trip_dac_cgp_d0_seat_D1',
          'trip_dac_cgp_d0_seat_A2',
        ]);
        verify(
          () => acquireDirect(
            tripId: 'trip_dac_cgp_d0',
            seatIds: const <String>[
              'trip_dac_cgp_d0_seat_D1',
              'trip_dac_cgp_d0_seat_A2',
            ],
          ),
        ).called(1);
      },
    );

    test(
      'never starts countdown before hold confirmation and refreshes availability when direct hold conflicts',
      () async {
        const tripId = 'trip_dac_cgp_d0';
        when(
          () => getTripDetails(tripId: tripId, languageCode: 'en'),
        ).thenAnswer(
          (_) async =>
              Right<Failure, TripDetailsEntity>(buildTrip(tripId: tripId)),
        );
        when(() => getTripSeatMap(tripId: tripId)).thenAnswer((_) async {
          return Right<Failure, TripSeatMapEntity>(buildSeatMap(tripId));
        });
        when(
          () => acquireDirect(
            tripId: tripId,
            seatIds: const <String>['trip_dac_cgp_d0_seat_D1'],
          ),
        ).thenAnswer(
          (_) async => const Left<Failure, TripSeatMapEntity>(
            Failure(type: FailureType.conflict, code: 'seat_unavailable'),
          ),
        );
        final bloc = createBloc();
        addTearDown(bloc.close);

        bloc.add(
          const SeatSelectionStarted(
            isConnecting: false,
            leg1TripId: 'trip_dac_cgp_d0',
            requiredSeatCount: 1,
            languageCode: 'en',
          ),
        );
        await Future<void>.delayed(Duration.zero);
        bloc.add(
          const SeatSelectionSeatToggled(
            legIndex: 0,
            seatId: 'trip_dac_cgp_d0_seat_D1',
          ),
        );
        await Future<void>.delayed(Duration.zero);
        // Before hold acquisition: countdown MUST NOT run
        expect(bloc.state.hasActiveHold, isFalse);
        expect(bloc.state.remainingHoldSeconds, 0);

        bloc.add(const SeatSelectionConfirmHoldRequested());
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.status, SeatSelectionStatus.loaded);
        expect(bloc.state.hasActiveHold, isFalse);
        expect(bloc.state.bannerFailure?.type, FailureType.conflict);
        verify(() => getTripSeatMap(tripId: 'trip_dac_cgp_d0')).called(2);
      },
    );

    test(
      'connecting journey: refreshes BOTH legs on atomic failure and starts shared countdown on success',
      () async {
        const l1 = 'trip_dac_rnp_d0';
        const l2 = 'trip_rnp_bgr_d0';
        final leg1Trip = buildTrip(
          tripId: l1,
          busType: 'ac_business',
          fareMinor: 95000,
          originName: 'Dhaka',
          destName: 'Rangpur',
        );
        final leg2Trip = buildTrip(
          tripId: l2,
          busType: 'ac_business',
          fareMinor: 40000,
          originName: 'Rangpur',
          destName: 'Bogura',
        );
        when(
          () => getConnectionDetails(
            leg1TripId: l1,
            leg2TripId: l2,
            languageCode: 'en',
          ),
        ).thenAnswer(
          (_) async => Right<Failure, ConnectionDetailsEntity>(
            ConnectionDetailsEntity(
              operator: leg1Trip.operator,
              leg1: leg1Trip,
              leg2: leg2Trip,
              hubStopId: 'stop_rnp',
              hubStopName: 'Rangpur',
              transferInstructions: 'Change bus at Bay 2',
              minBufferMinutes: 30,
              maxBufferMinutes: 240,
              bufferMinutes: 60,
              totalFareMinor: 135000,
              minAvailableSeats: 13,
            ),
          ),
        );
        when(() => getTripSeatMap(tripId: l1)).thenAnswer(
          (_) async => Right<Failure, TripSeatMapEntity>(buildSeatMap(l1)),
        );
        when(() => getTripSeatMap(tripId: l2)).thenAnswer(
          (_) async => Right<Failure, TripSeatMapEntity>(buildSeatMap(l2)),
        );

        var attempts = 0;
        when(
          () => acquireConnecting(
            leg1TripId: l1,
            leg1SeatIds: const <String>['${l1}_seat_D1'],
            leg2TripId: l2,
            leg2SeatIds: const <String>['${l2}_seat_D1'],
          ),
        ).thenAnswer((_) async {
          attempts++;
          if (attempts == 1) {
            return const Left<Failure, ConnectingSeatHoldResultEntity>(
              Failure(type: FailureType.conflict, code: 'seat_unavailable'),
            );
          }
          final expiry = DateTime.fromMillisecondsSinceEpoch(
            baseNowUtcMs + 300000,
            isUtc: true,
          ).toLocal();
          return Right<Failure, ConnectingSeatHoldResultEntity>(
            ConnectingSeatHoldResultEntity(
              leg1SeatMap: buildSeatMap(
                l1,
                heldBySelf: const <String>{'${l1}_seat_D1'},
                holdExpiry: expiry,
              ),
              leg2SeatMap: buildSeatMap(
                l2,
                heldBySelf: const <String>{'${l2}_seat_D1'},
                holdExpiry: expiry,
              ),
              sharedHoldExpiry: expiry,
            ),
          );
        });
        final bloc = createBloc();
        addTearDown(bloc.close);

        bloc.add(
          const SeatSelectionStarted(
            isConnecting: true,
            leg1TripId: 'trip_dac_rnp_d0',
            leg2TripId: 'trip_rnp_bgr_d0',
            requiredSeatCount: 1,
            languageCode: 'en',
          ),
        );
        await Future<void>.delayed(Duration.zero);
        bloc.add(
          const SeatSelectionSeatToggled(
            legIndex: 0,
            seatId: 'trip_dac_rnp_d0_seat_D1',
          ),
        );
        bloc.add(const SeatSelectionLegSwitched(1));
        bloc.add(
          const SeatSelectionSeatToggled(
            legIndex: 1,
            seatId: 'trip_rnp_bgr_d0_seat_D1',
          ),
        );
        // Attempt 1 fails -> refreshes both legs cleanly
        bloc.add(const SeatSelectionConfirmHoldRequested());
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.bannerFailure?.type, FailureType.conflict);
        expect(bloc.state.hasActiveHold, isFalse);

        // Attempt 2 succeeds
        bloc.add(const SeatSelectionConfirmHoldRequested());
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.status, SeatSelectionStatus.holdConfirmed);
        expect(bloc.state.hasActiveHold, isTrue);
        expect(bloc.state.remainingHoldSeconds, 300);
        verify(() => getTripSeatMap(tripId: 'trip_dac_rnp_d0')).called(2);
        verify(() => getTripSeatMap(tripId: 'trip_rnp_bgr_d0')).called(2);
      },
    );

    test(
      'handles hold expiry cleanly by refreshing availability and clearing active hold',
      () async {
        const tripId = 'trip_dac_cgp_d0';
        final expiry = DateTime.fromMillisecondsSinceEpoch(
          baseNowUtcMs + 300000,
          isUtc: true,
        ).toLocal();
        var calls = 0;
        when(
          () => getTripDetails(tripId: tripId, languageCode: 'en'),
        ).thenAnswer(
          (_) async =>
              Right<Failure, TripDetailsEntity>(buildTrip(tripId: tripId)),
        );
        when(() => getTripSeatMap(tripId: tripId)).thenAnswer((_) async {
          calls++;
          if (calls == 1) {
            return Right<Failure, TripSeatMapEntity>(
              buildSeatMap(
                tripId,
                heldBySelf: const <String>{'${tripId}_seat_D1'},
                holdExpiry: expiry,
              ),
            );
          }
          return Right<Failure, TripSeatMapEntity>(buildSeatMap(tripId));
        });
        final bloc = createBloc();
        addTearDown(bloc.close);

        bloc.add(
          const SeatSelectionStarted(
            isConnecting: false,
            leg1TripId: 'trip_dac_cgp_d0',
            requiredSeatCount: 1,
            languageCode: 'en',
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.hasActiveHold, isTrue);

        // Advance fake clock past 300,000ms and trigger tick -> expires
        clock.currentUtcMs = baseNowUtcMs + 300000;
        bloc.add(const SeatSelectionHoldTicked());
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.hasActiveHold, isFalse);
        expect(bloc.state.remainingHoldSeconds, 0);
        expect(bloc.state.selectedLeg1SeatIds, isEmpty);
        expect(bloc.state.bannerFailure?.type, FailureType.holdExpired);
      },
    );
  });
}
