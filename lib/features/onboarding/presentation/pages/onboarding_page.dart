import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/constants/app_assets.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/features/onboarding/presentation/bloc/onboarding_bloc.dart';
import 'package:jatra_nova/features/onboarding/presentation/bloc/onboarding_event.dart';
import 'package:jatra_nova/features/onboarding/presentation/bloc/onboarding_state.dart';
import 'package:jatra_nova/features/onboarding/presentation/pages/onboarding_page_1.dart';
import 'package:jatra_nova/features/onboarding/presentation/pages/onboarding_page_2.dart';
import 'package:jatra_nova/features/onboarding/presentation/pages/onboarding_page_3.dart';
import 'package:jatra_nova/features/onboarding/presentation/widgets/onboarding_dots_indicator.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Hosts the three onboarding screens with a stationary background, Skip
/// header, page indicator, and bottom CTA button, while only the illustration
/// and text content area participates in horizontal [PageView] swiping.
class OnboardingPage extends StatelessWidget {
  const OnboardingPage({super.key, this.initialPage = 0});

  final int initialPage;

  @override
  Widget build(BuildContext context) {
    final clampedInitialPage = initialPage.clamp(
      0,
      OnboardingState.totalPages - 1,
    );
    return BlocProvider<OnboardingBloc>(
      create: (_) =>
          getIt<OnboardingBloc>()
            ..add(OnboardingStarted(initialPage: clampedInitialPage)),
      child: _OnboardingFlowView(initialPage: clampedInitialPage),
    );
  }
}

class _OnboardingFlowView extends StatefulWidget {
  const _OnboardingFlowView({required this.initialPage});

  final int initialPage;

  @override
  State<_OnboardingFlowView> createState() => _OnboardingFlowViewState();
}

class _OnboardingFlowViewState extends State<_OnboardingFlowView> {
  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: widget.initialPage);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return BlocListener<OnboardingBloc, OnboardingState>(
      listener: (BuildContext context, OnboardingState state) {
        if (state.navigationTarget ==
            OnboardingNavigationTarget.languageSelection) {
          context.go(RoutePath.languageSelection);
          return;
        }
        if (_pageController.hasClients) {
          final controllerPage = _pageController.page?.round();
          if (controllerPage != state.currentPage) {
            _pageController.animateToPage(
              state.currentPage,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
            );
          }
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: AppColors.onboardingBackgroundFallback,
          body: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Image.asset(
                AppAssets.onboardingBackground,
                key: const Key('onboarding_stationary_background'),
                fit: BoxFit.cover,
                alignment: Alignment.center,
              ),
              SafeArea(
                child: Column(
                  children: <Widget>[
                    // A. Fixed Header (Skip)
                    Padding(
                      padding: EdgeInsets.only(top: 6.h, right: 14.w),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          key: const Key('onboarding_skip_button'),
                          onPressed: () => context.read<OnboardingBloc>().add(
                            const OnboardingSkipRequested(),
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.secondary,
                            minimumSize: Size(48.w, 44.h),
                            padding: EdgeInsets.symmetric(
                              horizontal: 10.w,
                              vertical: 8.h,
                            ),
                          ),
                          child: Text(
                            l10n.skip,
                            style: TextStyle(
                              color: AppColors.secondary,
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                    // B. Swipeable Content Area
                    Expanded(
                      child: PageView(
                        key: const Key('onboarding_content_page_view'),
                        controller: _pageController,
                        physics: const ClampingScrollPhysics(),
                        onPageChanged: (int index) => context
                            .read<OnboardingBloc>()
                            .add(OnboardingPageChanged(index)),
                        children: const <Widget>[
                          OnboardingPage1(useParentBloc: true),
                          OnboardingPage2(useParentBloc: true),
                          OnboardingPage3(useParentBloc: true),
                        ],
                      ),
                    ),
                    // C. Fixed Bottom Area (Dots Indicator + CTA Button)
                    BlocBuilder<OnboardingBloc, OnboardingState>(
                      builder: (BuildContext context, OnboardingState state) {
                        final isLastPage = state.isLastPage;
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            SizedBox(height: 10.h),
                            OnboardingDotsIndicator(
                              key: const Key('onboarding_dots_indicator'),
                              totalDots: OnboardingState.totalPages,
                              activeIndex: state.currentPage,
                            ),
                            SizedBox(height: 16.h),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 22.w),
                              child: SizedBox(
                                width: double.infinity,
                                height: 54.h,
                                child: ElevatedButton(
                                  key: const Key('onboarding_primary_button'),
                                  onPressed: () =>
                                      context.read<OnboardingBloc>().add(
                                        isLastPage
                                            ? const OnboardingCompletedRequested()
                                            : const OnboardingNextRequested(),
                                      ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor:
                                        AppColors.onboardingButtonNavy,
                                    foregroundColor: AppColors.white,
                                    elevation: 0,
                                    shape: const StadiumBorder(),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Text(
                                        isLastPage
                                            ? l10n.getStarted
                                            : l10n.next,
                                        style: TextStyle(
                                          fontSize: 17.sp,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      SizedBox(width: 10.w),
                                      Icon(
                                        Icons.arrow_forward_rounded,
                                        size: 20.sp,
                                        color: AppColors.white,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(height: 18.h),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
