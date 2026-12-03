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

  @override
  String get sessionExpiredNotice =>
      'Your previous session is no longer valid. Continuing as guest.';

  @override
  String get emailOrMobileHint => 'Email or Mobile Number';

  @override
  String get identifierRequiredError =>
      'Please enter your email or mobile number.';

  @override
  String get identifierInvalidError =>
      'Please enter a valid email or Bangladesh mobile number.';

  @override
  String get confirmPasswordHint => 'Confirm Password';

  @override
  String get confirmPasswordRequiredError => 'Please confirm your password.';

  @override
  String get passwordMismatchError => 'Passwords do not match.';

  @override
  String get rememberMeLabel => 'Remember Me';

  @override
  String get invalidCredentialsError =>
      'Invalid email/mobile number or password.';

  @override
  String get emailAlreadyExistsError =>
      'An account with this email already exists.';

  @override
  String get mobileAlreadyExistsError =>
      'An account with this mobile number already exists.';

  @override
  String get accountAlreadyExistsError =>
      'An account with these details already exists.';

  @override
  String get registrationSuccessMessage => 'Account created successfully.';

  @override
  String get logout => 'Logout';

  @override
  String get guestUserLabel => 'Guest User';

  @override
  String get guestProfileSubtitle =>
      'Log in to unlock personal details, saved passengers, ticket exchange, and notifications.';

  @override
  String get appPreferencesTitle => 'App Preferences';

  @override
  String get appearanceTitle => 'Appearance';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeSystem => 'System';

  @override
  String get languageTitle => 'Language';

  @override
  String get accountOnlyFeaturesTitle => 'Account Features';

  @override
  String get loginRequiredBadge => 'Login Required';

  @override
  String get personalInformationTitle => 'Personal Information';

  @override
  String get savedPassengersTitle => 'Saved Passengers';

  @override
  String get accountNotificationsTitle => 'Account Notifications';

  @override
  String get accountManagementTitle => 'Account Management';

  @override
  String get guestTicketLookupTitle => 'Find Your Ticket';

  @override
  String get guestTicketLookupSubtitle =>
      'Enter your Ticket Number and the Mobile Number used for that ticket.';

  @override
  String get ticketNumberLabel => 'Ticket Number';

  @override
  String get ticketNumberHint => 'e.g. JTN-2026-0001';

  @override
  String get ticketNumberRequiredError => 'Please enter your Ticket Number.';

  @override
  String get lookupTicketButton => 'Find Ticket';

  @override
  String get lookupTicketLoading => 'Looking up your ticket...';

  @override
  String get clearLookupButton => 'Clear';

  @override
  String get ticketNotFoundError =>
      'Ticket not found. Please check your Ticket Number and Mobile Number.';

  @override
  String get ticketRevokedExchangedNotice =>
      'This ticket was exchanged and is no longer valid.';

  @override
  String get ticketSummaryTitle => 'Ticket Summary';

  @override
  String get bookingNumberLabel => 'Booking Reference';

  @override
  String get journeyTypeLabel => 'Journey Type';

  @override
  String get ticketStatusLabel => 'Ticket Status';

  @override
  String get passengerNameLabel => 'Passenger';

  @override
  String get ticketPriceLabel => 'Original Fare';

  @override
  String get issuedAtLabel => 'Issued On';

  @override
  String journeyLegLabel(int order) {
    return 'Leg $order';
  }

  @override
  String get seatLabel => 'Seat';

  @override
  String get boardingPointLabel => 'Boarding Point';

  @override
  String get dropOffPointLabel => 'Drop-off Point';

  @override
  String get departureLabel => 'Departure';

  @override
  String get arrivalLabel => 'Arrival';

  @override
  String get transferPointLabel => 'Transfer Hub';

  @override
  String get ticketStatusIssued => 'Issued';

  @override
  String get ticketStatusUsed => 'Used';

  @override
  String get ticketStatusPartiallyUsed => 'Partially Used';

  @override
  String get ticketStatusExpired => 'Expired';

  @override
  String get ticketStatusCancelled => 'Cancelled';

  @override
  String get ticketStatusInvalidated => 'Invalidated';

  @override
  String get ticketStatusRevokedExchanged => 'Exchanged';

  @override
  String get legStatusPending => 'Pending';

  @override
  String get legStatusBoarded => 'Boarded';

  @override
  String get legStatusMissed => 'Missed';

  @override
  String get legStatusCancelled => 'Cancelled';

  @override
  String get legStatusInvalidated => 'Invalidated';

  @override
  String get authenticatedMyTicketsTitle => 'Your Tickets';

  @override
  String get authenticatedMyTicketsSubtitle =>
      'Your signed-in ticket history will appear here once booking history is connected in a future phase.';

  @override
  String get cancel => 'Cancel';

  @override
  String get loginRequiredDialogMessage =>
      'Please log in or create an account to access this feature.';

  @override
  String get emptyStateTitle => 'Nothing here yet';

  @override
  String get errorDatabase =>
      'A local storage error occurred. Please try again.';

  @override
  String get errorNotFound => 'The requested item could not be found.';

  @override
  String get errorValidation => 'Please check your input and try again.';

  @override
  String get errorConflict =>
      'This action conflicts with existing data. Please refresh and try again.';

  @override
  String get errorHoldExpired =>
      'Your seat hold has expired. Please select your seats again.';

  @override
  String get errorNotEligible =>
      'This item is not eligible for the requested action.';

  @override
  String get errorUnauthorized => 'Please log in to continue.';

  @override
  String get guestBadge => 'Guest';

  @override
  String get guestHeroExploreSubtitle =>
      'Explore JatraNova for a better journey';

  @override
  String get accountAccessTitle => 'Account Access';

  @override
  String get accountAccessSubtitle => 'Sign in to unlock more features';

  @override
  String get appPreferencesSubtitle => 'Customize your app experience';

  @override
  String get supportAndInfoTitle => 'Support & Information';

  @override
  String get supportAndInfoSubtitle => 'Get help and learn more';

  @override
  String get demoAccountBadge => 'Demo Account';

  @override
  String get editProfileTitle => 'Edit Profile';

  @override
  String get editProfileSubtitle => 'Update your name, phone, and avatar';

  @override
  String get personalInformationSubtitle => 'View your passenger details';

  @override
  String get savedPassengersSubtitle => 'Manage friends & family profiles';

  @override
  String get myBookingsTitle => 'My Bookings';

  @override
  String get myBookingsSubtitle => 'Review your booking history';

  @override
  String get notificationPreferencesTitle => 'Notification Preferences';

  @override
  String get notificationPreferencesSubtitle => 'Manage local demo alerts';

  @override
  String get accountManagementSubtitle => 'Manage account and session options';

  @override
  String get helpAndSupportTitle => 'Help & Support';

  @override
  String get aboutJatraNovaTitle => 'About JatraNova';

  @override
  String get privacyPolicyTitle => 'Privacy Policy';

  @override
  String get logoutConfirmTitle => 'Are you sure you want to logout?';

  @override
  String get logoutConfirmDescription =>
      'You will need to log in again to access your account. Your theme and language preferences will be kept.';

  @override
  String get selectThemeTitle => 'Choose Theme';

  @override
  String get selectLanguageTitle => 'Select Language';

  @override
  String get englishSubtitle => 'English Language';

  @override
  String get banglaSubtitle => 'Bangla Language';

  @override
  String get comingSoonBadge => 'Soon';

  @override
  String get chooseAvatarLabel => 'Choose Avatar';

  @override
  String get avatarInitialsLabel => 'Initials';

  @override
  String get avatarPresetTravelerLabel => 'Traveler';

  @override
  String get avatarPresetCommuterLabel => 'Commuter';

  @override
  String get avatarPresetExplorerLabel => 'Explorer';

  @override
  String get avatarPresetClassicLabel => 'Classic';

  @override
  String get emailOptionalLabel => 'Email Address (Optional)';

  @override
  String get mobileNumberReadOnlyHint =>
      'Mobile number cannot be changed here.';

  @override
  String get saveChangesLabel => 'Save Changes';

  @override
  String get fullNameTooShortError =>
      'Full name must be at least 2 characters.';

  @override
  String get fullNameTooLongError => 'Full name cannot exceed 80 characters.';

  @override
  String get profileUpdateSuccessMessage => 'Profile updated successfully.';

  @override
  String get profileUpdateFailedError =>
      'Could not update profile. Please try again.';

  @override
  String get notProvidedLabel => 'Not provided';

  @override
  String get accountTypeLabel => 'Account Type';

  @override
  String get addPassengerTitle => 'Add Passenger';

  @override
  String get editPassengerTitle => 'Edit Passenger';

  @override
  String get deletePassengerTitle => 'Delete Passenger';

  @override
  String get editActionLabel => 'Edit';

  @override
  String get deleteActionLabel => 'Delete';

  @override
  String get savePassengerLabel => 'Save Passenger';

  @override
  String get updatePassengerLabel => 'Update Passenger';

  @override
  String get displayNameOptionalLabel => 'Display Name (Optional)';

  @override
  String get displayNameHint => 'e.g. Rahim Bhai (defaults to Full Name)';

  @override
  String get displayNameTooLongError =>
      'Display name cannot exceed 80 characters.';

  @override
  String get mobileNumberLabel => 'Mobile Number';

  @override
  String get mobileBdHint => '01XXXXXXXXX';

  @override
  String get relationshipOptionalLabel => 'Relationship (Optional)';

  @override
  String get relationshipParentLabel => 'Parent';

  @override
  String get relationshipSpouseLabel => 'Spouse';

  @override
  String get relationshipFriendLabel => 'Friend';

  @override
  String get relationshipChildLabel => 'Child';

  @override
  String get relationshipSiblingLabel => 'Sibling';

  @override
  String get relationshipOtherLabel => 'Other';

  @override
  String get relationshipInvalidError =>
      'Please select a valid relationship option.';

  @override
  String get savedPassengersEmptyTitle => 'No saved passengers yet';

  @override
  String get savedPassengersEmptySubtitle =>
      'Save friends or family passenger profiles here for faster multi-seat booking.';

  @override
  String get savedPassengerAddedMessage =>
      'Saved passenger added successfully.';

  @override
  String get savedPassengerUpdatedMessage =>
      'Saved passenger updated successfully.';

  @override
  String get savedPassengerDeletedMessage =>
      'Saved passenger removed successfully.';

  @override
  String get savedPassengerDuplicateMobileError =>
      'A saved passenger with this mobile number already exists.';

  @override
  String get savedPassengerOwnMobileError =>
      'You cannot save your own account mobile number as a Friend or Family passenger.';

  @override
  String get savedPassengerNotFoundError =>
      'This saved passenger could not be found.';

  @override
  String deletePassengerConfirmTitle(String name) {
    return 'Delete $name?';
  }

  @override
  String deletePassengerConfirmDescription(String name) {
    return 'This removes $name from your Saved Passengers list. Previously created bookings and tickets keep their original passenger details.';
  }

  @override
  String seatsWithInfantsSummary(String seatsLabel, String infantsLabel) {
    return '$seatsLabel • $infantsLabel';
  }

  @override
  String get busDetailsTitle => 'Bus Details';

  @override
  String get connectionDetailsTitle => 'Connection Details';

  @override
  String get selectSeatsButton => 'Select Seats';

  @override
  String get operatorVerifiedBadge => 'Verified';

  @override
  String get journeyDurationLabel => 'Journey Duration';

  @override
  String get farePerSeatLabel => 'Fare per Seat';

  @override
  String get facilitiesTitle => 'Facilities';

  @override
  String get facilityAc => 'AC';

  @override
  String get facilityWifi => 'Wi-Fi';

  @override
  String get facilityChargingPoint => 'Charging Point';

  @override
  String get facilityWater => 'Drinking Water';

  @override
  String get facilityRecliningSeat => 'Reclining Seat';

  @override
  String get noFacilitiesListed => 'No facilities listed in demo data.';

  @override
  String get cancellationPolicyTitle => 'Cancellation Policy (Demo)';

  @override
  String get cancellationTier24h => '24+ hours before departure';

  @override
  String get cancellationTier6h => '6–24 hours before departure';

  @override
  String get cancellationTierUnder6h => 'Under 6 hours before departure';

  @override
  String refundPercentageLabel(int percent) {
    return '$percent% Demo Refund';
  }

  @override
  String get ticketExchangePolicyTitle => 'Ticket Exchange Policy';

  @override
  String exchangeEligibleNotice(int minutes) {
    return 'Eligible up to $minutes minutes before departure (direct tickets only). Split on Original Price: 30% Operator, 50% Exchanger, 20% JatraNova.';
  }

  @override
  String get exchangeNotSupportedNotice =>
      'This operator does not allow Ticket Exchange.';

  @override
  String get connectingNonExchangeableNotice =>
      'Connecting Journey tickets cannot be exchanged in this demo.';

  @override
  String legLabel(int order) {
    return 'Leg $order';
  }

  @override
  String get transferPointTitle => 'Transfer Hub & Rules';

  @override
  String transferHubLabel(String hub) {
    return 'Transfer Hub: $hub';
  }

  @override
  String layoverWaitLabel(String duration, int min, int max) {
    return 'Waiting time: $duration (allowed $min–$max min)';
  }

  @override
  String sameOperatorNotice(String operator) {
    return 'Both legs are operated by $operator. Separate seats are selected per leg under one Master Booking.';
  }

  @override
  String get totalCombinedFareLabel => 'Combined Fare (per passenger)';

  @override
  String get demoScheduleDisclaimer =>
      'Demo schedule & fares stored locally for demonstration.';

  @override
  String get seatSelectionTitle => 'Seat Selection';

  @override
  String selectSeatsPrompt(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Select $count Seats',
      one: 'Select 1 Seat',
    );
    return '$_temp0';
  }

  @override
  String get selectedSeatsLabel => 'Selected Seats';

  @override
  String get noSeatsSelectedYet => 'None selected yet';

  @override
  String get legendAvailable => 'Available';

  @override
  String get legendSelected => 'Selected';

  @override
  String get legendBooked => 'Booked';

  @override
  String get legendBlocked => 'Blocked';

  @override
  String get legendHeldByOther => 'Held';

  @override
  String get legendHeldBySelf => 'Your Hold';

  @override
  String get layoutDeckMain => 'Main Deck';

  @override
  String get layoutDeckLower => 'Lower Deck';

  @override
  String get layoutDeckUpper => 'Upper Deck';

  @override
  String get layoutDriverLabel => 'Driver';

  @override
  String get layoutDoorLabel => 'Door';

  @override
  String get layoutStairsLabel => 'Stairs';

  @override
  String get layoutToiletLabel => 'WC';

  @override
  String get layoutAisleLabel => 'Aisle';

  @override
  String holdTimerActiveLabel(String time) {
    return '5-min seat hold active: $time remaining';
  }

  @override
  String get confirmSeatsHoldButton => 'Confirm Seats & Hold';

  @override
  String get releaseHoldButton => 'Release Hold';

  @override
  String get refreshSeatsTooltip => 'Refresh seat availability';

  @override
  String get holdAcquiredPassengerPendingNotice =>
      'Seat hold secured for 5 minutes. Passenger Information & Demo Checkout will be available in the next phase.';

  @override
  String seatSelectionCountExceededError(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'You can select at most $count seats.',
      one: 'You can select at most 1 seat.',
    );
    return '$_temp0';
  }

  @override
  String get seatSelectionIncompleteError =>
      'Please select all required seats before continuing.';

  @override
  String get seatSelectionConflictError =>
      'One or more selected seats are no longer available. Availability has been refreshed.';

  @override
  String get seatHoldReleasedMessage =>
      'Your active seat hold has been released.';

  @override
  String get totalFareLabel => 'Total Fare';

  @override
  String get acSleeperLabel => 'AC Sleeper';

  @override
  String get acBusinessLabel => 'AC Business';
}
