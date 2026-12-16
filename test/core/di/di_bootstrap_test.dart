import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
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
import 'package:jatra_nova/features/booking/presentation/bloc/booking_review_bloc.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/bus_details_bloc.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/connection_details_bloc.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/passenger_info_bloc.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/seat_selection_bloc.dart';
import 'package:jatra_nova/features/payment/data/datasources/demo_payment_local_datasource.dart';
import 'package:jatra_nova/features/payment/domain/repositories/i_demo_payment_repository.dart';
import 'package:jatra_nova/features/payment/domain/usecases/i_execute_demo_payment_usecase.dart';
import 'package:jatra_nova/features/payment/presentation/bloc/demo_payment_bloc.dart';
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
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_e_ticket_usecase.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/e_ticket_bloc.dart';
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
      expect(getIt.isRegistered<ETicketBloc>(), isTrue);
      expect(getIt<ETicketBloc>(), isA<ETicketBloc>());
      expect(identical(getIt<ETicketBloc>(), getIt<ETicketBloc>()), isFalse);
      expect(getIt.isRegistered<AppRoute>(), isTrue);
    },
  );
}
