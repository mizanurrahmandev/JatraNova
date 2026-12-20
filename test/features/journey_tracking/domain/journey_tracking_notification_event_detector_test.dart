import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_notification_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/tracking_stage.dart';
import 'package:jatra_nova/features/journey_tracking/domain/services/journey_tracking_notification_event_detector.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';

void main() {
  final baseUtc = DateTime.utc(2026, 12, 20, 8, 0);

  JourneyTrackingEntity buildEntity({
    required BookingType bookingType,
    required DemoTrackingStage stage,
    DemoTrackingStage? underlyingActiveStage,
    int? activeLegOrder,
    String ticketNumber = 'TKT-DET-1',
    String bookingNumber = 'JN-DET-1',
    bool isReadOnly = false,
    int leg1DelayMinutes = 0,
    int leg2DelayMinutes = 0,
  }) {
    final connecting = bookingType == BookingType.connecting;
    final legs = <JourneyTrackingLegEntity>[
      JourneyTrackingLegEntity(
        legOrder: 1,
        operatorName: 'Demo Green Line',
        busName: 'Highway Express',
        busType: 'ac_business',
        originName: 'Dhaka',
        destinationName: connecting ? 'Rangpur' : 'Chattogram',
        boardingPoint: 'Gabtoli',
        dropOffPoint: connecting ? 'Modern More' : 'Dampara',
        seatNumber: 'A1',
        boardingStatus: TicketLegBoardingStatus.pending,
        scheduledDepartureAtUtc: baseUtc,
        scheduledArrivalAtUtc: baseUtc.add(const Duration(hours: 5)),
        legStage: TrackingLegStage.departed,
        isPausedOnDelay: false,
        delayMinutes: leg1DelayMinutes,
        transferPoint: connecting ? 'Rangpur' : null,
        bufferMinutes: connecting ? 60 : null,
      ),
      if (connecting)
        JourneyTrackingLegEntity(
          legOrder: 2,
          operatorName: 'Demo Green Line',
          busName: 'North Shuttle',
          busType: 'non_ac',
          originName: 'Rangpur',
          destinationName: 'Bogura',
          boardingPoint: 'Modern More',
          dropOffPoint: 'Satmatha',
          seatNumber: 'B2',
          boardingStatus: TicketLegBoardingStatus.pending,
          scheduledDepartureAtUtc: baseUtc.add(const Duration(hours: 6)),
          scheduledArrivalAtUtc: baseUtc.add(const Duration(hours: 8)),
          legStage: TrackingLegStage.scheduled,
          isPausedOnDelay: false,
          delayMinutes: leg2DelayMinutes,
          transferPoint: 'Rangpur',
          bufferMinutes: 60,
        ),
    ];

    return JourneyTrackingEntity(
      ticketNumber: ticketNumber,
      bookingNumber: bookingNumber,
      bookingType: bookingType,
      bookingStatus: BookingStatus.confirmed,
      ticketStatus: TicketStatus.issued,
      stage: stage,
      underlyingActiveStage: underlyingActiveStage ?? stage,
      isReadOnly: isReadOnly,
      canAdvanceStage: !stage.isTerminal && !isReadOnly,
      canSimulateDelay: !stage.isTerminal && !isReadOnly,
      canResetTracking: !isReadOnly,
      activeLegOrder: activeLegOrder ?? (connecting ? 1 : 1),
      legs: legs,
      locationSnapshot: TrackingLocationSnapshot(
        currentSegmentStage: underlyingActiveStage ?? stage,
        currentStopName: connecting ? 'Rangpur' : 'Dhaka',
        currentPointName: connecting ? 'Modern More' : 'Gabtoli',
        nextStopKind: TrackingNextStopKind.finalDestination,
        nextStopName: connecting ? 'Bogura' : 'Chattogram',
        progressRatio: stage.progressRatioFor(bookingType),
      ),
      etaSummary: TrackingEtaSummary(
        availability: TrackingEtaAvailability.available,
        scheduledDepartureAtUtc: baseUtc,
        scheduledArrivalAtUtc: baseUtc.add(
          Duration(hours: connecting ? 8 : 5),
        ),
        leg1DelayMinutes: leg1DelayMinutes,
        leg2DelayMinutes: leg2DelayMinutes,
        totalEffectiveDelayMinutes: leg1DelayMinutes + leg2DelayMinutes,
      ),
      evaluatedAtUtc: baseUtc,
    );
  }

  group('JourneyTrackingNotificationEventDetector', () {
    test('detects Direct Departure in English and Bangla without leaking PII', () {
      final entity = buildEntity(
        bookingType: BookingType.direct,
        stage: DemoTrackingStage.departed,
      );

      final en = JourneyTrackingNotificationEventDetector.detect(
        trigger: JourneyTrackingNotificationTrigger.stageAdvanced,
        entity: entity,
        ownerUserId: 'user_rahim',
        languageCode: 'en',
      );
      expect(en, isNotNull);
      expect(en!.eventType, JourneyTrackingNotificationEventType.departure);
      expect(en.legOrder, 1);
      expect(en.title, 'Journey Departed');
      expect(en.body, contains('Dhaka'));
      expect(en.body, contains('Chattogram'));
      expect(en.body, isNot(contains('01711')));

      final bn = JourneyTrackingNotificationEventDetector.detect(
        trigger: JourneyTrackingNotificationTrigger.stageAdvanced,
        entity: entity,
        ownerUserId: 'user_rahim',
        languageCode: 'bn',
      );
      expect(bn, isNotNull);
      expect(bn!.title, 'যাত্রা শুরু হয়েছে');
      expect(bn.body, contains('Dhaka থেকে Chattogram'));
    });

    test('detects Transit Leg 1 Departure, Transfer Hub Arrival, Leg 2 Boarding, Leg 2 Departure, and Journey Completed with distinct leg keys', () {
      final leg1Dep = JourneyTrackingNotificationEventDetector.detect(
        trigger: JourneyTrackingNotificationTrigger.stageAdvanced,
        entity: buildEntity(
          bookingType: BookingType.connecting,
          stage: DemoTrackingStage.departed,
          activeLegOrder: 1,
        ),
        ownerUserId: 'user_rahim',
        languageCode: 'en',
      );
      expect(leg1Dep?.eventType, JourneyTrackingNotificationEventType.departure);
      expect(leg1Dep?.legOrder, 1);
      expect(leg1Dep?.title, 'Leg 1 Departed');

      final hubArr = JourneyTrackingNotificationEventDetector.detect(
        trigger: JourneyTrackingNotificationTrigger.stageAdvanced,
        entity: buildEntity(
          bookingType: BookingType.connecting,
          stage: DemoTrackingStage.arrivedAtTransferPoint,
          activeLegOrder: 1,
        ),
        ownerUserId: 'user_rahim',
        languageCode: 'en',
      );
      expect(
        hubArr?.eventType,
        JourneyTrackingNotificationEventType.transferHubArrival,
      );
      expect(hubArr?.body, contains('Rangpur'));

      final leg2Board = JourneyTrackingNotificationEventDetector.detect(
        trigger: JourneyTrackingNotificationTrigger.stageAdvanced,
        entity: buildEntity(
          bookingType: BookingType.connecting,
          stage: DemoTrackingStage.leg2Boarding,
          activeLegOrder: 2,
        ),
        ownerUserId: 'user_rahim',
        languageCode: 'en',
      );
      expect(
        leg2Board?.eventType,
        JourneyTrackingNotificationEventType.leg2Boarding,
      );
      expect(leg2Board?.legOrder, 2);

      final leg2Dep = JourneyTrackingNotificationEventDetector.detect(
        trigger: JourneyTrackingNotificationTrigger.stageAdvanced,
        entity: buildEntity(
          bookingType: BookingType.connecting,
          stage: DemoTrackingStage.leg2Departed,
          activeLegOrder: 2,
        ),
        ownerUserId: 'user_rahim',
        languageCode: 'bn',
      );
      expect(leg2Dep?.eventType, JourneyTrackingNotificationEventType.departure);
      expect(leg2Dep?.legOrder, 2);
      expect(leg2Dep?.title, 'ধাপ ২ যাত্রা শুরু হয়েছে');
      expect(leg2Dep?.dedupKey, isNot(equals(leg1Dep?.dedupKey)));

      final completed = JourneyTrackingNotificationEventDetector.detect(
        trigger: JourneyTrackingNotificationTrigger.stageAdvanced,
        entity: buildEntity(
          bookingType: BookingType.connecting,
          stage: DemoTrackingStage.completed,
          activeLegOrder: 2,
        ),
        ownerUserId: 'user_rahim',
        languageCode: 'bn',
      );
      expect(
        completed?.eventType,
        JourneyTrackingNotificationEventType.journeyCompleted,
      );
      expect(completed?.body, contains('Bogura'));
    });

    test('produces identical booking-level dedupKey across sibling passenger tickets of the same booking', () {
      final pass1 = JourneyTrackingNotificationEventDetector.detect(
        trigger: JourneyTrackingNotificationTrigger.stageAdvanced,
        entity: buildEntity(
          bookingType: BookingType.direct,
          stage: DemoTrackingStage.departed,
          ticketNumber: 'TKT-PASS-1',
          bookingNumber: 'JN-SHARED-99',
        ),
        ownerUserId: 'user_rahim',
        languageCode: 'en',
      );
      final pass2 = JourneyTrackingNotificationEventDetector.detect(
        trigger: JourneyTrackingNotificationTrigger.stageAdvanced,
        entity: buildEntity(
          bookingType: BookingType.direct,
          stage: DemoTrackingStage.departed,
          ticketNumber: 'TKT-PASS-2',
          bookingNumber: 'JN-SHARED-99',
        ),
        ownerUserId: 'user_rahim',
        languageCode: 'en',
      );

      expect(pass1, isNotNull);
      expect(pass2, isNotNull);
      expect(pass1!.dedupKey, pass2!.dedupKey);
      expect(pass1.notificationId, pass2.notificationId);
    });

    test('detects Simulated Delay for Direct and Transit (Leg 1 vs Transfer/Leg 2) and ignores non-notification stages and guests', () {
      final directDelay = JourneyTrackingNotificationEventDetector.detect(
        trigger: JourneyTrackingNotificationTrigger.delaySimulated,
        entity: buildEntity(
          bookingType: BookingType.direct,
          stage: DemoTrackingStage.delayed,
          underlyingActiveStage: DemoTrackingStage.inTransit,
          leg1DelayMinutes: 15,
        ),
        ownerUserId: 'user_rahim',
        languageCode: 'en',
      );
      expect(
        directDelay?.eventType,
        JourneyTrackingNotificationEventType.simulatedDelay,
      );
      expect(directDelay?.body, contains('+15 min'));

      final transitHubDelay = JourneyTrackingNotificationEventDetector.detect(
        trigger: JourneyTrackingNotificationTrigger.delaySimulated,
        entity: buildEntity(
          bookingType: BookingType.connecting,
          stage: DemoTrackingStage.delayed,
          underlyingActiveStage: DemoTrackingStage.transferWaiting,
          activeLegOrder: 1,
          leg2DelayMinutes: 15,
        ),
        ownerUserId: 'user_rahim',
        languageCode: 'bn',
      );
      expect(transitHubDelay?.legOrder, 2);
      expect(transitHubDelay?.body, contains('ধাপ ২'));
      expect(transitHubDelay?.body, contains('+১৫ মিনিট'));

      for (final stage in const <DemoTrackingStage>[
        DemoTrackingStage.scheduled,
        DemoTrackingStage.boarding,
        DemoTrackingStage.inTransit,
        DemoTrackingStage.approachingNextStop,
        DemoTrackingStage.transferWaiting,
        DemoTrackingStage.leg2InTransit,
        DemoTrackingStage.approachingDestination,
        DemoTrackingStage.unavailable,
      ]) {
        expect(
          JourneyTrackingNotificationEventDetector.detect(
            trigger: JourneyTrackingNotificationTrigger.stageAdvanced,
            entity: buildEntity(
              bookingType: BookingType.connecting,
              stage: stage,
            ),
            ownerUserId: 'user_rahim',
            languageCode: 'en',
          ),
          isNull,
        );
      }

      // Guest read-only entity never generates notifications.
      expect(
        JourneyTrackingNotificationEventDetector.detect(
          trigger: JourneyTrackingNotificationTrigger.stageAdvanced,
          entity: buildEntity(
            bookingType: BookingType.direct,
            stage: DemoTrackingStage.departed,
            isReadOnly: true,
          ),
          ownerUserId: 'user_rahim',
          languageCode: 'en',
        ),
        isNull,
      );
    });
  });
}
