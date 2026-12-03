import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/app_secondary_button.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Reusable dialog informing guest users that authentication is required to
/// access an account-dependent feature and offering Login / Register routes.
class LoginRequiredDialog extends StatelessWidget {
  const LoginRequiredDialog({
    super.key,
    this.title,
    this.message,
    this.onLoginPressed,
    this.onRegisterPressed,
  });

  final String? title;
  final String? message;
  final VoidCallback? onLoginPressed;
  final VoidCallback? onRegisterPressed;

  static Future<void> show(
    BuildContext context, {
    String? title,
    String? message,
    VoidCallback? onLoginPressed,
    VoidCallback? onRegisterPressed,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => LoginRequiredDialog(
        title: title,
        message: message,
        onLoginPressed: onLoginPressed,
        onRegisterPressed: onRegisterPressed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Dialog(
      insetPadding: EdgeInsets.symmetric(horizontal: AppSpacing.xl.w),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 360.w),
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.xl.w),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 56.w,
                  height: 56.w,
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.lock_outline_rounded,
                    size: 28.sp,
                    color: colorScheme.primary,
                  ),
                ),
                AppSpacing.verticalLg,
                Text(
                  title ?? l10n.loginRequiredBadge,
                  key: const Key('login_required_dialog_title'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
                AppSpacing.verticalSm,
                Text(
                  message ?? l10n.loginRequiredDialogMessage,
                  key: const Key('login_required_dialog_message'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                AppSpacing.verticalXl,
                AppPrimaryButton(
                  key: const Key('login_required_dialog_login_button'),
                  label: l10n.login,
                  onPressed: () {
                    Navigator.of(context).pop();
                    if (onLoginPressed != null) {
                      onLoginPressed!();
                    } else {
                      GoRouter.maybeOf(context)?.push(RoutePath.login);
                    }
                  },
                ),
                AppSpacing.verticalSm,
                AppSecondaryButton(
                  key: const Key('login_required_dialog_register_button'),
                  label: l10n.register,
                  onPressed: () {
                    Navigator.of(context).pop();
                    if (onRegisterPressed != null) {
                      onRegisterPressed!();
                    } else {
                      GoRouter.maybeOf(context)?.push(RoutePath.register);
                    }
                  },
                ),
                AppSpacing.verticalXs,
                TextButton(
                  key: const Key('login_required_dialog_cancel_button'),
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.cancel),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
