// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// **************************************************************************
// InjectableConfigGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'package:flutter/services.dart' as _i281;
import 'package:flutter_secure_storage/flutter_secure_storage.dart' as _i558;
import 'package:get_it/get_it.dart' as _i174;
import 'package:injectable/injectable.dart' as _i526;
import 'package:jatra_nova/core/database/app_database.dart' as _i810;
import 'package:jatra_nova/core/di/service_module.dart' as _i345;
import 'package:jatra_nova/core/localization/locale_bloc.dart' as _i953;
import 'package:jatra_nova/core/route/route_config.dart' as _i696;
import 'package:jatra_nova/core/theme/theme_bloc.dart' as _i16;
import 'package:jatra_nova/core/utils/app_exit_handler.dart' as _i23;
import 'package:jatra_nova/core/utils/preferences_service.dart' as _i833;
import 'package:jatra_nova/core/utils/session_bloc.dart' as _i1056;
import 'package:jatra_nova/features/authentication/data/datasources/auth_local_datasource.dart'
    as _i521;
import 'package:jatra_nova/features/authentication/data/repositories/auth_repository_impl.dart'
    as _i296;
import 'package:jatra_nova/features/authentication/data/services/salted_sha256_password_hasher.dart'
    as _i3;
import 'package:jatra_nova/features/authentication/domain/repositories/i_auth_repository.dart'
    as _i913;
import 'package:jatra_nova/features/authentication/domain/services/i_password_hasher.dart'
    as _i485;
import 'package:jatra_nova/features/authentication/domain/usecases/get_user_by_id_usecase_impl.dart'
    as _i949;
import 'package:jatra_nova/features/authentication/domain/usecases/i_get_user_by_id_usecase.dart'
    as _i324;
import 'package:jatra_nova/features/authentication/domain/usecases/i_login_usecase.dart'
    as _i576;
import 'package:jatra_nova/features/authentication/domain/usecases/i_register_usecase.dart'
    as _i972;
import 'package:jatra_nova/features/authentication/domain/usecases/login_usecase_impl.dart'
    as _i324;
import 'package:jatra_nova/features/authentication/domain/usecases/register_usecase_impl.dart'
    as _i285;
import 'package:jatra_nova/features/authentication/presentation/bloc/forgot_password_bloc.dart'
    as _i568;
import 'package:jatra_nova/features/authentication/presentation/bloc/login_bloc.dart'
    as _i654;
import 'package:jatra_nova/features/authentication/presentation/bloc/register_bloc.dart'
    as _i14;
import 'package:jatra_nova/features/booking/data/datasources/booking_draft_local_datasource.dart'
    as _i164;
import 'package:jatra_nova/features/booking/data/datasources/booking_local_datasource.dart'
    as _i1037;
import 'package:jatra_nova/features/booking/data/repositories/booking_draft_repository_impl.dart'
    as _i777;
import 'package:jatra_nova/features/booking/data/repositories/booking_repository_impl.dart'
    as _i227;
import 'package:jatra_nova/features/booking/data/services/booking_hold_owner_provider_impl.dart'
    as _i993;
import 'package:jatra_nova/features/booking/data/services/bundled_layout_asset_loader.dart'
    as _i453;
import 'package:jatra_nova/features/booking/data/services/demo_bus_layout_catalog_impl.dart'
    as _i400;
import 'package:jatra_nova/features/booking/data/services/guest_session_store_impl.dart'
    as _i210;
import 'package:jatra_nova/features/booking/data/services/json_first_bus_layout_catalog_impl.dart'
    as _i574;
import 'package:jatra_nova/features/booking/data/services/system_booking_clock.dart'
    as _i291;
import 'package:jatra_nova/features/booking/domain/repositories/i_booking_draft_repository.dart'
    as _i208;
import 'package:jatra_nova/features/booking/domain/repositories/i_booking_repository.dart'
    as _i138;
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart'
    as _i618;
import 'package:jatra_nova/features/booking/domain/services/i_booking_hold_owner_provider.dart'
    as _i535;
import 'package:jatra_nova/features/booking/domain/services/i_bus_layout_catalog.dart'
    as _i730;
import 'package:jatra_nova/features/booking/domain/services/i_guest_session_store.dart'
    as _i32;
import 'package:jatra_nova/features/booking/domain/usecases/acquire_connecting_seat_hold_usecase_impl.dart'
    as _i924;
import 'package:jatra_nova/features/booking/domain/usecases/acquire_direct_seat_hold_usecase_impl.dart'
    as _i261;
import 'package:jatra_nova/features/booking/domain/usecases/clear_booking_draft_usecase_impl.dart'
    as _i754;
