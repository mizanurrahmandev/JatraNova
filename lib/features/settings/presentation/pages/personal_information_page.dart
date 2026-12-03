import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/error_view.dart';
import 'package:jatra_nova/core/widgets/loading_view.dart';
import 'package:jatra_nova/core/widgets/profile_menu_card.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/profile_bloc.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/profile_event.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/profile_state.dart';
import 'package:jatra_nova/features/settings/presentation/widgets/profile_avatar.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Read-only Personal Information screen backed by SQLite [UserEntity] via
/// [ProfileBloc], offering navigation to [EditProfilePage].
class PersonalInformationPage extends StatelessWidget {
  const PersonalInformationPage({super.key});

  @override
  Widget build(BuildContext context) {
    final userId = context.read<SessionBloc>().state.userId;
    return BlocProvider<ProfileBloc>(
      create: (_) => getIt<ProfileBloc>()..add(ProfileLoadRequested(userId)),
      child: const _PersonalInformationView(),
    );
  }
}

class _PersonalInformationView extends StatelessWidget {
  const _PersonalInformationView();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final userId = context.read<SessionBloc>().state.userId;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.personalInformationTitle),
        leading: IconButton(
          key: const Key('personal_info_back_button'),
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            final router = GoRouter.maybeOf(context);
            if (router != null && router.canPop()) {
              router.pop();
            } else {
              context.go(RoutePath.profile);
            }
          },
        ),
      ),
      body: SafeArea(
        child: BlocBuilder<ProfileBloc, ProfileState>(
          builder: (BuildContext context, ProfileState state) {
            if (state.status == ProfileStatus.initial ||
                state.status == ProfileStatus.loading) {
              return const LoadingView();
            }

            if (state.status == ProfileStatus.failure || state.user == null) {
              return ErrorView(
                failureType: state.failureType ?? FailureType.notFound,
                onRetry: () => context.read<ProfileBloc>().add(
                  ProfileLoadRequested(userId),
                ),
              );
            }

            final user = state.user!;
            final email = user.email?.trim();
            final displayEmail = (email != null && email.isNotEmpty)
                ? email
                : l10n.notProvidedLabel;

            return SingleChildScrollView(
              padding: EdgeInsets.all(AppSpacing.lg.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: ProfileAvatar(
                      fullName: user.fullName,
                      avatarKey: user.avatarKey,
                      radius: 42.r,
                    ),
                  ),
                  AppSpacing.verticalLg,
                  ProfileMenuCard(
                    children: <Widget>[
                      ProfileMenuTile(
                        leadingIcon: Icons.person_outline_rounded,
                        title: l10n.fullNameHint,
                        subtitle: user.fullName,
                        showChevron: false,
                      ),
                      ProfileMenuTile(
                        leadingIcon: Icons.phone_outlined,
                        title: l10n.phoneHint,
                        subtitle: user.mobile,
                        showChevron: false,
                      ),
                      ProfileMenuTile(
                        leadingIcon: Icons.email_outlined,
                        title: l10n.emailHint,
                        subtitle: displayEmail,
                        showChevron: false,
                      ),
                      ProfileMenuTile(
                        leadingIcon: Icons.verified_user_outlined,
                        title: l10n.accountTypeLabel,
                        subtitle: l10n.demoAccountBadge,
                        showChevron: false,
                      ),
                    ],
                  ),
                  AppSpacing.verticalXl,
                  AppPrimaryButton(
                    key: const Key('personal_info_edit_button'),
                    label: l10n.editProfileTitle,
                    leadingIcon: Icons.edit_outlined,
                    onPressed: () async {
                      final updated = await context.push<UserEntity>(
                        RoutePath.editProfile,
                      );
                      if (!context.mounted) {
                        return;
                      }
                      if (updated != null) {
                        context.read<ProfileBloc>().add(
                          ProfileUserUpdated(updated),
                        );
                      } else {
                        context.read<ProfileBloc>().add(
                          ProfileLoadRequested(userId),
                        );
                      }
                    },
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
