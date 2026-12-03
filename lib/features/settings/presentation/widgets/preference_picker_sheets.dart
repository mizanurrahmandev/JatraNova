import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_event.dart';
import 'package:jatra_nova/core/theme/theme_bloc.dart';
import 'package:jatra_nova/core/theme/theme_event.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Opens a theme-aware bottom sheet allowing the user to select Light, Dark,
/// or System theme mode via [ThemeBloc].
Future<void> showThemeSelectorSheet(BuildContext context) {
  final themeBloc = context.read<ThemeBloc>();
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
    ),
    builder: (BuildContext sheetContext) {
      final l10n = AppLocalizations.of(sheetContext)!;
      final theme = Theme.of(sheetContext);
      final currentTheme = themeBloc.state.themeMode;

      final options =
          <({Key key, ThemeMode mode, String label, IconData icon})>[
            (
              key: const Key('profile_theme_light'),
              mode: ThemeMode.light,
              label: l10n.themeLight,
              icon: Icons.light_mode_outlined,
            ),
            (
              key: const Key('profile_theme_dark'),
              mode: ThemeMode.dark,
              label: l10n.themeDark,
              icon: Icons.dark_mode_outlined,
            ),
            (
              key: const Key('profile_theme_system'),
              mode: ThemeMode.system,
              label: l10n.themeSystem,
              icon: Icons.brightness_auto_outlined,
            ),
          ];

      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg.w,
          0,
          AppSpacing.lg.w,
          AppSpacing.xl.h,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              l10n.selectThemeTitle,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            AppSpacing.verticalMd,
            for (var i = 0; i < options.length; i++) ...<Widget>[
              if (i > 0) AppSpacing.verticalSm,
              _SelectorOptionTile(
                tileKey: options[i].key,
                icon: options[i].icon,
                title: options[i].label,
                selected: currentTheme == options[i].mode,
                onTap: () {
                  themeBloc.add(ThemeChanged(options[i].mode));
                  Navigator.of(sheetContext).pop();
                },
              ),
            ],
          ],
        ),
      );
    },
  );
}

/// Opens a theme-aware bottom sheet allowing the user to select English or
/// Bangla via [LocaleBloc].
Future<void> showLanguageSelectorSheet(BuildContext context) {
  final localeBloc = context.read<LocaleBloc>();
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
    ),
    builder: (BuildContext sheetContext) {
      final l10n = AppLocalizations.of(sheetContext)!;
      final theme = Theme.of(sheetContext);
      final currentCode = localeBloc.state.locale.languageCode;

      final options = <({Key key, String code, String title, String subtitle})>[
        (
          key: const Key('profile_language_en'),
          code: 'en',
          title: l10n.languageEnglish,
          subtitle: l10n.englishSubtitle,
        ),
        (
          key: const Key('profile_language_bn'),
          code: 'bn',
          title: l10n.languageBangla,
          subtitle: l10n.banglaSubtitle,
        ),
      ];

      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg.w,
          0,
          AppSpacing.lg.w,
          AppSpacing.xl.h,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              l10n.selectLanguageTitle,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            AppSpacing.verticalMd,
            for (var i = 0; i < options.length; i++) ...<Widget>[
              if (i > 0) AppSpacing.verticalSm,
              _SelectorOptionTile(
                tileKey: options[i].key,
                icon: Icons.language_rounded,
                title: options[i].title,
                subtitle: options[i].subtitle,
                selected: currentCode == options[i].code,
                onTap: () {
                  localeBloc.add(LocaleChanged(options[i].code));
                  Navigator.of(sheetContext).pop();
                },
              ),
            ],
          ],
        ),
      );
    },
  );
}

class _SelectorOptionTile extends StatelessWidget {
  const _SelectorOptionTile({
    required this.tileKey,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final Key tileKey;
  final IconData icon;
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Material(
      color: selected
          ? colorScheme.primaryContainer.withValues(alpha: 0.65)
          : colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
      borderRadius: BorderRadius.circular(14.r),
      child: InkWell(
        key: tileKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(14.r),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.lg.w,
            vertical: AppSpacing.md.h,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14.r),
            border: Border.all(
              color: selected
                  ? colorScheme.primary
                  : colorScheme.outlineVariant,
            ),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                icon,
                size: 20.sp,
                color: selected
                    ? colorScheme.primary
                    : colorScheme.onSurfaceVariant,
              ),
              AppSpacing.horizontalMd,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...<Widget>[
                      SizedBox(height: 2.h),
                      Text(
                        subtitle!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                size: 22.sp,
                color: selected
                    ? colorScheme.primary
                    : colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