import 'package:jatra_nova/features/booking/domain/usecases/get_connection_details_usecase_impl.dart'
    as _i470;
import 'package:jatra_nova/features/booking/domain/usecases/get_trip_details_usecase_impl.dart'
    as _i629;
import 'package:jatra_nova/features/booking/domain/usecases/get_trip_seat_map_usecase_impl.dart'
    as _i902;
import 'package:jatra_nova/features/booking/domain/usecases/handle_booking_auth_to_guest_transition_usecase_impl.dart'
    as _i392;
import 'package:jatra_nova/features/booking/domain/usecases/i_acquire_connecting_seat_hold_usecase.dart'
    as _i1024;
import 'package:jatra_nova/features/booking/domain/usecases/i_acquire_direct_seat_hold_usecase.dart'
    as _i192;
import 'package:jatra_nova/features/booking/domain/usecases/i_clear_booking_draft_usecase.dart'
    as _i355;
import 'package:jatra_nova/features/booking/domain/usecases/i_get_connection_details_usecase.dart'
    as _i553;
import 'package:jatra_nova/features/booking/domain/usecases/i_get_trip_details_usecase.dart'
    as _i451;
import 'package:jatra_nova/features/booking/domain/usecases/i_get_trip_seat_map_usecase.dart'
    as _i439;
import 'package:jatra_nova/features/booking/domain/usecases/i_handle_booking_auth_to_guest_transition_usecase.dart'
    as _i70;
import 'package:jatra_nova/features/booking/domain/usecases/i_release_seat_holds_usecase.dart'
    as _i870;
import 'package:jatra_nova/features/booking/domain/usecases/i_restore_booking_draft_usecase.dart'
    as _i777;
import 'package:jatra_nova/features/booking/domain/usecases/i_save_booking_draft_usecase.dart'
    as _i1046;
import 'package:jatra_nova/features/booking/domain/usecases/i_verify_seat_holds_usecase.dart'
    as _i185;
import 'package:jatra_nova/features/booking/domain/usecases/release_seat_holds_usecase_impl.dart'
    as _i593;
import 'package:jatra_nova/features/booking/domain/usecases/restore_booking_draft_usecase_impl.dart'
    as _i139;
import 'package:jatra_nova/features/booking/domain/usecases/save_booking_draft_usecase_impl.dart'
    as _i781;
import 'package:jatra_nova/features/booking/domain/usecases/verify_seat_holds_usecase_impl.dart'
    as _i316;
import 'package:jatra_nova/features/booking/presentation/bloc/booking_review_bloc.dart'
    as _i896;
import 'package:jatra_nova/features/booking/presentation/bloc/bus_details_bloc.dart'
    as _i791;
import 'package:jatra_nova/features/booking/presentation/bloc/connection_details_bloc.dart'
    as _i632;
import 'package:jatra_nova/features/booking/presentation/bloc/passenger_info_bloc.dart'
    as _i470;
import 'package:jatra_nova/features/booking/presentation/bloc/seat_selection_bloc.dart'
    as _i926;
import 'package:jatra_nova/features/home/data/datasources/home_local_datasource.dart'
    as _i336;
import 'package:jatra_nova/features/home/data/repositories/home_repository_impl.dart'
    as _i679;
import 'package:jatra_nova/features/home/domain/repositories/i_home_repository.dart'
    as _i518;
import 'package:jatra_nova/features/home/domain/usecases/get_home_data_usecase_impl.dart'
    as _i167;
import 'package:jatra_nova/features/home/domain/usecases/i_get_home_data_usecase.dart'
    as _i825;
import 'package:jatra_nova/features/home/presentation/bloc/home_bloc.dart'
    as _i926;
import 'package:jatra_nova/features/onboarding/presentation/bloc/onboarding_bloc.dart'
    as _i95;
import 'package:jatra_nova/features/onboarding/presentation/bloc/splash_bloc.dart'
    as _i1039;
import 'package:jatra_nova/features/payment/data/datasources/demo_payment_local_datasource.dart'
    as _i430;
import 'package:jatra_nova/features/payment/data/repositories/demo_payment_repository_impl.dart'
    as _i446;
import 'package:jatra_nova/features/payment/domain/repositories/i_demo_payment_repository.dart'
    as _i117;
import 'package:jatra_nova/features/payment/domain/usecases/execute_demo_payment_usecase_impl.dart'
    as _i407;
import 'package:jatra_nova/features/payment/domain/usecases/i_execute_demo_payment_usecase.dart'
    as _i538;
import 'package:jatra_nova/features/payment/presentation/bloc/demo_payment_bloc.dart'
    as _i917;
