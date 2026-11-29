import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:jatra_nova/features/onboarding/presentation/bloc/onboarding_event.dart';
import 'package:jatra_nova/features/onboarding/presentation/bloc/onboarding_state.dart';

/// Handles onboarding page navigation and completion persistence.
@injectable
class OnboardingBloc extends Bloc<OnboardingEvent, OnboardingState> {
  OnboardingBloc(this._preferencesService) : super(const OnboardingState()) {
    on<OnboardingStarted>(_onStarted);
    on<OnboardingPageChanged>(_onPageChanged);
    on<OnboardingNextRequested>(_onNextRequested);
    on<OnboardingPreviousRequested>(_onPreviousRequested);
    on<OnboardingSkipRequested>(_onSkipRequested);
    on<OnboardingCompletedRequested>(_onCompletedRequested);
  }

  final IPreferencesService _preferencesService;

  void _onStarted(OnboardingStarted event, Emitter<OnboardingState> emit) {
    if (state.navigationTarget != null) {
      return;
    }
    final clampedPage = event.initialPage.clamp(
      0,
      OnboardingState.totalPages - 1,
    );
    if (clampedPage == state.currentPage) {
      return;
    }
    emit(state.copyWith(currentPage: clampedPage));
  }

  void _onPageChanged(
    OnboardingPageChanged event,
    Emitter<OnboardingState> emit,
  ) {
    if (state.navigationTarget != null) {
      return;
    }
    if (event.page < 0 || event.page >= OnboardingState.totalPages) {
      return;
    }
    if (event.page == state.currentPage) {
      return;
    }
    emit(state.copyWith(currentPage: event.page));
  }

  void _onNextRequested(
    OnboardingNextRequested event,
    Emitter<OnboardingState> emit,
  ) {
    if (state.navigationTarget != null || state.isLastPage) {
      return;
    }
    emit(state.copyWith(currentPage: state.currentPage + 1));
  }

  void _onPreviousRequested(
    OnboardingPreviousRequested event,
    Emitter<OnboardingState> emit,
  ) {
    if (state.navigationTarget != null || state.isFirstPage) {
      return;
    }
    emit(state.copyWith(currentPage: state.currentPage - 1));
  }

  Future<void> _onSkipRequested(
    OnboardingSkipRequested event,
    Emitter<OnboardingState> emit,
  ) async {
    await _completeOnboardingAndNavigate(emit);
  }

  Future<void> _onCompletedRequested(
    OnboardingCompletedRequested event,
    Emitter<OnboardingState> emit,
  ) async {
    await _completeOnboardingAndNavigate(emit);
  }

  Future<void> _completeOnboardingAndNavigate(
    Emitter<OnboardingState> emit,
  ) async {
    if (state.navigationTarget ==
        OnboardingNavigationTarget.languageSelection) {
      return;
    }
    if (!_preferencesService.onboardingCompleted) {
      await _preferencesService.setOnboardingCompleted(true);
    }
    emit(
      state.copyWith(
        navigationTarget: OnboardingNavigationTarget.languageSelection,
      ),
    );
  }
}
