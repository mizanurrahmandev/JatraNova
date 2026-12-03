import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Shared failure state view mapping [FailureType] to localized copy and retry.
class ErrorView extends StatelessWidget {
  const ErrorView({
    super.key,
    this.failureType = FailureType.unknown,
    this.message,
    this.onRetry,
  });

  final FailureType failureType;
  final String? message;
  final VoidCallback? onRetry;

  String _resolveLocalizedMessage(AppLocalizations l10n) {
    if (message != null && message!.isNotEmpty) {
      return message!;
    }
    return switch (failureType) {
      FailureType.database => l10n.errorDatabase,
      FailureType.notFound => l10n.errorNotFound,
      FailureType.validation => l10n.errorValidation,
      FailureType.conflict => l10n.errorConflict,
      FailureType.holdExpired => l10n.errorHoldExpired,
      FailureType.notEligible => l10n.errorNotEligible,
      FailureType.unauthorized => l10n.errorUnauthorized,
      FailureType.unknown => l10n.errorGeneric,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Center(
      child: Padding(
        padding: EdgeInsets.all(AppSpacing.xl.w),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 320.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 64.w,
                height: 64.w,
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.destructiveSurfaceDark
                      : AppColors.destructiveSurfaceLight,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.error_outline_rounded,
                  size: 32.sp,
                  color: colorScheme.error,
                ),
              ),
              AppSpacing.verticalLg,
              Text(
                _resolveLocalizedMessage(l10n),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurface,
                ),
              ),
              if (onRetry != null) ...<Widget>[
                AppSpacing.verticalXl,
                AppPrimaryButton(
                  label: l10n.retry,
                  onPressed: onRetry,
                  expand: false,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
