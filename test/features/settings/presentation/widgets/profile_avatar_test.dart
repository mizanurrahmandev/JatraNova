import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/features/settings/presentation/widgets/profile_avatar.dart';

void main() {
  Widget buildHarness(Widget child) {
    return ScreenUtilInit(
      designSize: const Size(
        AppConstants.designWidth,
        AppConstants.designHeight,
      ),
      builder: (_, _) => MaterialApp(
        theme: AppTheme.light,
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
  });
}
