// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'JatraNova';

  @override
  String get appNameFirst => 'Jatra';

  @override
  String get appNameSecond => 'Nova';

  @override
  String get appTagline => 'Your Journey, Connected.';

  @override
  String get loading => 'Loading...';

  @override
  String get errorGeneric => 'Something went wrong. Please try again.';

  @override
  String get skip => 'Skip';

  @override
  String get next => 'Next';

  @override
  String get getStarted => 'Get Started';

  @override
  String get onboarding1TitlePrefix => 'Travel Smart\nTravel ';

  @override
  String get onboarding1TitleHighlight => 'Better';

  @override
  String get onboarding1Subtitle =>
      'Book your bus tickets\nwith ease and comfort.';

  @override
  String get onboarding2TitlePrefix => 'Safe & Reliable\n';

  @override
  String get onboarding2TitleHighlight => 'Journey';

  @override
  String get onboarding2Subtitle =>
      'Travel with confidence\nacross Bangladesh.';

  @override
  String get onboarding2TrustPlatform => 'Trusted\nPlatform';

  @override
  String get onboarding2TrustSupport => '24/7\nSupport';

  @override
  String get onboarding2TrustPayments => 'Secure\nPayments';

  @override
  String get onboarding3TitlePrefix => 'Flexible & Connected\n';

  @override
  String get onboarding3TitleHighlight => 'Journeys';

  @override
  String get onboarding3Subtitle =>
      'Easily exchange tickets and connect\nseamlessly across routes.';

  @override
  String get chooseLanguageTitle => 'Choose Language';

  @override
  String get chooseLanguageSubtitle => 'Select your preferred language';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageBangla => 'বাংলা';

  @override
  String get continueLabel => 'Continue';

  @override
  String get welcomePlaceholderTitle => 'Welcome to JatraNova';

  @override
  String get welcomePlaceholderSubtitle =>
      'Welcome screen will be available in the next step.';

  @override
  String get welcomeTitle => 'Welcome to\nJatraNova';

  @override
  String get welcomeSubtitle =>
      'Book, track and manage\nyour journeys with ease.';

  @override
  String get login => 'Login';

  @override
  String get register => 'Register';

  @override
  String get orDivider => 'or';

  @override
  String get continueAsGuest => 'Continue as Guest';

  @override
  String get loginPlaceholderTitle => 'Login';

  @override
  String get registerPlaceholderTitle => 'Register';

  @override
  String get guestHomePlaceholderTitle => 'Guest Home';

  @override
  String get comingSoonSubtitle =>
      'This screen will be implemented in the next step.';

  @override
  String get loginTitle => 'Login';

  @override
  String get loginSubtitle => 'Welcome back!';

  @override
  String get emailHint => 'Email Address';

  @override
  String get passwordHint => 'Password';

  @override
  String get forgotPassword => 'Forgot Password?';

  @override
  String get orContinueWith => 'or continue with';

  @override
  String get continueWithGoogle => 'Google';

  @override
  String get dontHaveAccount => 'Don\'t have an account?';

  @override
  String get emailRequiredError => 'Please enter your email address.';

  @override
  String get emailInvalidError => 'Please enter a valid email address.';

  @override
  String get passwordRequiredError => 'Please enter your password.';

  @override
  String get loginNotImplementedNotice =>
      'Login submission is not yet connected.';

  @override
  String get socialLoginUnavailableNotice =>
      'Social login is not available in this offline demo.';

  @override
  String get forgotPasswordPlaceholderTitle => 'Forgot Password';

  @override
  String get createAccountTitle => 'Create Account';

  @override
  String get createAccountSubtitle => 'Join JatraNova today';

  @override
  String get fullNameHint => 'Full Name';

  @override
  String get phoneHint => 'Phone Number';

  @override
  String get agreeTermsPrefix => 'I agree to the ';

  @override
  String get termsAndConditions => 'Terms & Conditions';

  @override
  String get alreadyHaveAccount => 'Already have an account?';

  @override
  String get fullNameRequiredError => 'Please enter your full name.';

  @override
  String get phoneRequiredError => 'Please enter your phone number.';

  @override
  String get phoneInvalidError => 'Please enter a valid phone number.';

  @override
  String get passwordMinLengthError =>
      'Password must be at least 6 characters.';

  @override
  String get termsRequiredError => 'Please agree to the Terms & Conditions.';

  @override
  String get registerNotImplementedNotice =>
      'Account registration is not yet connected.';

  @override
  String get resetPasswordTitle => 'Reset Your Password';

  @override
  String get resetPasswordSubtitle =>
      'Password recovery is not active in this\nlocal demo. Enter your email to preview.';

  @override
  String get sendResetLink => 'Continue (Demo)';

  @override
  String get backToLogin => 'Back to Login';

  @override
  String get forgotPasswordNotImplementedNotice =>
      'Password recovery is not available in this offline demo. No email was sent.';

  @override
  String get greetingMorning => 'Good morning,';

  @override
  String get greetingAfternoon => 'Good afternoon,';

  @override
  String get greetingEvening => 'Good evening,';

  @override
  String get travelerName => 'Traveler';

  @override
  String get homeHeroSubtitle => 'Where do you want to\ngo today?';

  @override
  String get fromLabel => 'From';

  @override
  String get toLabel => 'To';

  @override
  String get dateLabel => 'Date';

  @override
  String get passengersLabel => 'Passengers';

  @override
  String passengerSingular(int count) {
    return '$count Passenger';
  }

  @override
  String passengerPlural(int count) {
    return '$count Passengers';
  }

  @override
  String get searchBuses => 'Search Buses';

  @override
  String get popularRoutes => 'Popular Routes';

  @override
  String get popularBuses => 'Popular Buses';

  @override
  String get seeAll => 'See All';

  @override
  String get demoBadge => 'Demo';

  @override
  String fromFare(String amount) {
    return 'From ৳$amount';
  }

  @override
  String seatsAvailable(int count) {
    return '$count Seats Available';
  }

  @override
  String get connectingJourney => 'Connecting\nJourney';

  @override
  String get connectingJourneyDesc => 'Same-operator hub transfer';

  @override
  String get ticketHandover => 'Ticket\nExchange';

  @override
  String get ticketHandoverDesc => '50% back to exchanger';

  @override
  String get navHome => 'Home';

  @override
  String get navSearch => 'Search';

  @override
  String get navMyTickets => 'My Tickets';

  @override
  String get navProfile => 'Profile';

  @override
  String get selectOriginTitle => 'Select Origin';

  @override
  String get selectDestinationTitle => 'Select Destination';

  @override
  String get selectPassengersTitle => 'Select Passengers';

  @override
  String get sameOriginDestinationError =>
      'Origin and destination cannot be the same.';

  @override
  String get pastDateError => 'Please select today or a future date.';

  @override
  String get retry => 'Retry';

  @override
  String get done => 'Done';

  @override
  String get notificationsPlaceholderTitle => 'Notifications';

  @override
  String get searchResultsPlaceholderTitle => 'Search Results';

  @override
  String get myTicketsPlaceholderTitle => 'My Tickets';

  @override
  String get profilePlaceholderTitle => 'Profile';

  @override
  String get connectingJourneyPlaceholderTitle => 'Connecting Journey';

  @override
  String get handoverPlaceholderTitle => 'Ticket Exchange';

  @override
  String get searchTagline => 'Travel Smart\nwith JatraNova';

  @override
  String get invalidPassengersError =>
      'Select at least 1 adult, up to 4 seats, and infants cannot exceed adults.';

  @override
  String get searchSubScreenPendingNotice =>
      'This step will be added in the next screen.';

  @override
  String get selectLocationTitle => 'Select Location';

  @override
  String get searchCityHint => 'Search city...';

  @override
  String get popularCities => 'Popular Cities';

  @override
  String get allCities => 'All Cities';

  @override
  String get noCitiesFound => 'No matching cities found.';

  @override
  String get selectDateTitle => 'Select Date';

  @override
  String get confirm => 'Confirm';

  @override
  String get adultsLabel => 'Adults';

  @override
  String get adultsAgeRange => '(12+ years)';

  @override
  String get childrenLabel => 'Children';

  @override
  String get childrenAgeRange => '(2–12 years, seat required)';

  @override
  String get infantsLabel => 'Infants';

  @override
  String get infantsAgeRange => '(Under 2 years, no separate seat)';

  @override
  String get apply => 'Apply';

  @override
  String seatsRequiredSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seats',
      one: '1 Seat',
    );
    return '$_temp0';
  }

  @override
  String adultsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Adults',
      one: '1 Adult',
    );
    return '$_temp0';
  }

  @override
  String childrenCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Children',
      one: '1 Child',
    );
    return '$_temp0';
  }

  @override
  String infantsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Infants',
      one: '1 Infant',
    );
    return '$_temp0';
  }

  @override
  String get maxSeatsLimitNote =>
      'Maximum 4 seats (Adults + Children) per booking.';

  @override
  String get infantsLimitNote => 'Infants cannot exceed the number of adults.';

  @override
  String get searchResultsTitle => 'Search Results';

  @override
  String busesFoundCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Buses Found',
      one: '1 Bus Found',
    );
    return '$_temp0';
  }

  @override
  String get filterAll => 'All';

  @override
  String get filterDirect => 'Direct';

  @override
  String get filterConnecting => 'Connecting';

  @override
  String seatsCountBadge(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seats',
      one: '1 Seat',
    );
    return '$_temp0';
  }

  @override
  String viaHubWait(String hub, String wait) {
    return 'Via $hub • $wait wait';
  }

  @override
  String totalDurationLabel(String duration) {
    return 'Total $duration';
  }

  @override
  String get noBusesFoundTitle => 'No buses found';

  @override
  String get noBusesFoundSubtitle =>
      'Try changing your route, travel date, or filters.';

  @override
  String get clearFilters => 'Clear Filters';

  @override
  String get filterSortPlaceholderTitle => 'Filter & Sort';

  @override
  String get searchResultsLoadError =>
      'Could not load buses right now. Please try again.';

  @override
  String durationHoursMinutes(String hours, String minutes) {
    return '${hours}h ${minutes}m';
  }

  @override
  String get connectingJourneyBadge => 'Connecting';

  @override
  String get busDetailsPendingNotice =>
      'Seat selection will be available in the next phase.';

  @override
  String get filterAndSortTitle => 'Filter & Sort';

  @override
  String get resetLabel => 'Reset';

  @override
  String get journeyTypeSection => 'Journey Type';

  @override
  String get sortBySection => 'Sort By';

  @override
  String get sortDepartureTime => 'Departure Time';

  @override
  String get sortArrivalTime => 'Arrival Time';

  @override
  String get sortLowestFare => 'Lowest Fare';

  @override
  String get sortHighestFare => 'Highest Fare';

  @override
  String get busTypeSection => 'Bus Type';

  @override
  String get busTypeAc => 'AC';

  @override
  String get busTypeNonAc => 'Non-AC';

  @override
  String get departureTimeSection => 'Departure Time';

  @override
  String get anyTime => 'Any Time';

  @override
  String get timeSlotMorning => 'Morning (5 AM – 12 PM)';

  @override
  String get timeSlotAfternoon => 'Afternoon (12 PM – 5 PM)';

  @override
  String get timeSlotEvening => 'Evening (5 PM – 9 PM)';

  @override
  String get timeSlotNight => 'Night (9 PM – 5 AM)';

  @override
  String get fareRangeSection => 'Fare Range';

  @override
  String get operatorSection => 'Operator';

  @override
  String get allOperators => 'All Operators';

  @override
  String get applyFilters => 'Apply Filters';
}
