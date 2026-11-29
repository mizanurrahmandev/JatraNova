import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:jatra_nova/features/onboarding/presentation/bloc/onboarding_bloc.dart';
import 'package:jatra_nova/features/onboarding/presentation/bloc/onboarding_event.dart';
import 'package:jatra_nova/features/onboarding/presentation/bloc/onboarding_state.dart';
import 'package:mocktail/mocktail.dart';

class _MockPreferencesService extends Mock implements IPreferencesService {}

void main() {
  late OnboardingBloc onboardingBloc;
  late _MockPreferencesService preferencesService;

  setUp(() {
    preferencesService = _MockPreferencesService();
    when(() => preferencesService.onboardingCompleted).thenReturn(false);
    when(
      () => preferencesService.setOnboardingCompleted(any()),
    ).thenAnswer((_) async => true);
    onboardingBloc = OnboardingBloc(preferencesService);
  });

  tearDown(() async {
    await onboardingBloc.close();
  });

  group('OnboardingBloc', () {
    test('initial state starts at page 0 without navigationTarget', () {
      expect(onboardingBloc.state, const OnboardingState());
      expect(onboardingBloc.state.currentPage, 0);
      expect(onboardingBloc.state.isFirstPage, isTrue);
      expect(onboardingBloc.state.isLastPage, isFalse);
    });

    test('OnboardingStarted clamps initialPage within valid bounds', () async {
      onboardingBloc
        ..add(const OnboardingStarted(initialPage: 2))
        ..add(const OnboardingStarted(initialPage: 99));

      await expectLater(
        onboardingBloc.stream,
        emits(const OnboardingState(currentPage: 2)),
      );
      verifyNever(() => preferencesService.setOnboardingCompleted(any()));
    });

    test(
      'OnboardingPageChanged updates currentPage without completing onboarding',
      () async {
        onboardingBloc
          ..add(const OnboardingPageChanged(1))
          ..add(const OnboardingPageChanged(2))
          ..add(const OnboardingPageChanged(1))
          ..add(const OnboardingPageChanged(0));

        await expectLater(
          onboardingBloc.stream,
          emitsInOrder(const <OnboardingState>[
            OnboardingState(currentPage: 1),
            OnboardingState(currentPage: 2),
            OnboardingState(currentPage: 1),
            OnboardingState(currentPage: 0),
          ]),
        );
        verifyNever(() => preferencesService.setOnboardingCompleted(any()));
      },
    );

    test(
      'ignores out-of-bounds and duplicate OnboardingPageChanged events',
      () async {
        final emitted = <OnboardingState>[];
        final sub = onboardingBloc.stream.listen(emitted.add);
        addTearDown(sub.cancel);

        onboardingBloc
          ..add(const OnboardingPageChanged(-1))
          ..add(const OnboardingPageChanged(0))
          ..add(const OnboardingPageChanged(3));
        await Future<void>.delayed(Duration.zero);

        expect(emitted, isEmpty);
        expect(onboardingBloc.state.currentPage, 0);
      },
    );

    test(
      'OnboardingNextRequested and OnboardingPreviousRequested respect boundaries',
      () async {
        onboardingBloc
          ..add(const OnboardingPreviousRequested()) // ignored at 0
          ..add(const OnboardingNextRequested()) // 0 -> 1
          ..add(const OnboardingNextRequested()) // 1 -> 2
          ..add(const OnboardingNextRequested()) // ignored at 2
          ..add(const OnboardingPreviousRequested()); // 2 -> 1

        await expectLater(
          onboardingBloc.stream,
          emitsInOrder(const <OnboardingState>[
            OnboardingState(currentPage: 1),
            OnboardingState(currentPage: 2),
            OnboardingState(currentPage: 1),
          ]),
        );
        verifyNever(() => preferencesService.setOnboardingCompleted(any()));
      },
    );

    test(
      'persists onboarding_completed before navigating to languageSelection on OnboardingSkipRequested',
      () async {
        final completer = Completer<bool>();
        when(
          () => preferencesService.setOnboardingCompleted(true),
        ).thenAnswer((_) => completer.future);

        final emitted = <OnboardingState>[];
        final sub = onboardingBloc.stream.listen(emitted.add);
        addTearDown(sub.cancel);

        onboardingBloc.add(const OnboardingSkipRequested());
        await Future<void>.delayed(Duration.zero);

        expect(emitted, isEmpty);
        verify(() => preferencesService.setOnboardingCompleted(true)).called(1);

        completer.complete(true);
        await Future<void>.delayed(Duration.zero);

        expect(emitted, const <OnboardingState>[
          OnboardingState(
            currentPage: 0,
            navigationTarget: OnboardingNavigationTarget.languageSelection,
          ),
        ]);
      },
    );

    test(
      'prevents duplicate persistence and navigation on repeated OnboardingSkipRequested',
      () async {
        onboardingBloc
          ..add(const OnboardingSkipRequested())
          ..add(const OnboardingSkipRequested());

        await expectLater(
          onboardingBloc.stream,
          emits(
            const OnboardingState(
              currentPage: 0,
              navigationTarget: OnboardingNavigationTarget.languageSelection,
            ),
          ),
        );
        verify(() => preferencesService.setOnboardingCompleted(true)).called(1);
      },
    );

    test(
      'persists onboarding_completed once and navigates to languageSelection on OnboardingCompletedRequested',
      () async {
        onboardingBloc
          ..add(const OnboardingPageChanged(2))
          ..add(const OnboardingCompletedRequested());

        await expectLater(
          onboardingBloc.stream,
          emitsInOrder(const <OnboardingState>[
            OnboardingState(currentPage: 2),
            OnboardingState(
              currentPage: 2,
              navigationTarget: OnboardingNavigationTarget.languageSelection,
            ),
          ]),
        );
        verify(() => preferencesService.setOnboardingCompleted(true)).called(1);
      },
    );

    test(
      'does not rewrite onboarding_completed when already persisted',
      () async {
        when(() => preferencesService.onboardingCompleted).thenReturn(true);
        onboardingBloc.add(const OnboardingCompletedRequested());

        await expectLater(
          onboardingBloc.stream,
          emits(
            const OnboardingState(
              currentPage: 0,
              navigationTarget: OnboardingNavigationTarget.languageSelection,
            ),
          ),
        );
        verifyNever(() => preferencesService.setOnboardingCompleted(any()));
      },
    );
  });
}
