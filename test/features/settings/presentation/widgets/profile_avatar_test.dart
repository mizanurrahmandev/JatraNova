import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/features/settings/domain/entities/profile_avatar_presets.dart';
import 'package:jatra_nova/features/settings/presentation/widgets/profile_avatar.dart';

void main() {
  Widget buildHarness(Widget child, {ThemeData? theme}) {
    return ScreenUtilInit(
      designSize: const Size(
        AppConstants.designWidth,
        AppConstants.designHeight,
      ),
      builder: (_, _) => MaterialApp(
        theme: theme ?? AppTheme.light,
        home: Scaffold(body: Center(child: child)),
      ),
    );
  }

  group('ProfileAvatar', () {
    test(
      'extractInitials handles multi-word, single-word, and blank names',
      () {
        expect(ProfileAvatar.extractInitials('Rahim Ahmed'), 'RA');
        expect(ProfileAvatar.extractInitials('  Karim  '), 'K');
        expect(ProfileAvatar.extractInitials('Syed Mizanur Rahman'), 'SR');
        expect(ProfileAvatar.extractInitials('   '), '?');
      },
    );

    testWidgets('renders guest icon when isGuest is true', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        buildHarness(
          const ProfileAvatar(fullName: 'Guest User', isGuest: true),
        ),
      );
      expect(
        find.byKey(const Key('profile_avatar_guest_icon')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('profile_avatar_initials')), findsNothing);
    });

    testWidgets('renders preset icon for known preset avatarKey', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        buildHarness(
          const ProfileAvatar(
            fullName: 'Rahim Ahmed',
            avatarKey: 'preset_traveler',
          ),
        ),
      );
      expect(
        find.byKey(const Key('profile_avatar_preset_preset_traveler')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('profile_avatar_initials')), findsNothing);
    });

    testWidgets(
      'falls back to initials for initials key or unknown preset key',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          buildHarness(
            const ProfileAvatar(fullName: 'Rahim Ahmed', avatarKey: 'initials'),
          ),
        );
        expect(
          find.byKey(const Key('profile_avatar_initials')),
          findsOneWidget,
        );
        expect(find.text('RA'), findsOneWidget);

        await tester.pumpWidget(
          buildHarness(
            const ProfileAvatar(
              fullName: 'Karim Hossain',
              avatarKey: 'unknown_preset_xyz',
            ),
          ),
        );
        expect(
          find.byKey(const Key('profile_avatar_initials')),
          findsOneWidget,
        );
        expect(find.text('KH'), findsOneWidget);
      },
    );

    testWidgets(
      'renders presets cleanly without shadow and adapts colors in Light and Dark themes',
      (WidgetTester tester) async {
        for (final entry in <(ThemeData, Color, Color)>[
          (
            AppTheme.light,
            AppColors.lightCardBorder,
            AppColors.lightIconBgBlue,
          ),
          (AppTheme.dark, AppColors.darkCardBorder, AppColors.darkIconBgBlue),
        ]) {
          final (theme, expectedBorder, expectedTravelerBg) = entry;
          for (final key in ProfileAvatarPresets.selectablePresets) {
            await tester.pumpWidget(
              buildHarness(
                ProfileAvatar(fullName: 'Rahim Ahmed', avatarKey: key),
                theme: theme,
              ),
            );
            await tester.pumpAndSettle();

            final outer = tester.widget<Container>(
              find.byKey(const Key('profile_avatar')),
            );
            final outerDecoration = outer.decoration! as BoxDecoration;
            expect(outerDecoration.boxShadow, isNull);
            expect(
              (outerDecoration.border! as Border).top.color,
              expectedBorder,
            );

            if (key == ProfileAvatarPresets.traveler) {
              final circleAvatar = tester.widget<CircleAvatar>(
                find.byType(CircleAvatar),
              );
              expect(circleAvatar.backgroundColor, expectedTravelerBg);
            }
          }
        }
      },
    );
  });
}