import 'package:jatra_nova/features/saved_passengers/data/datasources/saved_passenger_local_datasource.dart'
    as _i892;
import 'package:jatra_nova/features/saved_passengers/data/repositories/saved_passenger_repository_impl.dart'
    as _i496;
import 'package:jatra_nova/features/saved_passengers/domain/repositories/i_saved_passenger_repository.dart'
    as _i182;
import 'package:jatra_nova/features/saved_passengers/domain/usecases/add_saved_passenger_usecase_impl.dart'
    as _i165;
import 'package:jatra_nova/features/saved_passengers/domain/usecases/delete_saved_passenger_usecase_impl.dart'
    as _i195;
import 'package:jatra_nova/features/saved_passengers/domain/usecases/get_saved_passenger_by_id_usecase_impl.dart'
    as _i364;
import 'package:jatra_nova/features/saved_passengers/domain/usecases/get_saved_passengers_usecase_impl.dart'
    as _i432;
import 'package:jatra_nova/features/saved_passengers/domain/usecases/i_add_saved_passenger_usecase.dart'
    as _i582;
import 'package:jatra_nova/features/saved_passengers/domain/usecases/i_delete_saved_passenger_usecase.dart'
    as _i716;
import 'package:jatra_nova/features/saved_passengers/domain/usecases/i_get_saved_passenger_by_id_usecase.dart'
    as _i565;
import 'package:jatra_nova/features/saved_passengers/domain/usecases/i_get_saved_passengers_usecase.dart'
    as _i36;
import 'package:jatra_nova/features/saved_passengers/domain/usecases/i_update_saved_passenger_usecase.dart'
    as _i88;
import 'package:jatra_nova/features/saved_passengers/domain/usecases/update_saved_passenger_usecase_impl.dart'
    as _i752;
import 'package:jatra_nova/features/saved_passengers/presentation/bloc/saved_passengers_bloc.dart'
    as _i656;
import 'package:jatra_nova/features/search/data/datasources/search_local_datasource.dart'
    as _i152;
import 'package:jatra_nova/features/search/data/repositories/search_repository_impl.dart'
    as _i154;
import 'package:jatra_nova/features/search/domain/repositories/i_search_repository.dart'
    as _i865;
import 'package:jatra_nova/features/search/domain/usecases/get_search_stops_usecase_impl.dart'
    as _i896;
import 'package:jatra_nova/features/search/domain/usecases/i_get_search_stops_usecase.dart'
    as _i891;
import 'package:jatra_nova/features/search/domain/usecases/i_search_buses_usecase.dart'
    as _i529;
import 'package:jatra_nova/features/search/domain/usecases/search_buses_usecase_impl.dart'
    as _i809;
import 'package:jatra_nova/features/search/presentation/bloc/filter_sort_bloc.dart'
    as _i779;
import 'package:jatra_nova/features/search/presentation/bloc/passengers_bloc.dart'
    as _i374;
import 'package:jatra_nova/features/search/presentation/bloc/search_bloc.dart'
    as _i501;
import 'package:jatra_nova/features/search/presentation/bloc/search_results_bloc.dart'
    as _i191;
import 'package:jatra_nova/features/search/presentation/bloc/select_date_bloc.dart'
    as _i1046;
import 'package:jatra_nova/features/search/presentation/bloc/select_location_bloc.dart'
    as _i448;
import 'package:jatra_nova/features/settings/domain/usecases/i_update_profile_usecase.dart'
    as _i427;
import 'package:jatra_nova/features/settings/domain/usecases/update_profile_usecase_impl.dart'
    as _i1018;
import 'package:jatra_nova/features/settings/presentation/bloc/edit_profile_bloc.dart'
    as _i942;
import 'package:jatra_nova/features/settings/presentation/bloc/profile_bloc.dart'
    as _i629;
import 'package:jatra_nova/features/tickets/data/datasources/tickets_local_datasource.dart'
    as _i277;
import 'package:jatra_nova/features/tickets/data/repositories/tickets_repository_impl.dart'
    as _i774;
import 'package:jatra_nova/features/tickets/data/services/aes_gcm_qr_token_cipher_impl.dart'
    as _i1036;
import 'package:jatra_nova/features/tickets/data/services/e_ticket_pdf_exporter_impl.dart'
    as _i174;
import 'package:jatra_nova/features/tickets/data/services/qr_key_dependency_checker_impl.dart'
    as _i641;
import 'package:jatra_nova/features/tickets/data/services/qr_master_key_store_impl.dart'
    as _i1031;
import 'package:jatra_nova/features/tickets/data/services/qr_token_generator_impl.dart'
    as _i841;
