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
import 'package:jatra_nova/core/theme/app_text_styles.dart';
import 'package:jatra_nova/core/theme/theme_bloc.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/app_secondary_button.dart';
import 'package:jatra_nova/core/widgets/app_status_badge.dart';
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

/// Unified Profile screen serving both guest and signed-in passengers using
/// the shared design system (`AppCard`, `ProfileMenuCard`, `AppStatusBadge`,
/// `ProfileAvatar`, and `AppTextStyles`).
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
      final sessionBloc = context.read<SessionBloc>();
      context.read<ProfileBloc>().add(const ProfileSessionCleared());
      sessionBloc.add(const SessionCleared());
      if (sessionBloc.state.isAuthenticated) {
        await sessionBloc.stream.firstWhere(
          (SessionState state) => !state.isAuthenticated,
        );
      }
      if (context.mounted) {
        context.go(RoutePath.guestHome);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final sessionState = context.watch<SessionBloc>().state;
    final isAuthenticated = sessionState.isAuthenticated;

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
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text(l10n.navProfile),
        ),
        body: SafeArea(
          child: BlocBuilder<ProfileBloc, ProfileState>(
            builder: (BuildContext context, ProfileState profileState) {
              if (isAuthenticated &&
                  (profileState.status == ProfileStatus.initial ||
                      profileState.status == ProfileStatus.loading)) {
                return const LoadingView();
              }

              if (isAuthenticated &&
                  profileState.status == ProfileStatus.failure) {
                return SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.lg.w,
                    AppSpacing.md.h,
                    AppSpacing.lg.w,
                    AppSpacing.lg.h,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      ErrorView(
                        failureType:
                            profileState.failureType ?? FailureType.unknown,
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
                      AppSpacing.verticalXl,
                      _ProfileBrandFooter(tagline: l10n.appTagline),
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
                  AppSpacing.lg.h,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (isAuthenticated && loadedUser != null) ...<Widget>[
                      _AuthenticatedProfileHeader(user: loadedUser),
                      AppSpacing.verticalLg,
                      _AuthenticatedAccountSection(l10n: l10n),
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
                    ] else ...<Widget>[
                      _GuestProfileHeader(l10n: l10n),
                      AppSpacing.verticalLg,
                      const _AppPreferencesSection(),
                      AppSpacing.verticalLg,
                      _GuestAccountAccessCard(l10n: l10n),
                      AppSpacing.verticalLg,
                      _GuestAccountOnlyFeaturesSection(l10n: l10n),
                      AppSpacing.verticalLg,
                      const _SupportInfoSection(),
                    ],
                    AppSpacing.verticalXl,
                    _ProfileBrandFooter(tagline: l10n.appTagline),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Shared crisp [AppCard] hero header layout used by both Guest and
/// Registered Profile to keep both states in the same visual family.
class _ProfileHeroCard extends StatelessWidget {
  const _ProfileHeroCard({
    required Key cardKey,
    required this.avatar,
    required this.badge,
    required this.title,
    required this.details,
  }) : _cardKey = cardKey;

  final Key _cardKey;
  final Widget avatar;
  final Widget badge;
  final Widget title;
  final List<Widget> details;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      key: _cardKey,
      padding: EdgeInsets.all(AppSpacing.lg.w),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          avatar,
          AppSpacing.horizontalLg,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                badge,
                AppSpacing.verticalSm,
                title,
                for (final detail in details) ...<Widget>[
                  AppSpacing.verticalXs,
                  detail,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GuestProfileHeader extends StatelessWidget {
  const _GuestProfileHeader({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return _ProfileHeroCard(
      cardKey: const Key('profile_guest_header'),
      avatar: ProfileAvatar(
        fullName: l10n.guestUserLabel,
        isGuest: true,
        radius: 34.r,
      ),
      badge: AppStatusBadge(
        label: l10n.guestBadge,
        tone: AppBadgeTone.info,
        icon: Icons.person_outline_rounded,
      ),
      title: Text(
        l10n.guestUserLabel,
        style: AppTextStyles.headline(
          context,
        ).copyWith(color: colorScheme.onSurface),
      ),
      details: <Widget>[
        Text(
          l10n.guestHeroExploreSubtitle,
          style: AppTextStyles.bodySmall(
            context,
          ).copyWith(color: colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _GuestAccountAccessCard extends StatelessWidget {
  const _GuestAccountAccessCard({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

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
                style: AppTextStyles.bodySmall(
                  context,
                ).copyWith(color: colorScheme.onSurfaceVariant),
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
    final colorScheme = Theme.of(context).colorScheme;
    final email = user.email?.trim();
    final hasEmail = email != null && email.isNotEmpty;

    return _ProfileHeroCard(
      cardKey: const Key('profile_authenticated_header'),
      avatar: ProfileAvatar(
        fullName: user.fullName,
        avatarKey: user.avatarKey,
        radius: 34.r,
      ),
      badge: AppStatusBadge(
        label: l10n.demoAccountBadge,
        tone: AppBadgeTone.info,
        icon: Icons.verified_user_outlined,
      ),
      title: Text(
        user.fullName,
        key: const Key('profile_user_full_name'),
        style: AppTextStyles.headline(
          context,
        ).copyWith(color: colorScheme.onSurface),
      ),
      details: <Widget>[
        _HeaderContactRow(
          icon: Icons.phone_outlined,
          text: user.mobile,
          textKey: const Key('profile_user_mobile'),
        ),
        if (hasEmail)
          _HeaderContactRow(
            icon: Icons.email_outlined,
            text: email,
            textKey: const Key('profile_user_email'),
          ),
      ],
    );
  }
}

class _HeaderContactRow extends StatelessWidget {
  const _HeaderContactRow({
    required this.icon,
    required this.text,
    this.textKey,
  });

  final IconData icon;
  final String text;
  final Key? textKey;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      children: <Widget>[
        Icon(icon, size: 15.sp, color: colorScheme.onSurfaceVariant),
        AppSpacing.horizontalXs,
        Expanded(
          child: Text(
            text,
            key: textKey,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.bodySmall(
              context,
            ).copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ),
      ],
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
            String? badgeText,
          })
        >[
          (
            key: const Key('profile_edit_profile_tile'),
            icon: Icons.edit_outlined,
            title: l10n.editProfileTitle,
            subtitle: l10n.editProfileSubtitle,
            route: RoutePath.editProfile,
            badgeText: null,
          ),
          (
            key: const Key('profile_personal_info_tile'),
            icon: Icons.badge_outlined,
            title: l10n.personalInformationTitle,
            subtitle: l10n.personalInformationSubtitle,
            route: RoutePath.personalInfo,
            badgeText: null,
          ),
          (
            key: const Key('profile_saved_passengers_tile'),
            icon: Icons.group_outlined,
            title: l10n.savedPassengersTitle,
            subtitle: l10n.savedPassengersSubtitle,
            route: RoutePath.savedPassengers,
            badgeText: null,
          ),
          (
            key: const Key('profile_my_bookings_tile'),
            icon: Icons.calendar_today_outlined,
            title: l10n.myBookingsTitle,
            subtitle: l10n.myBookingsSubtitle,
            route: RoutePath.myBookings,
            badgeText: null,
          ),
          (
            key: const Key('profile_ticket_flex_hub_tile'),
            icon: Icons.swap_horiz_rounded,
            title: l10n.ticketFlexTitle,
            subtitle: l10n.ticketFlexHubProfileSubtitle,
            route: RoutePath.exchange,
            badgeText: null,
          ),
          (
            key: const Key('profile_ticket_flex_incoming_tile'),
            icon: Icons.move_to_inbox_rounded,
            title: l10n.ticketFlexIncomingProfileTitle,
            subtitle: l10n.ticketFlexIncomingProfileSubtitle,
            route: RoutePath.ticketFlexIncoming,
            badgeText: null,
          ),
          (
            key: const Key('profile_notifications_inbox_tile'),
            icon: Icons.notifications_active_outlined,
            title: l10n.notificationsTitle,
            subtitle: l10n.notificationsProfileSubtitle,
            route: RoutePath.notifications,
            badgeText: null,
          ),
          (
            key: const Key('profile_demo_operator_tile'),
            icon: Icons.admin_panel_settings_outlined,
            title: l10n.demoOperatorTitle,
            subtitle: l10n.demoOperatorProfileSubtitle,
            route: RoutePath.demoOperator,
            badgeText: l10n.demoBadge,
          ),
          (
            key: const Key('profile_notification_prefs_tile'),
            icon: Icons.notifications_outlined,
            title: l10n.notificationPreferencesTitle,
            subtitle: l10n.notificationPreferencesSubtitle,
            route: RoutePath.notificationPreferences,
            badgeText: l10n.comingSoonBadge,
          ),
          (
            key: const Key('profile_account_management_tile'),
            icon: Icons.manage_accounts_outlined,
            title: l10n.accountManagementTitle,
            subtitle: l10n.accountManagementSubtitle,
            route: RoutePath.accountManagement,
            badgeText: l10n.comingSoonBadge,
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
            badgeText: item.badgeText,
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
        key: const Key('profile_restricted_ticket_flex'),
        icon: Icons.swap_horiz_rounded,
        title: l10n.ticketFlexTitle,
      ),
      (
        key: const Key('profile_restricted_notifications_inbox'),
        icon: Icons.notifications_active_outlined,
        title: l10n.notificationsTitle,
      ),
      (
        key: const Key('profile_restricted_demo_operator'),
        icon: Icons.admin_panel_settings_outlined,
        title: l10n.demoOperatorTitle,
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

/// Shared bottom brand skyline and tagline footer matching the reference
/// Profile composition while remaining readable in Light and Dark themes.
class _ProfileBrandFooter extends StatelessWidget {
  const _ProfileBrandFooter({required this.tagline});

  final String tagline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ClipRect(
          child: SizedBox(
            height: 76.h,
            width: double.infinity,
            child: ShaderMask(
              shaderCallback: (Rect bounds) {
                return const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[Colors.transparent, Colors.black],
                  stops: <double>[0.0, 0.45],
                ).createShader(bounds);
              },
              blendMode: BlendMode.dstIn,
              child: Opacity(
                opacity: isDark ? 0.16 : 0.75,
                child: Image.asset(
                  AppAssets.profileBackground,
                  key: const Key('profile_footer_skyline'),
                  fit: BoxFit.cover,
                  alignment: Alignment.bottomCenter,
                ),
              ),
            ),
          ),
        ),
        AppSpacing.verticalSm,
        Row(
          children: <Widget>[
            Expanded(child: Divider(color: colorScheme.outlineVariant)),
            Flexible(
              flex: 4,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpacing.md.w),
                child: Text(
                  tagline,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodyMedium(context).copyWith(
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.primary,
                  ),
                ),
              ),
            ),
            Expanded(child: Divider(color: colorScheme.outlineVariant)),
          ],
        ),
      ],
    );
  }
}
