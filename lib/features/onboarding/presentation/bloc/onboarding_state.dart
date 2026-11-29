import 'package:equatable/equatable.dart';

enum OnboardingNavigationTarget { languageSelection }

class OnboardingState extends Equatable {
  const OnboardingState({this.currentPage = 0, this.navigationTarget});

  static const int totalPages = 3;

  final int currentPage;
  final OnboardingNavigationTarget? navigationTarget;

  bool get isFirstPage => currentPage == 0;
  bool get isLastPage => currentPage == totalPages - 1;

  OnboardingState copyWith({
    int? currentPage,
    OnboardingNavigationTarget? navigationTarget,
  }) {
    return OnboardingState(
      currentPage: currentPage ?? this.currentPage,
      navigationTarget: navigationTarget ?? this.navigationTarget,
    );
  }

  @override
  List<Object?> get props => <Object?>[currentPage, navigationTarget];
}
