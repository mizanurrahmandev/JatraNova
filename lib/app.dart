import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_state.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/core/theme/theme_bloc.dart';
import 'package:jatra_nova/core/theme/theme_state.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/features/journey_tracking/domain/services/i_journey_tracking_notification_tap_handler.dart';
import 'package:jatra_nova/features/search/presentation/bloc/search_bloc.dart';
import 'package:jatra_nova/features/search/presentation/bloc/search_event.dart';
import 'package:jatra_nova/features/search/presentation/bloc/search_state.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

class JatraNovaApp extends StatelessWidget {
  const JatraNovaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: <BlocProvider<dynamic>>[
        BlocProvider<LocaleBloc>.value(value: getIt<LocaleBloc>()),
        BlocProvider<ThemeBloc>.value(value: getIt<ThemeBloc>()),
        BlocProvider<SessionBloc>.value(value: getIt<SessionBloc>()),
        BlocProvider<SearchBloc>.value(value: getIt<SearchBloc>()),
      ],
      child: BlocListener<LocaleBloc, LocaleState>(
        listenWhen: (LocaleState prev, LocaleState curr) =>
            prev.locale.languageCode != curr.locale.languageCode,
        listener: (BuildContext context, LocaleState localeState) {
          final searchBloc = context.read<SearchBloc>();
          if (searchBloc.state.status != SearchStatus.initial) {
            searchBloc.add(
              SearchStarted(languageCode: localeState.locale.languageCode),
            );
          }
        },
        child: _NotificationTapListener(
          child: ScreenUtilInit(
          designSize: const Size(
            AppConstants.designWidth,
            AppConstants.designHeight,
          ),
          minTextAdapt: true,
          splitScreenMode: true,
          builder: (BuildContext context, Widget? child) {
            return BlocBuilder<LocaleBloc, LocaleState>(
              builder: (BuildContext context, LocaleState localeState) {
                return BlocBuilder<ThemeBloc, ThemeState>(
                  builder: (BuildContext context, ThemeState themeState) {
                    return MaterialApp.router(
                      debugShowCheckedModeBanner: false,
                      onGenerateTitle: (BuildContext ctx) =>
                          AppLocalizations.of(ctx)?.appName ?? 'JatraNova',
                      theme: AppTheme.light,
                      darkTheme: AppTheme.dark,
                      themeMode: themeState.themeMode,
                      locale: localeState.locale,
                      supportedLocales: AppLocalizations.supportedLocales,
                      localizationsDelegates:
                          AppLocalizations.localizationsDelegates,
                      routerConfig: getIt<AppRoute>().router,
                      builder:
                          (BuildContext routerContext, Widget? routerChild) {
                            return AnnotatedRegion<SystemUiOverlayStyle>(
                              value: AppTheme.systemUiOverlayStyleFor(
                                Theme.of(routerContext).brightness,
                              ),
                              child: routerChild ?? const SizedBox.shrink(),
                            );
                          },
                    );
                  },
                );
              },
            );
          },
        ),
        ),
      ),
    );
  }
}

class _NotificationTapListener extends StatefulWidget {
  const _NotificationTapListener({required this.child});

  final Widget child;

  @override
  State<_NotificationTapListener> createState() =>
      _NotificationTapListenerState();
}

class _NotificationTapListenerState extends State<_NotificationTapListener> {
  @override
  void initState() {
    super.initState();
    if (getIt.isRegistered<IJourneyTrackingNotificationTapHandler>()) {
      unawaited(getIt<IJourneyTrackingNotificationTapHandler>().initialize());
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
