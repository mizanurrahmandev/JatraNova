import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/constants/app_assets.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/theme/theme_bloc.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/core/widgets/app_bottom_nav_bar.dart';
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/app_secondary_button.dart';
import 'package:jatra_nova/core/widgets/confirmation_dialog.dart';
import 'package:jatra_nova/core/widgets/error_view.dart';
import 'package:jatra_nova/core/widgets/loading_view.dart';
import 'package:jatra_nova/core/widgets/login_required_dialog.dart';
import 'package:jatra_nova/core/widgets/profile_menu_card.dart';
import 'package:jatra_nova/core/widgets/profile_section_header.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/profile_bloc.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/profile_event.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/profile_state.dart';
import 'package:jatra_nova/features/settings/presentation/widgets/preference_picker_sheets.dart';
import 'package:jatra_nova/features/settings/presentation/widgets/profile_avatar.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Profile Home screen accessible to both guest and signed-in passengers.
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final initialUserId = context.read<SessionBloc>().state.userId;
    return BlocProvider<ProfileBloc>(
      create: (_) =>
          getIt<ProfileBloc>()..add(ProfileLoadRequested(initialUserId)),
      child: const _ProfileView(),
    );
  }
}

class _ProfileView extends StatelessWidget {
  const _ProfileView();

  Future<void> _confirmLogout(
    BuildContext context,
    AppLocalizations l10n,
  ) async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: l10n.logoutConfirmTitle,
      description: l10n.logoutConfirmDescription,
      confirmLabel: l10n.logout,
      cancelLabel: l10n.cancel,
      isDestructive: true,
      icon: Icons.logout_rounded,
    );
    if (confirmed == true && context.mounted) {
      context.read<ProfileBloc>().add(const ProfileSessionCleared());
      context.read<SessionBloc>().add(const SessionCleared());
      context.go(RoutePath.guestHome);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final sessionState = context.watch<SessionBloc>().state;
    final isAuthenticated = sessionState.isAuthenticated;
    final router = GoRouter.maybeOf(context);
    final canPop = router != null
        ? router.canPop()
        : (Navigator.maybeOf(context)?.canPop() ?? false);

    return BlocListener<SessionBloc, SessionState>(
      listenWhen: (SessionState prev, SessionState curr) =>
          prev.status != curr.status || prev.userId != curr.userId,
      listener: (BuildContext context, SessionState state) {
        if (!state.isAuthenticated) {
          context.read<ProfileBloc>().add(const ProfileSessionCleared());
        } else {
          context.read<ProfileBloc>().add(ProfileLoadRequested(state.userId));
        }
      },
      child: PopScope(
        canPop: canPop,
        onPopInvokedWithResult: (bool didPop, Object? result) {
          if (didPop) {
            return;
          }
          context.go(isAuthenticated ? RoutePath.home : RoutePath.guestHome);
        },
        child: Scaffold(
          bottomNavigationBar: const AppBottomNavBar(
            selectedIndex: 2,
            navBarKey: Key('profile_bottom_nav'),
          ),
          appBar: AppBar(
            title: Text(l10n.navProfile),
            leading: IconButton(
              key: const Key('profile_back_button'),
              icon: const Icon(Icons.arrow_back),
              onPressed: () {
                if (router != null && router.canPop()) {
                  router.pop();
                } else {
                  context.go(
                    isAuthenticated ? RoutePath.home : RoutePath.guestHome,
                  );
                }
              },
            ),
          ),
          body: SafeArea(
            child: Stack(
              children: <Widget>[
                if (!isDark)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: 0.35,
                        child: Image.asset(
                          AppAssets.profileBackground,
                          fit: BoxFit.fitWidth,
                          alignment: Alignment.bottomCenter,
                        ),
                      ),
                    ),
                  ),
                BlocBuilder<ProfileBloc, ProfileState>(
                  builder: (BuildContext context, ProfileState profileState) {
                    if (isAuthenticated &&
                        (profileState.status == ProfileStatus.initial ||
                            profileState.status == ProfileStatus.loading)) {
                      return const LoadingView();
                    }

                    if (isAuthenticated &&
                        profileState.status == ProfileStatus.failure) {
                      return SingleChildScrollView(
                        padding: EdgeInsets.all(AppSpacing.lg.w),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            ErrorView(
                              failureType:
                                  profileState.failureType ??
                                  FailureType.unknown,
                              onRetry: () => context.read<ProfileBloc>().add(
                                ProfileLoadRequested(sessionState.userId),
                              ),
                            ),
                            AppSpacing.verticalLg,
                            const _AppPreferencesSection(),
                            AppSpacing.verticalLg,
                            const _SupportInfoSection(),
                            AppSpacing.verticalXl,
                            AppPrimaryButton(
                              key: const Key('profile_logout_button'),
                              label: l10n.logout,
                              leadingIcon: Icons.logout_rounded,
                              isDestructive: true,
                              onPressed: () => _confirmLogout(context, l10n),
                            ),
                          ],
                        ),
                      );
                    }

                    final loadedUser = profileState.user;

                    return SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        AppSpacing.lg.w,
                        AppSpacing.md.h,
                        AppSpacing.lg.w,
                        AppSpacing.xl.h,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          if (isAuthenticated &&
                              loadedUser != null) ...<Widget>[
                            _AuthenticatedProfileHeader(user: loadedUser),
                            AppSpacing.verticalLg,
                            _AuthenticatedAccountSection(l10n: l10n),
                          ] else ...<Widget>[
                            _GuestProfileHeader(l10n: l10n),
                            AppSpacing.verticalLg,
                            _GuestAccountAccessCard(l10n: l10n),
                          ],
                          AppSpacing.verticalLg,
                          const _AppPreferencesSection(),
                          if (!isAuthenticated) ...<Widget>[
                            AppSpacing.verticalLg,
                            _GuestAccountOnlyFeaturesSection(l10n: l10n),
                          ],
                          AppSpacing.verticalLg,
                          const _SupportInfoSection(),
                          if (isAuthenticated) ...<Widget>[
                            AppSpacing.verticalXl,
                            AppPrimaryButton(
                              key: const Key('profile_logout_button'),
                              label: l10n.logout,
                              leadingIcon: Icons.logout_rounded,
                              isDestructive: true,
                              onPressed: () => _confirmLogout(context, l10n),
                            ),
                          ],
                          AppSpacing.verticalXl,
                          _TaglineFooter(tagline: l10n.appTagline),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GuestProfileHeader extends StatelessWidget {
  const _GuestProfileHeader({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      key: const Key('profile_guest_header'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? <Color>[AppColors.darkSurface, AppColors.darkSurfaceSecondary]
              : <Color>[
                  AppColors.lightSurface,
                  AppColors.languageCardSelectedFill,
                ],
        ),
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: colorScheme.outlineVariant),
        boxShadow: isDark
            ? null
            : const <BoxShadow>[
                BoxShadow(
                  color: AppColors.profileCardShadow,
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
      ),
      child: Padding(
        padding: EdgeInsets.all(AppSpacing.lg.w),
        child: Row(
          children: <Widget>[
            ProfileAvatar(
              fullName: l10n.guestUserLabel,
              isGuest: true,
              radius: 34.r,
            ),
            AppSpacing.horizontalLg,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm.w,
                      vertical: AppSpacing.xs.h,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(999.r),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.person_outline_rounded,
                          size: 14.sp,
                          color: colorScheme.primary,
                        ),
                        AppSpacing.horizontalXs,
                        Flexible(
                          child: Text(
                            l10n.guestBadge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colorScheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  AppSpacing.verticalSm,
                  Text(
                    l10n.guestUserLabel,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  AppSpacing.verticalXs,
                  Text(
                    l10n.guestHeroExploreSubtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GuestAccountAccessCard extends StatelessWidget {
  const _GuestAccountAccessCard({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return ProfileMenuCard(
      padding: EdgeInsets.all(AppSpacing.lg.w),
      children: <Widget>[
        ProfileSectionHeader(
          title: l10n.accountAccessTitle,
          subtitle: l10n.accountAccessSubtitle,
          leadingIcon: Icons.lock_open_rounded,
        ),
        Padding(
          padding: EdgeInsets.only(top: AppSpacing.md.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                l10n.guestProfileSubtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              AppSpacing.verticalMd,
              AppPrimaryButton(
                key: const Key('profile_login_button'),
                label: l10n.login,
                leadingIcon: Icons.login_rounded,
                onPressed: () => context.push(RoutePath.login),
              ),
              AppSpacing.verticalSm,
              AppSecondaryButton(
                key: const Key('profile_register_button'),
                label: l10n.register,
                leadingIcon: Icons.person_add_alt_1_outlined,
                onPressed: () => context.push(RoutePath.register),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AuthenticatedProfileHeader extends StatelessWidget {
  const _AuthenticatedProfileHeader({required this.user});

  final UserEntity user;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final email = user.email?.trim();
    final hasEmail = email != null && email.isNotEmpty;

    return Container(
      key: const Key('profile_authenticated_header'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? <Color>[AppColors.darkSurface, AppColors.darkSurfaceSecondary]
              : <Color>[
                  AppColors.lightSurface,
                  AppColors.languageCardSelectedFill,
                ],
        ),
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: colorScheme.outlineVariant),
        boxShadow: isDark
            ? null
            : const <BoxShadow>[
                BoxShadow(
                  color: AppColors.profileCardShadow,
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
      ),
      child: Padding(
        padding: EdgeInsets.all(AppSpacing.lg.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            ProfileAvatar(
              fullName: user.fullName,
              avatarKey: user.avatarKey,
              radius: 38.r,
            ),
            AppSpacing.verticalMd,
            Text(
              user.fullName,
              key: const Key('profile_user_full_name'),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: colorScheme.onSurface,
              ),
            ),
            AppSpacing.verticalXs,
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(
                  Icons.phone_outlined,
                  size: 15.sp,
                  color: colorScheme.onSurfaceVariant,
                ),
                AppSpacing.horizontalXs,
                Flexible(
                  child: Text(
                    user.mobile,
                    key: const Key('profile_user_mobile'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            if (hasEmail) ...<Widget>[
              AppSpacing.verticalXs,
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(
                    Icons.email_outlined,
                    size: 15.sp,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  AppSpacing.horizontalXs,
                  Flexible(
                    child: Text(
                      email,
                      key: const Key('profile_user_email'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            AppSpacing.verticalSm,
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: AppSpacing.md.w,
                vertical: AppSpacing.xs.h,
              ),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.successSurfaceDark
                    : AppColors.successSurfaceLight,
                borderRadius: BorderRadius.circular(999.r),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.verified_user_outlined,
                    size: 14.sp,
                    color: AppColors.success,
                  ),
                  AppSpacing.horizontalXs,
                  Flexible(
                    child: Text(
                      l10n.demoAccountBadge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.success,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AuthenticatedAccountSection extends StatelessWidget {
  const _AuthenticatedAccountSection({required this.l10n});

  final AppLocalizations l10n;

  Future<void> _openAccountRoute(BuildContext context, String route) async {
    final userId = context.read<SessionBloc>().state.userId;
    final updated = await context.push<UserEntity>(route);
    if (!context.mounted) {
      return;
    }
    if (updated != null) {
      context.read<ProfileBloc>().add(ProfileUserUpdated(updated));
    } else if (route == RoutePath.editProfile ||
        route == RoutePath.personalInfo) {
      context.read<ProfileBloc>().add(ProfileLoadRequested(userId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final items =
        <
          ({
            Key key,
            IconData icon,
            String title,
            String subtitle,
            String route,
            bool showComingSoon,
          })
        >[
          (
            key: const Key('profile_edit_profile_tile'),
            icon: Icons.edit_outlined,
            title: l10n.editProfileTitle,
            subtitle: l10n.editProfileSubtitle,
            route: RoutePath.editProfile,
            showComingSoon: false,
          ),
          (
            key: const Key('profile_personal_info_tile'),
            icon: Icons.badge_outlined,
            title: l10n.personalInformationTitle,
            subtitle: l10n.personalInformationSubtitle,
            route: RoutePath.personalInfo,
            showComingSoon: false,
          ),
          (
            key: const Key('profile_saved_passengers_tile'),
            icon: Icons.group_outlined,
            title: l10n.savedPassengersTitle,
            subtitle: l10n.savedPassengersSubtitle,
            route: RoutePath.savedPassengers,
            showComingSoon: false,
          ),
          (
            key: const Key('profile_my_bookings_tile'),
            icon: Icons.calendar_today_outlined,
            title: l10n.myBookingsTitle,
            subtitle: l10n.myBookingsSubtitle,
            route: RoutePath.myBookings,
            showComingSoon: true,
          ),
          (
            key: const Key('profile_notification_prefs_tile'),
            icon: Icons.notifications_outlined,
            title: l10n.notificationPreferencesTitle,
            subtitle: l10n.notificationPreferencesSubtitle,
            route: RoutePath.notificationPreferences,
            showComingSoon: true,
          ),
          (
            key: const Key('profile_account_management_tile'),
            icon: Icons.manage_accounts_outlined,
            title: l10n.accountManagementTitle,
            subtitle: l10n.accountManagementSubtitle,
            route: RoutePath.accountManagement,
            showComingSoon: true,
          ),
        ];

    return ProfileMenuCard(
      key: const Key('profile_authenticated_account_section'),
      header: ProfileSectionHeader(
        title: l10n.accountOnlyFeaturesTitle,
        leadingIcon: Icons.person_outline_rounded,
      ),
      children: <Widget>[
        for (final item in items)
          ProfileMenuTile(
            key: item.key,
            leadingIcon: item.icon,
            title: item.title,
            subtitle: item.subtitle,
            badgeText: item.showComingSoon ? l10n.comingSoonBadge : null,
            badgeColor: colorScheme.onSurfaceVariant,
            onTap: () => _openAccountRoute(context, item.route),
          ),
      ],
    );
  }
}

class _AppPreferencesSection extends StatelessWidget {
  const _AppPreferencesSection();

  String _themeLabel(AppLocalizations l10n, ThemeMode mode) {
    return switch (mode) {
      ThemeMode.light => l10n.themeLight,
      ThemeMode.dark => l10n.themeDark,
      ThemeMode.system => l10n.themeSystem,
    };
  }

  String _languageLabel(AppLocalizations l10n, String code) {
    return code == 'bn' ? l10n.languageBangla : l10n.languageEnglish;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final currentTheme = context.watch<ThemeBloc>().state.themeMode;
    final currentLocale = context.watch<LocaleBloc>().state.locale.languageCode;

    return ProfileMenuCard(
      key: const Key('profile_app_preferences_section'),
      header: ProfileSectionHeader(
        title: l10n.appPreferencesTitle,
        subtitle: l10n.appPreferencesSubtitle,
        leadingIcon: Icons.tune_rounded,
      ),
      children: <Widget>[
        ProfileMenuTile(
          key: const Key('profile_theme_tile'),
          leadingIcon: Icons.dark_mode_outlined,
          title: l10n.appearanceTitle,
          trailingValue: _themeLabel(l10n, currentTheme),
          onTap: () => showThemeSelectorSheet(context),
        ),
        ProfileMenuTile(
          key: const Key('profile_language_tile'),
          leadingIcon: Icons.language_rounded,
          title: l10n.languageTitle,
          trailingValue: _languageLabel(l10n, currentLocale),
          onTap: () => showLanguageSelectorSheet(context),
        ),
      ],
    );
  }
}

class _GuestAccountOnlyFeaturesSection extends StatelessWidget {
  const _GuestAccountOnlyFeaturesSection({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final items = <({Key key, IconData icon, String title})>[
      (
        key: const Key('profile_restricted_personal_info'),
        icon: Icons.badge_outlined,
        title: l10n.personalInformationTitle,
      ),
      (
        key: const Key('profile_restricted_saved_passengers'),
        icon: Icons.group_outlined,
        title: l10n.savedPassengersTitle,
      ),
      (
        key: const Key('profile_restricted_my_bookings'),
        icon: Icons.calendar_today_outlined,
        title: l10n.myBookingsTitle,
      ),
      (
        key: const Key('profile_restricted_notifications'),
        icon: Icons.notifications_outlined,
        title: l10n.notificationPreferencesTitle,
      ),
      (
        key: const Key('profile_restricted_account_management'),
        icon: Icons.manage_accounts_outlined,
        title: l10n.accountManagementTitle,
      ),
    ];

    return ProfileMenuCard(
      key: const Key('profile_account_features_section'),
      header: ProfileSectionHeader(
        title: l10n.accountOnlyFeaturesTitle,
        leadingIcon: Icons.lock_outline_rounded,
      ),
      children: <Widget>[
        for (final item in items)
          ProfileMenuTile(
            key: item.key,
            leadingIcon: item.icon,
            title: item.title,
            badgeText: l10n.loginRequiredBadge,
            badgeColor: colorScheme.primary,
            showChevron: false,
            onTap: () => LoginRequiredDialog.show(context, title: item.title),
          ),
      ],
    );
  }
}

class _SupportInfoSection extends StatelessWidget {
  const _SupportInfoSection();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final items = <({Key key, IconData icon, String title, String route})>[
      (
        key: const Key('profile_help_support_tile'),
        icon: Icons.help_outline_rounded,
        title: l10n.helpAndSupportTitle,
        route: RoutePath.helpSupport,
      ),
      (
        key: const Key('profile_about_tile'),
        icon: Icons.info_outline_rounded,
        title: l10n.aboutJatraNovaTitle,
        route: RoutePath.about,
      ),
      (
        key: const Key('profile_privacy_policy_tile'),
        icon: Icons.verified_user_outlined,
        title: l10n.privacyPolicyTitle,
        route: RoutePath.privacyPolicy,
      ),
      (
        key: const Key('profile_terms_tile'),
        icon: Icons.description_outlined,
        title: l10n.termsAndConditions,
        route: RoutePath.termsConditions,
      ),
    ];

    return ProfileMenuCard(
      key: const Key('profile_support_info_section'),
      header: ProfileSectionHeader(
        title: l10n.supportAndInfoTitle,
        subtitle: l10n.supportAndInfoSubtitle,
        leadingIcon: Icons.grid_view_rounded,
      ),
      children: <Widget>[
        for (final item in items)
          ProfileMenuTile(
            key: item.key,
            leadingIcon: item.icon,
            title: item.title,
            badgeText: l10n.comingSoonBadge,
            badgeColor: colorScheme.onSurfaceVariant,
            onTap: () => context.push(item.route),
          ),
      ],
    );
  }
}

class _TaglineFooter extends StatelessWidget {
  const _TaglineFooter({required this.tagline});

  final String tagline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Row(
      children: <Widget>[
        Expanded(child: Divider(color: colorScheme.outlineVariant)),
        Flexible(
          flex: 4,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.md.w),
            child: Text(
              tagline,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w600,
                color: colorScheme.primary,
              ),
            ),
          ),
        ),
        Expanded(child: Divider(color: colorScheme.outlineVariant)),
      ],
    );
  }
}
