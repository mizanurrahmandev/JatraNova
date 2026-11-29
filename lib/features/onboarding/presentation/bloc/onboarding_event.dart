import 'package:equatable/equatable.dart';

abstract class OnboardingEvent extends Equatable {
  const OnboardingEvent();

  @override
  List<Object?> get props => <Object?>[];
}

/// Triggered when the onboarding flow initializes on a specific page index.
class OnboardingStarted extends OnboardingEvent {
  const OnboardingStarted({this.initialPage = 0});

  final int initialPage;

  @override
  List<Object?> get props => <Object?>[initialPage];
}

/// Triggered when the active onboarding page changes via swipe.
class OnboardingPageChanged extends OnboardingEvent {
  const OnboardingPageChanged(this.page);

  final int page;

  @override
  List<Object?> get props => <Object?>[page];
}

/// Triggered when the user taps Next on an onboarding screen.
class OnboardingNextRequested extends OnboardingEvent {
  const OnboardingNextRequested();
}

/// Triggered when the user taps Previous on an onboarding screen.
class OnboardingPreviousRequested extends OnboardingEvent {
  const OnboardingPreviousRequested();
}

/// Triggered when the user taps Skip on an onboarding screen.
class OnboardingSkipRequested extends OnboardingEvent {
  const OnboardingSkipRequested();
}

/// Triggered when the user taps Get Started on the final onboarding screen.
class OnboardingCompletedRequested extends OnboardingEvent {
  const OnboardingCompletedRequested();
}