import 'package:jatra_nova/features/tickets/data/services/qr_token_service_impl.dart'
    as _i752;
import 'package:jatra_nova/features/tickets/data/services/secure_key_value_store.dart'
    as _i477;
import 'package:jatra_nova/features/tickets/domain/repositories/i_tickets_repository.dart'
    as _i261;
import 'package:jatra_nova/features/tickets/domain/services/i_e_ticket_pdf_exporter.dart'
    as _i853;
import 'package:jatra_nova/features/tickets/domain/services/i_qr_key_dependency_checker.dart'
    as _i165;
import 'package:jatra_nova/features/tickets/domain/services/i_qr_master_key_store.dart'
    as _i597;
import 'package:jatra_nova/features/tickets/domain/services/i_qr_token_cipher.dart'
    as _i477;
import 'package:jatra_nova/features/tickets/domain/services/i_qr_token_generator.dart'
    as _i204;
import 'package:jatra_nova/features/tickets/domain/services/i_qr_token_service.dart'
    as _i701;
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_e_ticket_usecase.dart'
    as _i249;
import 'package:jatra_nova/features/tickets/domain/usecases/i_lookup_guest_ticket_usecase.dart'
    as _i257;
import 'package:jatra_nova/features/tickets/domain/usecases/load_e_ticket_usecase_impl.dart'
    as _i505;
import 'package:jatra_nova/features/tickets/domain/usecases/lookup_guest_ticket_usecase_impl.dart'
    as _i539;
import 'package:jatra_nova/features/tickets/presentation/bloc/e_ticket_bloc.dart'
    as _i468;
import 'package:jatra_nova/features/tickets/presentation/bloc/tickets_bloc.dart'
    as _i774;
import 'package:shared_preferences/shared_preferences.dart' as _i460;
import 'package:sqflite/sqflite.dart' as _i779;

