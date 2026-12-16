/// Centralized asset path constants for the JatraNova application.
///
/// Every image, illustration, and background asset used in the app must be
/// referenced through this class. Never hardcode asset path strings inside
/// widgets or pages.
abstract final class AppAssets {
  // ── Backgrounds ──────────────────────────────────────────────────────

  static const String splashBackground =
      'assets/backgrounds/splash_background.jpg';
  static const String onboardingBackground =
      'assets/backgrounds/background_onboarding.jpg';
  static const String languageSelectionBackground =
      'assets/backgrounds/background_langulage.jpg';
  static const String resetPasswordBackground =
      'assets/backgrounds/reset_password_bg.jpg';
  static const String searchBackground = 'assets/backgrounds/search_bg.png';
  static const String searchResultBackground =
      'assets/backgrounds/search_result_bg.png';
  static const String generalBackground = 'assets/backgrounds/background.png';
  static const String homeBackground = 'assets/backgrounds/home_bg.png';
  static const String profileBackground =
      'assets/backgrounds/profile_backgroung.png';

  // ── Illustrations ────────────────────────────────────────────────────

  static const String onboardingIllustration1 =
      'assets/illustrations/illustration_1.png';
  static const String onboardingIllustration2 =
      'assets/illustrations/illustration_2.png';
  static const String onboardingIllustration3 =
      'assets/illustrations/illustration_3.png';
  static const String emailIllustration =
      'assets/illustrations/email_illustration.png';
  static const String busIllustration =
      'assets/illustrations/bus_illustration.png';
  static const String searchBusIllustration =
      'assets/illustrations/search_bus_illustration.jpg';

  // ── Images ───────────────────────────────────────────────────────────

  static const String busLogo = 'assets/images/bus_logo.png';
  static const String busIcon = 'assets/images/bus_icon.jpg';
  static const String googleLogo = 'assets/images/google_logo.png';

  // ── Popular Routes & Buses Photos ────────────────────────────────────

  static const String busPhoto1 = 'assets/images/1.jpg';
  static const String busPhoto2 = 'assets/images/2.jpg';
  static const String busPhoto3 = 'assets/images/5.jpg';
  static const String busPhoto4 = 'assets/images/6.jpg';
  static const String busPhoto5 = 'assets/images/4.jpg';
  static const String busPhoto6 = 'assets/images/3.jpg';

  static const List<String> popularBusPhotos = <String>[
    busPhoto1,
    busPhoto2,
    busPhoto3,
    busPhoto4,
    busPhoto5,
    busPhoto6,
  ];

  // ── Bus Layout JSON Blueprints ───────────────────────────────────────

  static const String layoutNonAc2x2 = 'assets/layouts/non_ac_2x2.json';
  static const String layoutAcBusiness2x1 =
      'assets/layouts/ac_business_2x1.json';
  static const String layoutAcSleeperMultiDeck =
      'assets/layouts/ac_sleeper_multi_deck.json';
}
