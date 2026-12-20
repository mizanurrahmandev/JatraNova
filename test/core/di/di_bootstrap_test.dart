import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/utils/journey_notification_gateway.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:jatra_nova/core/utils/screen_protection_service.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/ticket_mutation_signal.dart';
import 'package:jatra_nova/features/journey_tracking/data/services/journey_tracking_notification_dedup_store.dart';
import 'package:jatra_nova/features/journey_tracking/domain/services/i_journey_tracking_notification_coordinator.dart';
import 'package:jatra_nova/features/journey_tracking/domain/services/i_journey_tracking_notification_tap_handler.dart';
import 'package:jatra_nova/features/authentication/data/datasources/auth_local_datasource.dart';
import 'package:jatra_nova/features/authentication/domain/repositories/i_auth_repository.dart';
import 'package:jatra_nova/features/authentication/domain/services/i_password_hasher.dart';
import 'package:jatra_nova/features/authentication/domain/usecases/i_get_user_by_id_usecase.dart';
import 'package:jatra_nova/features/authentication/domain/usecases/i_login_usecase.dart';
import 'package:jatra_nova/features/authentication/domain/usecases/i_register_usecase.dart';
import 'package:jatra_nova/features/booking/data/datasources/booking_draft_local_datasource.dart';
import 'package:jatra_nova/features/booking/data/datasources/booking_local_datasource.dart';
import 'package:jatra_nova/features/booking/domain/repositories/i_booking_draft_repository.dart';
import 'package:jatra_nova/features/booking/domain/repositories/i_booking_repository.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_hold_owner_provider.dart';
import 'package:jatra_nova/features/booking/domain/services/i_bus_layout_catalog.dart';
import 'package:jatra_nova/features/booking/domain/services/i_guest_session_store.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_acquire_connecting_seat_hold_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_acquire_direct_seat_hold_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_clear_booking_draft_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_get_connection_details_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_get_trip_details_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_get_trip_seat_map_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_handle_booking_auth_to_guest_transition_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_release_seat_holds_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_restore_booking_draft_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_save_booking_draft_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_verify_seat_holds_usecase.dart';
import 'package:jatra_nova/features/handover/domain/repositories/i_notifications_repository.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_accept_ticket_flex_request_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_cancel_ticket_flex_request_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_create_ticket_flex_request_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_decide_demo_operator_request_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_decline_ticket_flex_request_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_load_demo_operator_requests_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_load_notifications_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_load_receiver_ticket_flex_requests_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_load_sender_ticket_flex_requests_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_load_ticket_flex_eligibility_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_mark_all_notifications_read_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_mark_notification_read_usecase.dart';
import 'package:jatra_nova/features/handover/data/datasources/handover_local_datasource.dart';
import 'package:jatra_nova/features/handover/data/datasources/notifications_local_datasource.dart';
import 'package:jatra_nova/features/handover/domain/repositories/i_handover_repository.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/notifications_bloc.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_receiver_bloc.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_sender_bloc.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/demo_operator_flex_bloc.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/booking_review_bloc.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/bus_details_bloc.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/connection_details_bloc.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/passenger_info_bloc.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/seat_selection_bloc.dart';
import 'package:jatra_nova/features/payment/data/datasources/demo_payment_local_datasource.dart';
import 'package:jatra_nova/features/payment/domain/repositories/i_demo_payment_repository.dart';
import 'package:jatra_nova/features/payment/domain/usecases/i_execute_demo_payment_usecase.dart';
import 'package:jatra_nova/features/payment/presentation/bloc/demo_payment_bloc.dart';
import 'package:jatra_nova/features/journey_tracking/data/datasources/journey_tracking_local_datasource.dart';
import 'package:jatra_nova/features/journey_tracking/domain/repositories/i_journey_tracking_repository.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/i_advance_demo_tracking_stage_usecase.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/i_check_tracking_eligibility_usecase.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/i_load_journey_tracking_usecase.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/i_reset_demo_tracking_usecase.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/i_simulate_tracking_delay_usecase.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/bloc/journey_tracking_bloc.dart';
import 'package:jatra_nova/features/saved_passengers/data/datasources/saved_passenger_local_datasource.dart';
import 'package:jatra_nova/features/saved_passengers/domain/repositories/i_saved_passenger_repository.dart';
import 'package:jatra_nova/features/saved_passengers/domain/usecases/i_add_saved_passenger_usecase.dart';
import 'package:jatra_nova/features/saved_passengers/domain/usecases/i_delete_saved_passenger_usecase.dart';
import 'package:jatra_nova/features/saved_passengers/domain/usecases/i_get_saved_passenger_by_id_usecase.dart';
import 'package:jatra_nova/features/saved_passengers/domain/usecases/i_get_saved_passengers_usecase.dart';
import 'package:jatra_nova/features/saved_passengers/domain/usecases/i_update_saved_passenger_usecase.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/bloc/saved_passengers_bloc.dart';
import 'package:jatra_nova/features/search/presentation/bloc/search_bloc.dart';
import 'package:jatra_nova/features/tickets/data/services/secure_key_value_store.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_e_ticket_pdf_exporter.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_qr_key_dependency_checker.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_qr_master_key_store.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_qr_token_cipher.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_qr_token_generator.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_qr_token_service.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_cancel_ticket_usecase.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_booking_history_usecase.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_cancellation_preview_usecase.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_e_ticket_usecase.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_my_tickets_usecase.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_ticket_details_usecase.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_simulate_demo_refund_completion_usecase.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/booking_history_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/demo_refund_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/e_ticket_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/my_tickets_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_cancellation_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_details_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/tickets_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    await getIt.reset();
    await AppDatabase.configureForTesting(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  tearDown(() async {
    await getIt.reset();
    await AppDatabase.resetConfiguration();
  });

  test(
    'configureInjection registers Phase 1 and Phase 2 dependencies',
    () async {
      await configureInjection();

      expect(getIt.isRegistered<SharedPreferences>(), isTrue);
      expect(getIt.isRegistered<AppDatabase>(), isTrue);
      expect(getIt.isRegistered<Database>(), isTrue);
      expect(getIt.isRegistered<IPreferencesService>(), isTrue);
      expect(getIt.isRegistered<LocaleBloc>(), isTrue);
      expect(getIt.isRegistered<SessionBloc>(), isTrue);
      expect(getIt<SessionBloc>(), isA<SessionBloc>());
      expect(getIt.isRegistered<SearchBloc>(), isTrue);
      expect(identical(getIt<SearchBloc>(), getIt<SearchBloc>()), isTrue);
      expect(getIt.isRegistered<IPasswordHasher>(), isTrue);
      expect(getIt.isRegistered<IAuthLocalDataSource>(), isTrue);
      expect(getIt.isRegistered<IAuthRepository>(), isTrue);
      expect(getIt.isRegistered<IRegisterUsecase>(), isTrue);
      expect(getIt.isRegistered<ILoginUsecase>(), isTrue);
      expect(getIt.isRegistered<IGetUserByIdUsecase>(), isTrue);
      expect(getIt.isRegistered<ISavedPassengerLocalDataSource>(), isTrue);
      expect(getIt.isRegistered<ISavedPassengerRepository>(), isTrue);
      expect(getIt.isRegistered<IGetSavedPassengersUsecase>(), isTrue);
      expect(getIt.isRegistered<IGetSavedPassengerByIdUsecase>(), isTrue);
      expect(getIt.isRegistered<IAddSavedPassengerUsecase>(), isTrue);
      expect(getIt.isRegistered<IUpdateSavedPassengerUsecase>(), isTrue);
      expect(getIt.isRegistered<IDeleteSavedPassengerUsecase>(), isTrue);
      expect(getIt.isRegistered<SavedPassengersBloc>(), isTrue);
      expect(getIt<SavedPassengersBloc>(), isA<SavedPassengersBloc>());
      expect(getIt.isRegistered<IBookingClock>(), isTrue);
      expect(getIt.isRegistered<IGuestSessionStore>(), isTrue);
      expect(getIt.isRegistered<IBookingHoldOwnerProvider>(), isTrue);
      expect(getIt.isRegistered<IBusLayoutCatalog>(), isTrue);
      expect(getIt.isRegistered<IBookingLocalDataSource>(), isTrue);
      expect(getIt.isRegistered<IBookingRepository>(), isTrue);
      expect(getIt.isRegistered<IBookingDraftLocalDataSource>(), isTrue);
      expect(getIt.isRegistered<IBookingDraftRepository>(), isTrue);
      expect(getIt.isRegistered<ISaveBookingDraftUsecase>(), isTrue);
      expect(getIt.isRegistered<IClearBookingDraftUsecase>(), isTrue);
      expect(getIt.isRegistered<IRestoreBookingDraftUsecase>(), isTrue);
      expect(
        getIt.isRegistered<IHandleBookingAuthToGuestTransitionUsecase>(),
        isTrue,
      );
      expect(getIt.isRegistered<IGetTripDetailsUsecase>(), isTrue);
      expect(getIt.isRegistered<IGetConnectionDetailsUsecase>(), isTrue);
      expect(getIt.isRegistered<IGetTripSeatMapUsecase>(), isTrue);
      expect(getIt.isRegistered<IAcquireDirectSeatHoldUsecase>(), isTrue);
      expect(getIt.isRegistered<IAcquireConnectingSeatHoldUsecase>(), isTrue);
      expect(getIt.isRegistered<IReleaseSeatHoldsUsecase>(), isTrue);
      expect(getIt.isRegistered<IVerifySeatHoldsUsecase>(), isTrue);
      expect(getIt.isRegistered<BusDetailsBloc>(), isTrue);
      expect(getIt<BusDetailsBloc>(), isA<BusDetailsBloc>());
      expect(getIt.isRegistered<ConnectionDetailsBloc>(), isTrue);
      expect(getIt<ConnectionDetailsBloc>(), isA<ConnectionDetailsBloc>());
      expect(getIt.isRegistered<SeatSelectionBloc>(), isTrue);
      expect(getIt<SeatSelectionBloc>(), isA<SeatSelectionBloc>());
      expect(getIt.isRegistered<PassengerInfoBloc>(), isTrue);
      expect(getIt<PassengerInfoBloc>(), isA<PassengerInfoBloc>());
      expect(
        identical(getIt<PassengerInfoBloc>(), getIt<PassengerInfoBloc>()),
        isFalse,
      );
      expect(getIt.isRegistered<BookingReviewBloc>(), isTrue);
      expect(getIt<BookingReviewBloc>(), isA<BookingReviewBloc>());
      expect(
        identical(getIt<BookingReviewBloc>(), getIt<BookingReviewBloc>()),
        isFalse,
      );
      expect(getIt.isRegistered<IDemoPaymentLocalDataSource>(), isTrue);
      expect(getIt.isRegistered<IDemoPaymentRepository>(), isTrue);
      expect(getIt.isRegistered<IExecuteDemoPaymentUsecase>(), isTrue);
      expect(getIt.isRegistered<DemoPaymentBloc>(), isTrue);
      expect(getIt<DemoPaymentBloc>(), isA<DemoPaymentBloc>());
      expect(
        identical(getIt<DemoPaymentBloc>(), getIt<DemoPaymentBloc>()),
        isFalse,
      );
      expect(getIt.isRegistered<FlutterSecureStorage>(), isTrue);
      expect(getIt.isRegistered<ISecureKeyValueStore>(), isTrue);
      expect(getIt.isRegistered<IQrKeyDependencyChecker>(), isTrue);
      expect(getIt.isRegistered<IQrTokenGenerator>(), isTrue);
      expect(getIt.isRegistered<IQrMasterKeyStore>(), isTrue);
      expect(getIt.isRegistered<IQrTokenCipher>(), isTrue);
      expect(getIt.isRegistered<IQrTokenService>(), isTrue);
      expect(getIt<IQrTokenService>(), isA<IQrTokenService>());
      expect(
        identical(getIt<IQrTokenService>(), getIt<IQrTokenService>()),
        isTrue,
      );
      expect(getIt.isRegistered<IETicketPdfExporter>(), isTrue);
      expect(getIt.isRegistered<ILoadETicketUsecase>(), isTrue);
      expect(getIt.isRegistered<ILoadBookingHistoryUsecase>(), isTrue);
      expect(getIt.isRegistered<ILoadMyTicketsUsecase>(), isTrue);
      expect(getIt.isRegistered<ILoadTicketDetailsUsecase>(), isTrue);
      expect(getIt.isRegistered<ILoadCancellationPreviewUsecase>(), isTrue);
      expect(getIt.isRegistered<ICancelTicketUsecase>(), isTrue);
      expect(
        getIt.isRegistered<ISimulateDemoRefundCompletionUsecase>(),
        isTrue,
      );
      expect(getIt.isRegistered<ETicketBloc>(), isTrue);
      expect(getIt<ETicketBloc>(), isA<ETicketBloc>());
      expect(identical(getIt<ETicketBloc>(), getIt<ETicketBloc>()), isFalse);
      expect(getIt.isRegistered<MyTicketsBloc>(), isTrue);
      expect(getIt<MyTicketsBloc>(), isA<MyTicketsBloc>());
      expect(
        identical(getIt<MyTicketsBloc>(), getIt<MyTicketsBloc>()),
        isFalse,
      );
      expect(getIt.isRegistered<TicketsBloc>(), isTrue);
      expect(getIt<TicketsBloc>(), isA<TicketsBloc>());
      expect(identical(getIt<TicketsBloc>(), getIt<TicketsBloc>()), isFalse);
      expect(getIt.isRegistered<TicketDetailsBloc>(), isTrue);
      expect(getIt<TicketDetailsBloc>(), isA<TicketDetailsBloc>());
      expect(
        identical(getIt<TicketDetailsBloc>(), getIt<TicketDetailsBloc>()),
        isFalse,
      );
      expect(getIt.isRegistered<BookingHistoryBloc>(), isTrue);
      expect(getIt<BookingHistoryBloc>(), isA<BookingHistoryBloc>());
      expect(
        identical(getIt<BookingHistoryBloc>(), getIt<BookingHistoryBloc>()),
        isFalse,
      );
      expect(getIt.isRegistered<TicketCancellationBloc>(), isTrue);
      expect(getIt<TicketCancellationBloc>(), isA<TicketCancellationBloc>());
      expect(
        identical(
          getIt<TicketCancellationBloc>(),
          getIt<TicketCancellationBloc>(),
        ),
        isFalse,
      );
      expect(getIt.isRegistered<DemoRefundBloc>(), isTrue);
      expect(getIt<DemoRefundBloc>(), isA<DemoRefundBloc>());
      expect(
        identical(getIt<DemoRefundBloc>(), getIt<DemoRefundBloc>()),
        isFalse,
      );
      expect(getIt.isRegistered<ILoadTicketFlexEligibilityUsecase>(), isTrue);
      expect(getIt.isRegistered<ICreateTicketFlexRequestUsecase>(), isTrue);
      expect(getIt.isRegistered<ICancelTicketFlexRequestUsecase>(), isTrue);
      expect(
        getIt.isRegistered<ILoadSenderTicketFlexRequestsUsecase>(),
        isTrue,
      );
      expect(
        getIt.isRegistered<ILoadReceiverTicketFlexRequestsUsecase>(),
        isTrue,
      );
      expect(getIt.isRegistered<IAcceptTicketFlexRequestUsecase>(), isTrue);
      expect(getIt.isRegistered<IDeclineTicketFlexRequestUsecase>(), isTrue);
      expect(getIt.isRegistered<ILoadDemoOperatorRequestsUsecase>(), isTrue);
      expect(getIt.isRegistered<IDecideDemoOperatorRequestUsecase>(), isTrue);
      expect(getIt.isRegistered<IHandoverLocalDataSource>(), isTrue);
      expect(getIt.isRegistered<IHandoverRepository>(), isTrue);
      expect(getIt.isRegistered<INotificationsLocalDataSource>(), isTrue);
      expect(getIt.isRegistered<INotificationsRepository>(), isTrue);
      expect(getIt.isRegistered<ILoadNotificationsUsecase>(), isTrue);
      expect(getIt.isRegistered<IMarkNotificationReadUsecase>(), isTrue);
      expect(getIt.isRegistered<IMarkAllNotificationsReadUsecase>(), isTrue);
      expect(getIt.isRegistered<IJourneyTrackingLocalDataSource>(), isTrue);
      expect(getIt.isRegistered<IJourneyTrackingRepository>(), isTrue);
      expect(getIt.isRegistered<ICheckTrackingEligibilityUsecase>(), isTrue);
      expect(getIt.isRegistered<ILoadJourneyTrackingUsecase>(), isTrue);
      expect(getIt.isRegistered<IAdvanceDemoTrackingStageUsecase>(), isTrue);
      expect(getIt.isRegistered<ISimulateTrackingDelayUsecase>(), isTrue);
      expect(getIt.isRegistered<IResetDemoTrackingUsecase>(), isTrue);
      expect(getIt.isRegistered<JourneyTrackingBloc>(), isTrue);
      expect(getIt<JourneyTrackingBloc>(), isA<JourneyTrackingBloc>());
      expect(
        identical(getIt<JourneyTrackingBloc>(), getIt<JourneyTrackingBloc>()),
        isFalse,
      );
      expect(getIt.isRegistered<TicketMutationSignal>(), isTrue);
      expect(getIt.isRegistered<TicketFlexSenderBloc>(), isTrue);
      expect(getIt<TicketFlexSenderBloc>(), isA<TicketFlexSenderBloc>());
      expect(
        identical(getIt<TicketFlexSenderBloc>(), getIt<TicketFlexSenderBloc>()),
        isFalse,
      );
      expect(getIt.isRegistered<TicketFlexReceiverBloc>(), isTrue);
      expect(getIt<TicketFlexReceiverBloc>(), isA<TicketFlexReceiverBloc>());
      expect(
        identical(
          getIt<TicketFlexReceiverBloc>(),
          getIt<TicketFlexReceiverBloc>(),
        ),
        isFalse,
      );
      expect(getIt.isRegistered<DemoOperatorFlexBloc>(), isTrue);
      expect(getIt<DemoOperatorFlexBloc>(), isA<DemoOperatorFlexBloc>());
      expect(
        identical(getIt<DemoOperatorFlexBloc>(), getIt<DemoOperatorFlexBloc>()),
        isFalse,
      );
      expect(getIt.isRegistered<NotificationsBloc>(), isTrue);
      expect(getIt<NotificationsBloc>(), isA<NotificationsBloc>());
      expect(
        identical(getIt<NotificationsBloc>(), getIt<NotificationsBloc>()),
        isFalse,
      );
      expect(getIt.isRegistered<IJourneyNotificationGateway>(), isTrue);
      expect(getIt.isRegistered<IJourneyTrackingNotificationDedupStore>(), isTrue);
      expect(
        getIt.isRegistered<IJourneyTrackingNotificationCoordinator>(),
        isTrue,
      );
      expect(
        getIt.isRegistered<IJourneyTrackingNotificationTapHandler>(),
        isTrue,
      );
      expect(getIt.isRegistered<IScreenProtectionService>(), isTrue);
      expect(getIt.isRegistered<RouteObserver<PageRoute<dynamic>>>(), isTrue);
      expect(getIt.isRegistered<AppRoute>(), isTrue);
    },
  );
}