extension GetItInjectableX on _i174.GetIt {
  // initializes the registration of main-scope dependencies inside of GetIt
  Future<_i174.GetIt> init({
    String? environment,
    _i526.EnvironmentFilter? environmentFilter,
  }) async {
    final gh = _i526.GetItHelper(this, environment, environmentFilter);
    final serviceModule = _$ServiceModule();
    await gh.factoryAsync<_i460.SharedPreferences>(
      () => serviceModule.sharedPreferences,
      preResolve: true,
    );
    await gh.factoryAsync<_i779.Database>(
      () => serviceModule.database,
      preResolve: true,
    );
    gh.factory<_i568.ForgotPasswordBloc>(() => _i568.ForgotPasswordBloc());
    gh.factory<_i779.FilterSortBloc>(() => _i779.FilterSortBloc());
    gh.factory<_i374.PassengersBloc>(() => _i374.PassengersBloc());
    gh.singleton<_i810.AppDatabase>(
      () => serviceModule.appDatabase,
      dispose: (i) => i.close(),
    );
    gh.lazySingleton<_i281.AssetBundle>(() => serviceModule.assetBundle);
    gh.lazySingleton<_i558.FlutterSecureStorage>(
      () => serviceModule.flutterSecureStorage,
    );
    gh.lazySingleton<_i400.DemoBusLayoutCatalogImpl>(
      () => _i400.DemoBusLayoutCatalogImpl(),
    );
    gh.lazySingleton<_i485.IPasswordHasher>(
      () => _i3.SaltedSha256PasswordHasher(),
    );
    gh.lazySingleton<_i23.IAppExitHandler>(() => _i23.AppExitHandlerImpl());
    gh.lazySingleton<_i32.IGuestSessionStore>(
      () => _i210.GuestSessionStoreImpl(gh<_i460.SharedPreferences>()),
    );
    gh.lazySingleton<_i477.IQrTokenCipher>(
      () => _i1036.AesGcmQrTokenCipherImpl(),
    );
    gh.lazySingleton<_i833.IPreferencesService>(
      () => _i833.PreferencesServiceImpl(gh<_i460.SharedPreferences>()),
    );
    gh.lazySingleton<_i618.IBookingClock>(() => _i291.SystemBookingClock());
    gh.lazySingleton<_i204.IQrTokenGenerator>(
      () => _i841.QrTokenGeneratorImpl(),
    );
    gh.factory<_i95.OnboardingBloc>(
      () => _i95.OnboardingBloc(gh<_i833.IPreferencesService>()),
    );
    gh.lazySingleton<_i953.LocaleBloc>(
      () => _i953.LocaleBloc(gh<_i833.IPreferencesService>()),
    );
    gh.lazySingleton<_i16.ThemeBloc>(
      () => _i16.ThemeBloc(gh<_i833.IPreferencesService>()),
    );
    gh.factory<_i1046.SelectDateBloc>(
      () => _i1046.SelectDateBloc(gh<_i618.IBookingClock>()),
    );
    gh.lazySingleton<_i164.IBookingDraftLocalDataSource>(
      () =>
          _i164.BookingDraftLocalDataSourceImpl(gh<_i460.SharedPreferences>()),
    );
    gh.lazySingleton<_i477.ISecureKeyValueStore>(
      () => _i477.FlutterSecureKeyValueStoreImpl(
        gh<_i558.FlutterSecureStorage>(),
      ),
    );
    gh.lazySingleton<_i853.IETicketPdfExporter>(
      () => _i174.ETicketPdfExporterImpl(),
    );
    gh.lazySingleton<_i892.ISavedPassengerLocalDataSource>(
      () => _i892.SavedPassengerLocalDataSourceImpl(gh<_i779.Database>()),
    );
    gh.factory<_i152.ISearchLocalDataSource>(
      () => _i152.SearchLocalDataSourceImpl(
        gh<_i779.Database>(),
        gh<_i618.IBookingClock>(),
      ),
    );
    gh.lazySingleton<_i521.IAuthLocalDataSource>(
      () => _i521.AuthLocalDataSourceImpl(gh<_i779.Database>()),
    );
    gh.lazySingleton<_i913.IAuthRepository>(
      () => _i296.AuthRepositoryImpl(
        gh<_i521.IAuthLocalDataSource>(),
        gh<_i485.IPasswordHasher>(),
      ),
    );
    gh.lazySingleton<_i453.BundledLayoutAssetLoader>(
      () =>
          _i453.BundledLayoutAssetLoader(assetBundle: gh<_i281.AssetBundle>()),
    );
    gh.lazySingleton<_i1037.IBookingLocalDataSource>(
      () => _i1037.BookingLocalDataSourceImpl(
        gh<_i779.Database>(),
        gh<_i618.IBookingClock>(),
      ),
    );
    gh.lazySingleton<_i277.ITicketsLocalDataSource>(
      () => _i277.TicketsLocalDataSourceImpl(gh<_i779.Database>()),
    );
    gh.lazySingleton<_i182.ISavedPassengerRepository>(
      () => _i496.SavedPassengerRepositoryImpl(
        gh<_i892.ISavedPassengerLocalDataSource>(),
        gh<_i913.IAuthRepository>(),
      ),
    );
    gh.factory<_i427.IUpdateProfileUsecase>(
      () => _i1018.UpdateProfileUsecaseImpl(gh<_i913.IAuthRepository>()),
    );
    gh.lazySingleton<_i138.IBookingRepository>(
      () => _i227.BookingRepositoryImpl(gh<_i1037.IBookingLocalDataSource>()),
    );
    gh.factory<_i336.IHomeLocalDataSource>(
      () => _i336.HomeLocalDataSourceImpl(
        gh<_i779.Database>(),
        gh<_i618.IBookingClock>(),
      ),
    );
    gh.lazySingleton<_i730.IBusLayoutCatalog>(
      () => _i574.JsonFirstBusLayoutCatalogImpl(
        gh<_i453.BundledLayoutAssetLoader>(),
        gh<_i400.DemoBusLayoutCatalogImpl>(),
      ),
    );
    gh.lazySingleton<_i165.IQrKeyDependencyChecker>(
      () => _i641.QrKeyDependencyCheckerImpl(gh<_i779.Database>()),
    );
    gh.factory<_i451.IGetTripDetailsUsecase>(
      () => _i629.GetTripDetailsUsecaseImpl(gh<_i138.IBookingRepository>()),
    );
    gh.factory<_i865.ISearchRepository>(
      () => _i154.SearchRepositoryImpl(gh<_i152.ISearchLocalDataSource>()),
    );
    gh.lazySingleton<_i208.IBookingDraftRepository>(
      () => _i777.BookingDraftRepositoryImpl(
        gh<_i164.IBookingDraftLocalDataSource>(),
      ),
    );
    gh.factory<_i1046.ISaveBookingDraftUsecase>(
      () => _i781.SaveBookingDraftUsecaseImpl(
        gh<_i208.IBookingDraftRepository>(),
      ),
    );
    gh.factory<_i891.IGetSearchStopsUsecase>(
      () => _i896.GetSearchStopsUsecaseImpl(gh<_i865.ISearchRepository>()),
    );
    gh.factory<_i576.ILoginUsecase>(
      () => _i324.LoginUsecaseImpl(gh<_i913.IAuthRepository>()),
    );
    gh.factory<_i529.ISearchBusesUsecase>(
      () => _i809.SearchBusesUsecaseImpl(gh<_i865.ISearchRepository>()),
    );
    gh.lazySingleton<_i597.IQrMasterKeyStore>(
      () => _i1031.QrMasterKeyStoreImpl(
        gh<_i477.ISecureKeyValueStore>(),
        gh<_i165.IQrKeyDependencyChecker>(),
      ),
    );
    gh.factory<_i972.IRegisterUsecase>(
      () => _i285.RegisterUsecaseImpl(gh<_i913.IAuthRepository>()),
    );
    gh.factory<_i355.IClearBookingDraftUsecase>(
      () => _i754.ClearBookingDraftUsecaseImpl(
        gh<_i208.IBookingDraftRepository>(),
      ),
    );
    gh.factory<_i791.BusDetailsBloc>(
      () => _i791.BusDetailsBloc(gh<_i451.IGetTripDetailsUsecase>()),
    );
    gh.lazySingleton<_i701.IQrTokenService>(
      () => _i752.QrTokenServiceImpl(
        gh<_i204.IQrTokenGenerator>(),
        gh<_i597.IQrMasterKeyStore>(),
        gh<_i477.IQrTokenCipher>(),
      ),
    );
    gh.factory<_i324.IGetUserByIdUsecase>(
      () => _i949.GetUserByIdUsecaseImpl(gh<_i913.IAuthRepository>()),
    );
    gh.factory<_i518.IHomeRepository>(
      () => _i679.HomeRepositoryImpl(gh<_i336.IHomeLocalDataSource>()),
    );
    gh.factory<_i553.IGetConnectionDetailsUsecase>(
      () =>
          _i470.GetConnectionDetailsUsecaseImpl(gh<_i138.IBookingRepository>()),
    );
    gh.lazySingleton<_i1056.SessionBloc>(
      () => _i1056.SessionBloc(
        gh<_i833.IPreferencesService>(),
        gh<_i324.IGetUserByIdUsecase>(),
      ),
    );
    gh.lazySingleton<_i501.SearchBloc>(
      () => _i501.SearchBloc(
        gh<_i891.IGetSearchStopsUsecase>(),
        gh<_i618.IBookingClock>(),
      ),
    );
    gh.factory<_i36.IGetSavedPassengersUsecase>(
      () => _i432.GetSavedPassengersUsecaseImpl(
        gh<_i182.ISavedPassengerRepository>(),
        gh<_i1056.SessionBloc>(),
      ),
    );
    gh.factory<_i825.IGetHomeDataUsecase>(
      () => _i167.GetHomeDataUsecaseImpl(gh<_i518.IHomeRepository>()),
    );
    gh.factory<_i191.SearchResultsBloc>(
      () => _i191.SearchResultsBloc(gh<_i529.ISearchBusesUsecase>()),
    );
    gh.factory<_i565.IGetSavedPassengerByIdUsecase>(
      () => _i364.GetSavedPassengerByIdUsecaseImpl(
        gh<_i182.ISavedPassengerRepository>(),
        gh<_i1056.SessionBloc>(),
      ),
    );
    gh.singleton<_i696.AppRoute>(
      () => _i696.AppRoute(gh<_i1056.SessionBloc>()),
      dispose: (i) => i.dispose(),
    );
    gh.factory<_i942.EditProfileBloc>(
      () => _i942.EditProfileBloc(
        gh<_i324.IGetUserByIdUsecase>(),
        gh<_i427.IUpdateProfileUsecase>(),
      ),
    );
    gh.lazySingleton<_i430.IDemoPaymentLocalDataSource>(
      () => _i430.DemoPaymentLocalDataSourceImpl(
        gh<_i779.Database>(),
        gh<_i618.IBookingClock>(),
        gh<_i701.IQrTokenService>(),
      ),
    );
    gh.factory<_i716.IDeleteSavedPassengerUsecase>(
      () => _i195.DeleteSavedPassengerUsecaseImpl(
        gh<_i182.ISavedPassengerRepository>(),
        gh<_i1056.SessionBloc>(),
      ),
    );
    gh.factory<_i629.ProfileBloc>(
      () => _i629.ProfileBloc(gh<_i324.IGetUserByIdUsecase>()),
    );
    gh.factory<_i1039.SplashBloc>(
      () => _i1039.SplashBloc(
        gh<_i833.IPreferencesService>(),
        gh<_i1056.SessionBloc>(),
      ),
    );
    gh.factory<_i448.SelectLocationBloc>(
      () => _i448.SelectLocationBloc(gh<_i891.IGetSearchStopsUsecase>()),
    );
    gh.factory<_i926.HomeBloc>(
      () => _i926.HomeBloc(gh<_i825.IGetHomeDataUsecase>()),
    );
    gh.lazySingleton<_i535.IBookingHoldOwnerProvider>(
      () => _i993.BookingHoldOwnerProviderImpl(
        gh<_i1056.SessionBloc>(),
        gh<_i913.IAuthRepository>(),
        gh<_i32.IGuestSessionStore>(),
      ),
      dispose: (i) => i.dispose(),
    );
    gh.factory<_i14.RegisterBloc>(
      () => _i14.RegisterBloc(gh<_i972.IRegisterUsecase>()),
    );
    gh.factory<_i654.LoginBloc>(
      () => _i654.LoginBloc(gh<_i576.ILoginUsecase>()),
    );
    gh.lazySingleton<_i261.ITicketsRepository>(
      () => _i774.TicketsRepositoryImpl(
        gh<_i277.ITicketsLocalDataSource>(),
        gh<_i701.IQrTokenService>(),
      ),
    );
    gh.factory<_i632.ConnectionDetailsBloc>(
      () =>
          _i632.ConnectionDetailsBloc(gh<_i553.IGetConnectionDetailsUsecase>()),
    );
    gh.lazySingleton<_i249.ILoadETicketUsecase>(
      () => _i505.LoadETicketUsecaseImpl(
        gh<_i261.ITicketsRepository>(),
        gh<_i1056.SessionBloc>(),
      ),
    );
    gh.factory<_i870.IReleaseSeatHoldsUsecase>(
      () => _i593.ReleaseSeatHoldsUsecaseImpl(
        gh<_i138.IBookingRepository>(),
        gh<_i535.IBookingHoldOwnerProvider>(),
      ),
    );
    gh.factory<_i88.IUpdateSavedPassengerUsecase>(
      () => _i752.UpdateSavedPassengerUsecaseImpl(
        gh<_i182.ISavedPassengerRepository>(),
        gh<_i913.IAuthRepository>(),
        gh<_i1056.SessionBloc>(),
      ),
    );
    gh.factory<_i582.IAddSavedPassengerUsecase>(
      () => _i165.AddSavedPassengerUsecaseImpl(
        gh<_i182.ISavedPassengerRepository>(),
        gh<_i913.IAuthRepository>(),
        gh<_i1056.SessionBloc>(),
      ),
    );
    gh.factory<_i185.IVerifySeatHoldsUsecase>(
      () => _i316.VerifySeatHoldsUsecaseImpl(
        gh<_i138.IBookingRepository>(),
        gh<_i535.IBookingHoldOwnerProvider>(),
      ),
    );
    gh.factory<_i439.IGetTripSeatMapUsecase>(
      () => _i902.GetTripSeatMapUsecaseImpl(
        gh<_i138.IBookingRepository>(),
        gh<_i535.IBookingHoldOwnerProvider>(),
      ),
    );
    gh.factory<_i1024.IAcquireConnectingSeatHoldUsecase>(
      () => _i924.AcquireConnectingSeatHoldUsecaseImpl(
        gh<_i138.IBookingRepository>(),
        gh<_i535.IBookingHoldOwnerProvider>(),
      ),
    );
    gh.lazySingleton<_i117.IDemoPaymentRepository>(
      () => _i446.DemoPaymentRepositoryImpl(
        gh<_i430.IDemoPaymentLocalDataSource>(),
      ),
    );
    gh.factory<_i192.IAcquireDirectSeatHoldUsecase>(
      () => _i261.AcquireDirectSeatHoldUsecaseImpl(
        gh<_i138.IBookingRepository>(),
        gh<_i535.IBookingHoldOwnerProvider>(),
      ),
    );
    gh.factory<_i468.ETicketBloc>(
      () => _i468.ETicketBloc(
        gh<_i249.ILoadETicketUsecase>(),
        gh<_i853.IETicketPdfExporter>(),
        gh<_i1056.SessionBloc>(),
      ),
    );
    gh.factory<_i70.IHandleBookingAuthToGuestTransitionUsecase>(
      () => _i392.HandleBookingAuthToGuestTransitionUsecaseImpl(
        gh<_i870.IReleaseSeatHoldsUsecase>(),
        gh<_i535.IBookingHoldOwnerProvider>(),
        gh<_i208.IBookingDraftRepository>(),
        gh<_i618.IBookingClock>(),
      ),
    );
    gh.lazySingleton<_i538.IExecuteDemoPaymentUsecase>(
      () => _i407.ExecuteDemoPaymentUsecaseImpl(
        gh<_i117.IDemoPaymentRepository>(),
        gh<_i535.IBookingHoldOwnerProvider>(),
        gh<_i355.IClearBookingDraftUsecase>(),
      ),
    );
    gh.factory<_i257.ILookupGuestTicketUsecase>(
      () => _i539.LookupGuestTicketUsecaseImpl(gh<_i261.ITicketsRepository>()),
    );
    gh.factory<_i656.SavedPassengersBloc>(
      () => _i656.SavedPassengersBloc(
        gh<_i36.IGetSavedPassengersUsecase>(),
        gh<_i565.IGetSavedPassengerByIdUsecase>(),
        gh<_i582.IAddSavedPassengerUsecase>(),
        gh<_i88.IUpdateSavedPassengerUsecase>(),
        gh<_i716.IDeleteSavedPassengerUsecase>(),
      ),
    );
    gh.factory<_i774.TicketsBloc>(
      () => _i774.TicketsBloc(gh<_i257.ILookupGuestTicketUsecase>()),
    );
    gh.factory<_i896.BookingReviewBloc>(
      () => _i896.BookingReviewBloc(
        gh<_i1056.SessionBloc>(),
        gh<_i451.IGetTripDetailsUsecase>(),
        gh<_i553.IGetConnectionDetailsUsecase>(),
        gh<_i439.IGetTripSeatMapUsecase>(),
        gh<_i185.IVerifySeatHoldsUsecase>(),
        gh<_i208.IBookingDraftRepository>(),
        gh<_i1046.ISaveBookingDraftUsecase>(),
        gh<_i70.IHandleBookingAuthToGuestTransitionUsecase>(),
        gh<_i618.IBookingClock>(),
      ),
    );
    gh.factory<_i926.SeatSelectionBloc>(
      () => _i926.SeatSelectionBloc(
        gh<_i451.IGetTripDetailsUsecase>(),
        gh<_i553.IGetConnectionDetailsUsecase>(),
        gh<_i439.IGetTripSeatMapUsecase>(),
        gh<_i192.IAcquireDirectSeatHoldUsecase>(),
        gh<_i1024.IAcquireConnectingSeatHoldUsecase>(),
        gh<_i870.IReleaseSeatHoldsUsecase>(),
        gh<_i730.IBusLayoutCatalog>(),
        gh<_i618.IBookingClock>(),
      ),
    );
    gh.factory<_i777.IRestoreBookingDraftUsecase>(
      () => _i139.RestoreBookingDraftUsecaseImpl(
        gh<_i208.IBookingDraftRepository>(),
        gh<_i535.IBookingHoldOwnerProvider>(),
        gh<_i185.IVerifySeatHoldsUsecase>(),
        gh<_i70.IHandleBookingAuthToGuestTransitionUsecase>(),
        gh<_i618.IBookingClock>(),
      ),
    );
    gh.factory<_i917.DemoPaymentBloc>(
      () => _i917.DemoPaymentBloc(
        gh<_i1056.SessionBloc>(),
        gh<_i538.IExecuteDemoPaymentUsecase>(),
        gh<_i451.IGetTripDetailsUsecase>(),
        gh<_i553.IGetConnectionDetailsUsecase>(),
        gh<_i185.IVerifySeatHoldsUsecase>(),
        gh<_i208.IBookingDraftRepository>(),
        gh<_i1046.ISaveBookingDraftUsecase>(),
        gh<_i70.IHandleBookingAuthToGuestTransitionUsecase>(),
        gh<_i618.IBookingClock>(),
      ),
    );
    gh.factory<_i470.PassengerInfoBloc>(
      () => _i470.PassengerInfoBloc(
        gh<_i1056.SessionBloc>(),
        gh<_i324.IGetUserByIdUsecase>(),
        gh<_i36.IGetSavedPassengersUsecase>(),
        gh<_i451.IGetTripDetailsUsecase>(),
        gh<_i553.IGetConnectionDetailsUsecase>(),
        gh<_i439.IGetTripSeatMapUsecase>(),
        gh<_i185.IVerifySeatHoldsUsecase>(),
        gh<_i870.IReleaseSeatHoldsUsecase>(),
        gh<_i208.IBookingDraftRepository>(),
        gh<_i777.IRestoreBookingDraftUsecase>(),
        gh<_i1046.ISaveBookingDraftUsecase>(),
        gh<_i70.IHandleBookingAuthToGuestTransitionUsecase>(),
        gh<_i535.IBookingHoldOwnerProvider>(),
        gh<_i618.IBookingClock>(),
      ),
    );
    return this;
  }
}

class _$ServiceModule extends _i345.ServiceModule {}
