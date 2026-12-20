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
  String get connectingJourney => 'Transit\nJourney';

  @override
  String get connectingJourneyDesc => 'Same-operator transfer point';

  @override
  String get ticketHandover => 'Ticket\nFlex';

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
  String get connectingJourneyPlaceholderTitle => 'Transit Journey';

  @override
  String get handoverPlaceholderTitle => 'Ticket Flex';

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
  String get filterConnecting => 'Transit';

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
  String get noDirectBusesTitle => 'No Direct Buses Available';

  @override
  String get noDirectBusesSubtitle =>
      'There are no direct buses available for this route. You can check whether a Transit Journey is available instead.';

  @override
  String get findTransitJourneyCta => 'Find Transit Journey';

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
  String get connectingJourneyBadge => 'Transit';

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
      'Log in to unlock personal details, saved passengers, Ticket Flex, and notifications.';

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
  String get transferPointLabel => 'Transfer Point';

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
  String get connectionDetailsTitle => 'Transit Details';

  @override
  String get selectSeatsButton => 'Select Seats';

  @override
  String get operatorVerifiedBadge => 'Verified';

  @override
  String get journeyDurationLabel => 'Journey Duration';

  @override
  String get farePerSeatLabel => 'Fare per Seat';

  @override
  String farePerSeatWithCapacity(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seats',
      one: '1 Seat',
    );
    return 'Fare per Seat ($_temp0)';
  }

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
  String get ticketExchangePolicyTitle => 'Ticket Flex Policy';

  @override
  String exchangeEligibleNotice(int minutes) {
    return 'Eligible for Ticket Flex up to $minutes minutes before departure (direct tickets only). Split on Original Price: 30% Operator, 50% Exchanger, 20% JatraNova.';
  }

  @override
  String get exchangeNotSupportedNotice =>
      'This operator does not allow Ticket Flex.';

  @override
  String get connectingNonExchangeableNotice =>
      'Transit Journey tickets cannot use Ticket Flex in this demo.';

  @override
  String legLabel(int order) {
    return 'Leg $order';
  }

  @override
  String get transferPointTitle => 'Transfer Point & Rules';

  @override
  String transferHubLabel(String hub) {
    return 'Transfer Point: $hub';
  }

  @override
  String layoverWaitLabel(String duration, int min, int max) {
    return 'Transit waiting time: $duration (allowed $min–$max min)';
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

  @override
  String get passengerDetailsTitle => 'Passenger Details';

  @override
  String get passengerSlotPrimaryLabel => 'Passenger 1 (Account Holder)';

  @override
  String passengerSlotNumberLabel(int index) {
    return 'Passenger $index';
  }

  @override
  String assignedSeatLabel(String seat) {
    return 'Seat $seat';
  }

  @override
  String connectingLegSeatsLabel(String leg1Seat, String leg2Seat) {
    return 'Leg 1: $leg1Seat • Leg 2: $leg2Seat';
  }

  @override
  String get accountHolderReadOnlyHelper =>
      'Prefilled from your profile (read-only). Update in Edit Profile before booking if needed.';

  @override
  String get selectSavedPassengerLabel => 'Select Saved Passenger';

  @override
  String get changeSavedPassengerLabel => 'Change Saved Passenger';

  @override
  String get duplicateSavedPassengerError =>
      'Each seat must be assigned to a different saved passenger.';

  @override
  String get passengerInfoRequiredError =>
      'Please complete all required passenger details before continuing.';

  @override
  String get savedPassengerSelectionRequiredError =>
      'Please select a saved passenger for each additional seat.';

  @override
  String get authenticatedPassengerMismatchError =>
      'Passenger 1 details must match your signed-in account profile.';

  @override
  String get guestSavedPassengerNotAllowedError =>
      'Guest bookings must use manual passenger details instead of saved profiles.';

  @override
  String get seatHoldExpiredTitle => 'Seat Hold Expired';

  @override
  String get selectSeatsAgainButton => 'Select Seats Again';

  @override
  String get passengerTypeLabel => 'Passenger Type';

  @override
  String get adultTypeLabel => 'Adult';

  @override
  String get childTypeLabel => 'Child';

  @override
  String infantsNoSeatBadge(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Infants (No seat required)',
      one: '1 Infant (No seat required)',
    );
    return '$_temp0';
  }

  @override
  String get clearSelectionLabel => 'Clear';

  @override
  String get savedPassengerInUseLabel => 'Already assigned';

  @override
  String get savedPassengerSnapshotNote =>
      'Saved snapshot preserved from your booking draft.';

  @override
  String get seatHoldActiveContinueNotice =>
      'Your 5-minute seat hold is active. Continue to Passenger Details or release your hold.';

  @override
  String get continueToPassengerDetailsButton =>
      'Continue to Passenger Details';

  @override
  String get passengerInfoDraftRestoredNotice =>
      'Your previously entered passenger details were restored.';

  @override
  String get passengerInfoValidatedNotice =>
      'Passenger details verified. Booking Review will be available in the next step.';

  @override
  String get unownedSavedPassengerError =>
      'This saved passenger does not belong to your signed-in account.';

  @override
  String get guestPassengerHelper =>
      'Enter passenger details manually for this seat.';

  @override
  String get selectPassengerRequiredPrompt =>
      'Choose a saved passenger from your profile for this seat.';

  @override
  String get bookingReviewTitle => 'Booking Review';

  @override
  String get fareBreakdownTitle => 'Fare Breakdown';

  @override
  String get baseFareLabel => 'Base Fare';

  @override
  String legFareLabel(int order) {
    return 'Leg $order Fare';
  }

  @override
  String seatFareMultiplier(String seatsLabel, String unitFare) {
    return '$seatsLabel × $unitFare';
  }

  @override
  String get totalPayableLabel => 'Total';

  @override
  String get proceedToPaymentButton => 'Proceed to Payment';

  @override
  String seatsWithListSummary(String seatsLabel, String seatList) {
    return '$seatsLabel ($seatList)';
  }

  @override
  String get directJourneyBadge => 'Direct Journey';

  @override
  String get bookingReviewConnectingNotice =>
      'One Master Booking covers both Transit legs under the same operator with separate seats per leg.';

  @override
  String get bookingReviewPaymentPendingNotice =>
      'Booking reviewed. Demo Payment will be available in the next step.';

  @override
  String get bookingReviewMissingTripDataError =>
      'Required trip or seat details could not be loaded. Please try again.';

  @override
  String get bookingReviewInvalidDraftError =>
      'Booking review data is incomplete or out of sync. Please select your seats again.';

  @override
  String get demoPaymentTitle => 'Demo Payment';

  @override
  String get demoPaymentBannerNotice =>
      'This is a demo payment. No real money will be charged.';

  @override
  String get paymentMethodTitle => 'Payment Method';

  @override
  String get paymentMethodMobileBanking => 'Mobile Banking (Demo)';

  @override
  String get paymentMethodMobileBankingSubtitle =>
      'Simulated local mobile wallet payment';

  @override
  String get paymentMethodCard => 'Debit / Credit Card (Demo)';

  @override
  String get paymentMethodCardSubtitle =>
      'Simulated card checkout without credentials';

  @override
  String get paymentMethodCashDemo => 'Demo Cash';

  @override
  String get paymentMethodCashDemoSubtitle =>
      'Simulated counter/cash payment confirmation';

  @override
  String get demoOutcomeSelectorTitle => 'Demo Simulation Outcome';

  @override
  String get demoOutcomeSuccess => 'Success';

  @override
  String get demoOutcomeFailed => 'Failed';

  @override
  String get demoOutcomeCancelled => 'Cancelled';

  @override
  String get paymentSummaryTitle => 'Payment Summary';

  @override
  String get totalAmountLabel => 'Total Amount';

  @override
  String get confirmDemoPaymentButton => 'Confirm Demo Payment';

  @override
  String get cancelPaymentButton => 'Cancel Payment';

  @override
  String get paymentProcessingTitle => 'Processing';

  @override
  String get processingYourPaymentTitle => 'Processing Your Payment...';

  @override
  String get processingYourPaymentSubtitle =>
      'Please wait while we confirm your booking locally.';

  @override
  String get processingStepValidatingPayment => 'Validating Demo Payment';

  @override
  String get processingStepCreatingBooking => 'Creating Booking';

  @override
  String get processingStepIssuingTickets => 'Issuing Tickets & Confirmation';

  @override
  String get paymentSuccessfulTitle => 'Payment Successful!';

  @override
  String get paymentSuccessfulSubtitle =>
      'Your booking has been confirmed successfully.';

  @override
  String get bookingIdLabel => 'Booking ID';

  @override
  String get journeyDetailsTitle => 'Journey Details';

  @override
  String get issuedTicketNumbersTitle => 'Issued Ticket Numbers';

  @override
  String get guestLookupHintNotice =>
      'Save your Ticket Number and Mobile Number to find your ticket anytime in My Tickets.';

  @override
  String get eTicketViewerPendingNotice =>
      'Your tickets and encrypted QR tokens are saved. Full E-Ticket QR & PDF viewer will be available in the next step.';

  @override
  String get goToMyTicketsButton => 'Go to My Tickets';

  @override
  String get backToHomeButton => 'Back to Home';

  @override
  String get bookingFailedTitle => 'Booking Failed';

  @override
  String get paymentFailedTitle => 'Payment Failed!';

  @override
  String get paymentCancelledTitle => 'Payment Cancelled';

  @override
  String get paymentFailedSubtitle =>
      'Your demo payment did not succeed. Please try again.';

  @override
  String get paymentCancelledSubtitle =>
      'You cancelled the demo payment. No booking or ticket was confirmed.';

  @override
  String get paymentFailedDetailBanner =>
      'Error: Simulated payment failure. Your seat hold remains unchanged if still within the 5-minute window.';

  @override
  String get paymentCancelledDetailBanner =>
      'Cancelled: No charges were made and no tickets were issued.';

  @override
  String get paymentAmountMismatchError =>
      'Payable amount changed. Please review your booking again.';

  @override
  String get paymentIdempotencyConflictError =>
      'This payment request conflicts with an earlier payment attempt.';

  @override
  String get tryAgainButton => 'Try Again';

  @override
  String get goToHomeButton => 'Go to Home';

  @override
  String get demoPaymentInvalidArgsError =>
      'Payment session data is incomplete. Please return to Seat Selection.';

  @override
  String get bookingNotificationConfirmedTitle => 'Booking Confirmed';

  @override
  String bookingNotificationConfirmedBody(Object bookingNumber, num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tickets',
      one: '1 ticket',
    );
    return 'Your demo booking $bookingNumber is confirmed with $_temp0.';
  }

  @override
  String get eTicketTitle => 'E-Ticket';

  @override
  String get viewETicketButton => 'View E-Ticket';

  @override
  String get showQrToBusStaffNotice =>
      'Show this QR code to the bus staff during boarding.';

  @override
  String get haveASafeJourneyBanner => 'Have a Safe Journey with JatraNova!';

  @override
  String get downloadTicketButton => 'Download Ticket';

  @override
  String get downloadPdfButton => 'Download PDF';

  @override
  String get shareTicketTooltip => 'Share Ticket PDF';

  @override
  String get qrCodeSemanticLabel =>
      'Boarding QR code for this ticket. Show to bus staff for verification.';

  @override
  String get qrUnavailableTitle => 'QR Code Unavailable';

  @override
  String get qrRevokedOrMissingMessage =>
      'This ticket no longer has an active QR code and cannot be used for boarding.';

  @override
  String get qrDecryptFailedMessage =>
      'Unable to decrypt this ticket\'s local QR code on this device. No replacement token was generated.';

  @override
  String get qrNotEligibleStatusMessage =>
      'An active boarding QR code is only shown for confirmed, valid issued tickets.';

  @override
  String get ticketAccessDeniedError =>
      'You do not have permission to view this ticket.';

  @override
  String get ticketNotFoundTitle => 'Ticket Not Found';

  @override
  String get ticketNotFoundSubtitle =>
      'We could not find a matching ticket record on this device.';

  @override
  String pdfExportSuccessNotice(String filePath) {
    return 'E-Ticket PDF saved locally: $filePath';
  }

  @override
  String get pdfExportFailedError =>
      'Could not export E-Ticket PDF locally. Please try again.';

  @override
  String pdfShareUnavailableNotice(String filePath) {
    return 'E-Ticket PDF saved to $filePath. OS share sheet is unavailable without share_plus.';
  }

  @override
  String get bookingCopiedNotice => 'Booking ID copied to clipboard';

  @override
  String get copyBookingIdTooltip => 'Copy Booking ID';

  @override
  String get demoTicketNotice => 'Demo E-Ticket (Local Offline Data)';

  @override
  String get eTicketPerPassengerNote =>
      '1 Master E-Ticket per seat-occupying passenger';

  @override
  String get pdfAsciiFallbackNote =>
      'Note: Exported PDF uses English ASCII text where Bangla font embedding is unavailable.';

  @override
  String get myTicketsFilterUpcoming => 'Upcoming';

  @override
  String get myTicketsFilterCompleted => 'Completed';

  @override
  String get myTicketsFilterHistory => 'History';

  @override
  String get myTicketsViewTicketButton => 'View Ticket';

  @override
  String get myTicketsEmptyAllTitle => 'No Tickets Found';

  @override
  String get myTicketsEmptyAllSubtitle =>
      'You haven\'t booked any tickets yet.';

  @override
  String get myTicketsEmptyUpcomingTitle => 'No Upcoming Tickets';

  @override
  String get myTicketsEmptyUpcomingSubtitle =>
      'Your upcoming bus journeys will appear here.';

  @override
  String get myTicketsEmptyCompletedTitle => 'No Completed Tickets';

  @override
  String get myTicketsEmptyCompletedSubtitle =>
      'Your completed bus journeys will appear here.';

  @override
  String get myTicketsEmptyHistoryTitle => 'No Ticket History';

  @override
  String get myTicketsEmptyHistorySubtitle =>
      'Completed, cancelled, expired, or Ticket Flex tickets will appear here.';

  @override
  String get myTicketsRefreshTooltip => 'Refresh tickets';

  @override
  String get myTicketsRefreshButton => 'Refresh';

  @override
  String myTicketsSeatsValue(String seats) {
    return 'Seats: $seats';
  }

  @override
  String myTicketsTransferHubNote(String hub, int minutes) {
    return 'Transfer at $hub ($minutes min)';
  }

  @override
  String myTicketsTransferHubOnlyNote(String hub) {
    return 'Transfer at $hub';
  }

  @override
  String get myTicketsTicketFlexRevokedStatus => 'Revoked (Ticket Flex)';

  @override
  String get myTicketsActiveQrAvailableLabel => 'QR Ready';

  @override
  String get myTicketsNoActiveQrLabel => 'QR Inactive';

  @override
  String get myTicketsDemoDataNote => 'Demo tickets stored locally on device';

  @override
  String myTicketsFilterTabSemantic(String filter) {
    return '$filter tickets filter';
  }

  @override
  String get ticketDetailsTitle => 'Ticket Details';

  @override
  String get copyTicketNumberTooltip => 'Copy Ticket Number';

  @override
  String get ticketNumberCopiedNotice => 'Ticket number copied to clipboard';

  @override
  String get ticketDetailsOperatorCoachTitle => 'Bus & Operator';

  @override
  String get ticketDetailsPassengerInfoTitle => 'Passenger Information';

  @override
  String get ticketDetailsEmailLabel => 'Email';

  @override
  String get ticketDetailsBookingStatusLabel => 'Booking Status';

  @override
  String get ticketDetailsPaymentStatusLabel => 'Payment Status';

  @override
  String get ticketDetailsPaymentAttemptLabel => 'Demo Payment Attempt';

  @override
  String get ticketDetailsPaidAtLabel => 'Paid At';

  @override
  String get ticketDetailsBookedAtLabel => 'Booked At';

  @override
  String get ticketDetailsBookingTotalLabel => 'Booking Total';

  @override
  String get ticketDetailsRefundInfoTitle => 'Refund Summary';

  @override
  String ticketDetailsRefundAmountLabel(int percent) {
    return 'Refund Amount ($percent%)';
  }

  @override
  String get ticketDetailsRefundStatusLabel => 'Refund Status';

  @override
  String get ticketDetailsCancelledAtLabel => 'Cancelled At';

  @override
  String get ticketDetailsCancelReasonLabel => 'Reason';

  @override
  String get ticketDetailsTicketFlexStatusLabel => 'Ticket Flex';

  @override
  String get ticketDetailsFlexNone => 'Not requested';

  @override
  String get ticketDetailsFlexPending => 'Ticket Flex Pending';

  @override
  String get ticketDetailsFlexApproved => 'Ticket Flex Approved';

  @override
  String get ticketDetailsFlexRejected => 'Ticket Flex Rejected';

  @override
  String get ticketDetailsFlexCancelled => 'Ticket Flex Cancelled';

  @override
  String get ticketDetailsFlexDeclined => 'Ticket Flex Declined';

  @override
  String get ticketDetailsFlexCompleted => 'Ticket Flex Completed';

  @override
  String get ticketDetailsBookingStatusConfirmed => 'Confirmed';

  @override
  String get ticketDetailsBookingStatusPartiallyCancelled =>
      'Partially Cancelled';

  @override
  String get ticketDetailsBookingStatusCancelled => 'Cancelled';

  @override
  String get ticketDetailsBookingStatusPendingPayment => 'Pending Payment';

  @override
  String get ticketDetailsBookingStatusPaymentFailed => 'Payment Failed';

  @override
  String get ticketDetailsBookingStatusPaymentCancelled => 'Payment Cancelled';

  @override
  String get ticketDetailsPaymentStatusPending => 'Pending';

  @override
  String get ticketDetailsPaymentStatusPaid => 'Paid (Demo)';

  @override
  String get ticketDetailsPaymentStatusPartiallyRefundedDemo =>
      'Partially Refunded (Demo)';

  @override
  String get ticketDetailsPaymentStatusRefundedDemo => 'Refunded (Demo)';

  @override
  String get ticketDetailsAttemptStatusPending => 'Pending';

  @override
  String get ticketDetailsAttemptStatusSuccess => 'Success (Demo)';

  @override
  String get ticketDetailsAttemptStatusFailed => 'Failed';

  @override
  String get ticketDetailsAttemptStatusCancelled => 'Cancelled';

  @override
  String get ticketDetailsRefundStatusPendingDemo => 'Refund Pending (Demo)';

  @override
  String get ticketDetailsRefundStatusCompletedDemo =>
      'Refund Completed (Demo)';

  @override
  String get ticketDetailsRefundStatusNone => 'No Refund Applicable';

  @override
  String get ticketDetailsRevokedNeutralTitle => 'Ticket No Longer Active';

  @override
  String get ticketDetailsRevokedNeutralMessage =>
      'This ticket is no longer active under Ticket Flex. Private handover details and QR access are unavailable.';

  @override
  String get ticketDetailsSignInRequiredSubtitle =>
      'Sign in to view your saved ticket details, or look up a guest ticket from My Tickets.';

  @override
  String ticketDetailsConnectingLegSeat(int order, String seat) {
    return 'Leg $order: $seat';
  }

  @override
  String ticketDetailsTransferSummary(String hub) {
    return 'Transfer Point: $hub';
  }

  @override
  String get ticketDetailsViewDetailsButton => 'View Details';

  @override
  String get ticketDetailsQrUnavailableHint =>
      'Boarding QR code is inactive for this ticket status.';

  @override
  String get ticketDetailsShareSemantic => 'Export and share ticket PDF';

  @override
  String get bookingHistoryTitle => 'Booking History';

  @override
  String get bookingHistoryFilterAll => 'All';

  @override
  String get bookingHistoryFilterTicketFlex => 'Ticket Flex';

  @override
  String bookingHistoryFilterSemantic(String filter) {
    return '$filter booking history filter';
  }

  @override
  String get bookingHistoryOtherStatus => 'Past Record';

  @override
  String get bookingHistoryNoEligibleTicketTitle =>
      'Ticket Details Unavailable';

  @override
  String get bookingHistoryNoEligibleTicketMessage =>
      'This booking does not have an issued ticket to view (for example, an incomplete demo payment attempt).';

  @override
  String get bookingHistoryEmptyAllTitle => 'No Bookings Yet';

  @override
  String get bookingHistoryEmptyAllSubtitle =>
      'Your past and upcoming bus bookings will appear here.';

  @override
  String get bookingHistoryEmptyCancelledTitle => 'No Cancelled Bookings';

  @override
  String get bookingHistoryEmptyCancelledSubtitle =>
      'Cancelled bookings and refund summaries will appear here.';

  @override
  String get bookingHistoryEmptyTicketFlexTitle => 'No Ticket Flex Activity';

  @override
  String get bookingHistoryEmptyTicketFlexSubtitle =>
      'Bookings with Ticket Flex requests or transfers will appear here.';

  @override
  String get bookingHistorySignInSubtitle =>
      'Sign in to view your authenticated booking history.';

  @override
  String get bookingHistoryDemoDataNote =>
      'Demo booking history stored locally on device';

  @override
  String get bookingHistoryRefreshTooltip => 'Refresh booking history';

  @override
  String get bookingHistoryCloseButton => 'OK';

  @override
  String get ticketDetailsCancelTicketButton => 'Cancel Ticket';

  @override
  String get ticketDetailsViewRefundStatusButton => 'View Refund Status';

  @override
  String get cancelTicketTitle => 'Cancel Ticket';

  @override
  String get cancelTicketHeading => 'Are you sure to cancel this ticket?';

  @override
  String get cancelTicketSubtitle =>
      'Refund eligibility is calculated from your Leg 1 departure cutoff using the operator\'s demo policy.';

  @override
  String get cancelTicketRefundAmountTitle => 'Estimated Demo Refund';

  @override
  String cancelTicketRefundPercentOfFare(int percent) {
    return '$percent% of original ticket fare';
  }

  @override
  String get cancelTicketZeroRefundTitle => '0% Refund Tier';

  @override
  String get cancelTicketZeroRefundNotice =>
      'Departure is under 6 hours away. Cancelling now records no refund applicable (৳ 0) in demo data.';

  @override
  String get cancelTicketReasonLabel => 'Reason (Optional)';

  @override
  String cancelTicketReasonHint(int max) {
    return 'Share why you are cancelling (up to $max characters)';
  }

  @override
  String get cancelTicketConfirmButton => 'Confirm Cancel';

  @override
  String get cancelTicketGoBackButton => 'Go Back';

  @override
  String get cancelTicketConnectingNotice =>
      'This is a Transit Journey ticket. Cancelling will cancel both legs of this passenger\'s Master E-Ticket together while other passengers remain unaffected.';

  @override
  String get cancelTicketCutoffLabel => 'Leg 1 Departure Cutoff';

  @override
  String get cancelTicketOriginalFareLabel => 'Original Ticket Fare';

  @override
  String get cancelTicketDemoDisclaimer =>
      'Demo only: Refund amounts and statuses are stored locally on this device. No real bank or payment gateway refund is processed.';

  @override
  String get cancelTicketDialogTitle => 'Cancel Ticket?';

  @override
  String get cancelTicketDialogMessage =>
      'This permanently cancels this passenger ticket, revokes its boarding QR code, and cannot be undone.';

  @override
  String cancelTicketDialogRefundNote(String amount, int percent) {
    return 'Demo refund to be recorded: $amount ($percent%)';
  }

  @override
  String get cancelTicketDialogConfirmAction => 'Yes, Cancel Ticket';

  @override
  String get cancelTicketDialogKeepAction => 'No, Keep Ticket';

  @override
  String get cancelTicketSuccessNotice =>
      'Ticket cancelled. Demo refund status has been recorded.';

  @override
  String get cancelTicketSignInSubtitle =>
      'Sign in to cancel your authenticated tickets. Guest tickets are read-only in this demo.';

  @override
  String get cancelTicketIneligibleTitle => 'Cancellation Unavailable';

  @override
  String get cancelTicketErrorAlreadyCancelled =>
      'This ticket has already been cancelled.';

  @override
  String get cancelTicketErrorActiveFlex =>
      'Cancel the active Ticket Flex request for this ticket before cancelling.';

  @override
  String get cancelTicketErrorTransferredTicket =>
      'Tickets received via Ticket Flex cannot be cancelled under standard cancellation.';

  @override
  String get cancelTicketErrorDeparturePassed =>
      'This trip has already departed, so the ticket can no longer be cancelled.';

  @override
  String get cancelTicketErrorNotFound =>
      'This ticket could not be found under your signed-in account.';

  @override
  String get cancelTicketErrorConflict =>
      'This ticket\'s status changed. Refresh and check its latest status.';

  @override
  String get cancelTicketErrorGeneric =>
      'Unable to cancel this ticket right now. Please try again.';

  @override
  String get cancelTicketPreviewLoadFailed =>
      'Unable to load cancellation details right now. Please try again.';

  @override
  String cancelTicketReasonTooLongError(int max) {
    return 'Cancellation reason must be $max characters or fewer.';
  }

  @override
  String get refundStatusTitle => 'Refund Status';

  @override
  String get refundStatusPendingTitle => 'Demo Refund Pending';

  @override
  String get refundStatusPendingSubtitle =>
      'Your cancellation is recorded locally. Use the demo action below to simulate refund completion.';

  @override
  String get refundStatusCompletedTitle => 'Demo Refund Completed!';

  @override
  String get refundStatusCompletedSubtitle =>
      'This demo refund has been marked completed locally in the app database.';

  @override
  String get refundStatusNoRefundTitle => 'No Refund Applicable';

  @override
  String get refundStatusNoRefundSubtitle =>
      'This ticket was cancelled within the 0% refund tier (under 6 hours before departure), so no demo refund applies.';

  @override
  String get refundStatusAmountLabel => 'Refund Amount';

  @override
  String get refundStatusCancelledDateLabel => 'Cancellation Date';

  @override
  String get refundStatusOriginalTicketPriceLabel => 'Original Ticket Price';

  @override
  String get refundStatusBookingNumberLabel => 'Booking Reference';

  @override
  String get refundStatusPaymentStatusLabel => 'Booking Payment Status';

  @override
  String get refundStatusDemoPendingBanner =>
      'Demo status only: No real payment gateway or bank transfer is triggered automatically. You may simulate completion below.';

  @override
  String get refundStatusDemoCompletedBanner =>
      'Demo complete: Recorded locally in this demo database. No real bank or mobile wallet credit occurs.';

  @override
  String get refundStatusNoRefundBanner =>
      'Per policy (under 6 hours before Leg 1 departure), 0% refund applies. No simulated refund is available for this cancellation.';

  @override
  String get refundStatusSimulateButton => 'Simulate Demo Refund Completion';

  @override
  String get refundStatusSimulateDialogTitle => 'Simulate Demo Refund?';

  @override
  String refundStatusSimulateDialogMessage(String amount) {
    return 'This marks the local demo refund of $amount as completed and updates the booking\'s demo payment status. No real money is moved.';
  }

  @override
  String get refundStatusSimulateDialogConfirm => 'Complete Demo Refund';

  @override
  String get refundStatusBackToTicketsButton => 'Back to Ticket Details';

  @override
  String get refundStatusSimulateSuccessNotice =>
      'Demo refund marked as completed locally.';

  @override
  String get refundStatusAlreadyCompletedError =>
      'This demo refund has already been completed.';

  @override
  String get refundStatusNotFoundError =>
      'No cancellation record found for this ticket under your account.';

  @override
  String get refundStatusSignInSubtitle =>
      'Sign in to inspect your ticket refund status. Guest lookup does not support refund simulation.';

  @override
  String get refundStatusLoadFailed =>
      'Unable to load refund status right now. Please try again.';

  @override
  String get refundStatusRefreshTooltip => 'Refresh refund status';

  @override
  String get ticketFlexTitle => 'Ticket Flex';

  @override
  String get ticketFlexOutgoingTab => 'Outgoing';

  @override
  String get ticketFlexIncomingTab => 'Incoming';

  @override
  String get ticketFlexHubProfileSubtitle =>
      'Manage sent and incoming Ticket Flex transfers';

  @override
  String get ticketFlexIncomingProfileTitle => 'Incoming Ticket Flex Requests';

  @override
  String get ticketFlexIncomingProfileSubtitle =>
      'Review and respond to tickets shared with you';

  @override
  String get ticketFlexOutgoingEmptyTitle => 'No Outgoing Ticket Flex Requests';

  @override
  String get ticketFlexOutgoingEmptySubtitle =>
      'Eligible direct tickets you share via Ticket Flex will appear here.';

  @override
  String get ticketFlexIncomingEmptyTitle => 'No Incoming Ticket Flex Requests';

  @override
  String get ticketFlexIncomingEmptySubtitle =>
      'Ticket Flex transfers shared with your registered mobile will appear here.';

  @override
  String get ticketFlexStartCta => 'Start Ticket Flex';

  @override
  String get ticketFlexCreateTitle => 'Ticket Flex Request';

  @override
  String get ticketFlexCreateHeroTitle => 'Share Your Direct Ticket';

  @override
  String get ticketFlexCreateHeroSubtitle =>
      'Enter the recipient\'s details to submit a Ticket Flex request for operator review.';

  @override
  String get ticketFlexEligibilitySectionTitle => 'Eligibility & Policy';

  @override
  String get ticketFlexEligibilityEligibleBadge => 'Eligible';

  @override
  String get ticketFlexEligibilityIneligibleBadge => 'Not Eligible';

  @override
  String get ticketFlexCutoffDeadlineLabel => 'Operator Cutoff Deadline';

  @override
  String get ticketFlexDemoSplitTitle => 'Demo Revenue Split (30 / 50 / 20)';

  @override
  String ticketFlexDemoSplitSubtitle(String amount) {
    return 'Demo calculation only from Original Ticket Price ($amount). No real payout is processed.';
  }

  @override
  String get ticketFlexSplitOperator => 'Bus Operator (30%)';

  @override
  String get ticketFlexSplitExchanger => 'Ticket Exchanger (50%)';

  @override
  String get ticketFlexSplitPlatform => 'JatraNova Platform (20%)';

  @override
  String get ticketFlexReceiverFormTitle => 'Recipient Details';

  @override
  String get ticketFlexReceiverNameLabel => 'Receiver Full Name';

  @override
  String get ticketFlexReceiverNameHint => 'Enter recipient\'s full name';

  @override
  String get ticketFlexReceiverMobileLabel => 'Receiver Registered Mobile';

  @override
  String get ticketFlexReceiverMobileHint => 'e.g. 017XXXXXXXX';

  @override
  String get ticketFlexOptionalMessageLabel => 'Optional Message';

  @override
  String get ticketFlexOptionalMessageHint =>
      'Add a short note for the recipient (max 250 characters)';

  @override
  String ticketFlexMessageLengthCount(int count) {
    return '$count/250';
  }

  @override
  String get ticketFlexReceiverNotice =>
      'Two-step demo flow: the Demo Operator reviews first, then the recipient accepts or declines after switching accounts.';

  @override
  String get ticketFlexDemoDisclaimer =>
      'Demo only: Transfers, operator approval, and 30/50/20 splits are simulated in the local database.';

  @override
  String get ticketFlexSubmitButton => 'Send Ticket Flex Request';

  @override
  String get ticketFlexSubmitConfirmTitle => 'Submit Ticket Flex Request?';

  @override
  String ticketFlexSubmitConfirmDescription(
    String ticketNumber,
    String receiver,
  ) {
    return 'Send a Ticket Flex request for ticket $ticketNumber to $receiver? Your current ticket remains active until the transfer is completed.';
  }

  @override
  String get ticketFlexCreateSuccessNotice =>
      'Ticket Flex request sent for Demo Operator review.';

  @override
  String get ticketFlexReceiverNameRequiredError =>
      'Receiver full name is required.';

  @override
  String get ticketFlexOptionalMessageMaxError =>
      'Optional message cannot exceed 250 characters.';

  @override
  String get ticketFlexInvalidArgsError =>
      'Ticket reference is missing or invalid.';

  @override
  String get ticketFlexCancelRequestCta => 'Cancel Request';

  @override
  String get ticketFlexCancelConfirmTitle => 'Cancel Ticket Flex Request?';

  @override
  String ticketFlexCancelConfirmDescription(String ticketNumber) {
    return 'Cancel your pending or approved Ticket Flex request for ticket $ticketNumber? Your ticket stays active for travel.';
  }

  @override
  String get ticketFlexCancelSuccessNotice => 'Ticket Flex request cancelled.';

  @override
  String get ticketFlexRequestIdLabel => 'Request Ref';

  @override
  String get ticketFlexReceiverLabel => 'Receiver';

  @override
  String get ticketFlexSenderLabel => 'From Sender';

  @override
  String get ticketFlexMessageLabel => 'Message';

  @override
  String get ticketFlexRequestedAtLabel => 'Requested';

  @override
  String get ticketFlexCompletedAtLabel => 'Completed';

  @override
  String get ticketFlexStatusPending => 'Pending Operator Review';

  @override
  String get ticketFlexStatusApproved => 'Approved — Ready for Receiver';

  @override
  String get ticketFlexStatusRejected => 'Rejected / Declined';

  @override
  String get ticketFlexStatusCancelled => 'Cancelled';

  @override
  String get ticketFlexStatusCompleted => 'Transfer Completed';

  @override
  String get ticketFlexSenderCompletedNote =>
      'Transfer completed locally. Under sender privacy rules, the recipient\'s replacement ticket and QR remain private to the receiver.';

  @override
  String get ticketFlexIncomingTitle => 'Incoming Ticket Flex';

  @override
  String get ticketFlexAcceptButton => 'Accept Ticket';

  @override
  String get ticketFlexDeclineButton => 'Decline';

  @override
  String get ticketFlexAcceptConfirmTitle => 'Accept Ticket Flex?';

  @override
  String ticketFlexAcceptConfirmDescription(String sender, String route) {
    return 'Accept this transfer from $sender on $route? A new replacement ticket and QR will be issued strictly for your account.';
  }

  @override
  String get ticketFlexDeclineConfirmTitle => 'Decline Ticket Flex?';

  @override
  String ticketFlexDeclineConfirmDescription(String sender) {
    return 'Decline this Ticket Flex transfer from $sender? The sender\'s original ticket will remain active.';
  }

  @override
  String get ticketFlexAcceptSuccessTitle => 'Replacement Ticket Issued!';

  @override
  String get ticketFlexAcceptSuccessSubtitle =>
      'Ownership has been transferred to your account via Ticket Flex.';

  @override
  String get ticketFlexReplacementTicketLabel => 'Replacement Ticket Number';

  @override
  String get ticketFlexRouteLabel => 'Route';

  @override
  String get ticketFlexReplacementNonCancellableNote =>
      'Replacement tickets issued through Ticket Flex cannot be cancelled under standard policy or transferred again.';

  @override
  String get ticketFlexViewNewTicketButton => 'View Replacement Ticket';

  @override
  String get ticketFlexGoToMyTicketsButton => 'Go to My Tickets';

  @override
  String get ticketFlexDeclineSuccessNotice =>
      'Incoming Ticket Flex request declined.';

  @override
  String get ticketFlexAwaitingOperatorHint =>
      'Waiting for Demo Operator review before acceptance is available.';

  @override
  String get ticketFlexSignInSubtitle =>
      'Sign in to create or manage Ticket Flex requests.';

  @override
  String get ticketFlexIneligibleFallback =>
      'This ticket is not eligible for Ticket Flex.';

  @override
  String get ticketFlexIneligibleConnecting =>
      'Transit journeys are not eligible for Ticket Flex in this demo.';

  @override
  String get ticketFlexIneligibleNotIssued =>
      'Only issued, untraveled tickets can use Ticket Flex.';

  @override
  String get ticketFlexIneligibleBookingStatus =>
      'Booking must be confirmed or active before starting Ticket Flex.';

  @override
  String get ticketFlexIneligibleCancelled =>
      'Cancelled tickets cannot use Ticket Flex.';

  @override
  String get ticketFlexIneligibleTransferred =>
      'Tickets received via Ticket Flex cannot be transferred again.';

  @override
  String get ticketFlexIneligibleActiveRequest =>
      'An active Ticket Flex request already exists for this ticket.';

  @override
  String get ticketFlexIneligibleOperatorDisabled =>
      'This bus operator does not permit Ticket Flex.';

  @override
  String get ticketFlexIneligibleCutoffPassed =>
      'The operator\'s Ticket Flex cutoff window before departure has passed.';

  @override
  String get ticketFlexIneligibleInvalidState =>
      'This ticket cannot enter Ticket Flex right now.';

  @override
  String get ticketFlexErrorReceiverNotFound =>
      'No registered JatraNova passenger matched that mobile number.';

  @override
  String get ticketFlexErrorSelfTransfer =>
      'You cannot transfer a ticket to your own account.';

  @override
  String get ticketFlexErrorConflict =>
      'This Ticket Flex request has already changed state. Refreshing latest status.';

  @override
  String get ticketFlexErrorCutoffPassed =>
      'The operator cutoff deadline for this transfer has passed.';

  @override
  String get ticketFlexErrorValidation =>
      'Please check the recipient name, mobile number, and message.';

  @override
  String get demoOperatorTitle => 'Demo Operator (Ticket Flex)';

  @override
  String get demoOperatorProfileSubtitle =>
      'Simulate operator approval or rejection for pending Ticket Flex requests';

  @override
  String get demoOperatorBannerNotice =>
      'Simulated Demo Operator tool (same-device demo). Approving moves a pending request to receiver acceptance; rejecting returns the ticket cleanly.';

  @override
  String get demoOperatorEmptyTitle => 'No Pending Reviews';

  @override
  String get demoOperatorEmptySubtitle =>
      'Pending Ticket Flex requests waiting for Demo Operator review will appear here.';

  @override
  String get demoOperatorApproveButton => 'Approve';

  @override
  String get demoOperatorRejectButton => 'Reject';

  @override
  String get demoOperatorApproveConfirmTitle => 'Approve Ticket Flex Request?';

  @override
  String demoOperatorApproveConfirmDescription(String route, String seat) {
    return 'Approve request for $route (Seat $seat) so the recipient can accept or decline it?';
  }

  @override
  String get demoOperatorRejectConfirmTitle => 'Reject Ticket Flex Request?';

  @override
  String demoOperatorRejectConfirmDescription(String route, String seat) {
    return 'Reject this Ticket Flex request for $route (Seat $seat)? The original ticket stays active.';
  }

  @override
  String get demoOperatorApprovedNotice =>
      'Request approved (Demo Operator). Switch to the receiver account to accept or decline.';

  @override
  String get demoOperatorRejectedNotice =>
      'Request rejected (Demo Operator). The original ticket remains active.';

  @override
  String get demoOperatorSignInSubtitle =>
      'Sign in with any demo account to inspect and simulate pending Ticket Flex reviews.';

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get notificationsProfileSubtitle =>
      'Ticket Flex, cancellation, and demo booking alerts';

  @override
  String get notificationsMarkAllReadButton => 'Mark All Read';

  @override
  String get notificationsMarkReadTooltip => 'Mark as read';

  @override
  String notificationsUnreadCountLabel(int count) {
    return '$count unread';
  }

  @override
  String get notificationsUnreadBadge => 'Unread';

  @override
  String get notificationsReadBadge => 'Read';

  @override
  String get notificationsEmptyTitle => 'No Notifications Yet';

  @override
  String get notificationsEmptySubtitle =>
      'Your Ticket Flex, cancellation, and booking updates will appear here.';

  @override
  String get notificationsSignInSubtitle =>
      'Sign in to view your account notifications.';

  @override
  String get notificationsCategoryBooking => 'Booking';

  @override
  String get notificationsCategoryPayment => 'Payment';

  @override
  String get notificationsCategoryReminder => 'Reminder';

  @override
  String get notificationsCategoryDelay => 'Schedule';

  @override
  String get notificationsCategoryCancellation => 'Cancellation';

  @override
  String get notificationsCategoryExchange => 'Ticket Flex';

  @override
  String get notificationsDeepLinkMissingNotice =>
      'This notification target is missing or no longer accessible under your account.';

  @override
  String get notificationsMarkedAllReadNotice =>
      'All notifications marked as read.';

  @override
  String ticketDetailsActiveFlexBanner(String status) {
    return 'Active Ticket Flex request status: $status. Cancel that request first if you want to cancel this ticket.';
  }

  @override
  String get ticketDetailsViewFlexStatusButton => 'Manage Ticket Flex Request';

  @override
  String get refreshActionLabel => 'Refresh';

  @override
  String get transitOverviewTitle => 'Transit';

  @override
  String get transitGuideBadge => 'Same-Operator Transit';

  @override
  String get transitGuideTitle => 'How Transit Journeys Work';

  @override
  String get transitNodeBus1 => 'Bus 1';

  @override
  String get transitNodeHub => 'Transfer Point';

  @override
  String get transitNodeBus2 => 'Bus 2';

  @override
  String get transitChipTwoBuses => '2 Buses';

  @override
  String get transitChipOneBooking => '1 Booking';

  @override
  String get transitChipOneCheckout => '1 Checkout';

  @override
  String get transitChipMasterTicketPerPassenger =>
      '1 Master E-Ticket per passenger';

  @override
  String get transitRuleSameOperator =>
      'Both legs operate under the same bus operator through a compatible transfer point.';

  @override
  String get transitRuleBufferWindow =>
      'Transit waiting time must satisfy the active transfer rule of 30–240 minutes.';

  @override
  String get transitRuleMasterTicket =>
      'One checkout covers both legs and issues one Master E-Ticket per seat-occupying passenger.';

  @override
  String get transitQuickSearchTitle => 'Explore Transit Routes';

  @override
  String get transitQuickSearchSubtitle =>
      'Pick a corridor or try Dhaka → Bogura to view live demo Transit schedules.';

  @override
  String get transitFindBusesButton => 'Search Transit Journeys';

  @override
  String get transitAvailablePreviewTitle => 'Available Demo Transit Options';

  @override
  String get transitPreviewEmptyTitle =>
      'No Transit Schedules for This Selection';

  @override
  String get transitPreviewEmptySubtitle =>
      'Try another date or route such as Dhaka → Bogura to explore seeded Transit journeys.';

  @override
  String get transitTapToViewDetails => 'Tap card for details';

  @override
  String get nextLegSelectionButton => 'Next: Leg 2';

  @override
  String get detailsActionButton => 'Details';

  @override
  String get showTicketFlexInfoLabel => 'Show Ticket Flex information';

  @override
  String get reviewBookingButton => 'Review Booking';

  @override
  String get bookingSummaryTitle => 'Booking Summary';

  @override
  String get routeLabel => 'Route';

  @override
  String get operatorBusLabel => 'Operator & Bus';

  @override
  String get journeyTrackingTitle => 'Journey Tracking';

  @override
  String get journeyProgressTitle => 'Journey Progress';

  @override
  String get currentStageLabel => 'Current Stage';

  @override
  String get currentLocationLabel => 'Current Point';

  @override
  String get nextStopLabel => 'Next Stop';

  @override
  String get scheduledDepartureLabel => 'Scheduled Departure';

  @override
  String get scheduledArrivalLabel => 'Scheduled Arrival';

  @override
  String get estimatedDepartureLabel => 'Simulated Departure';

  @override
  String get estimatedArrivalLabel => 'Estimated Arrival';

  @override
  String get simulatedDelayLabel => 'Simulated Delay';

  @override
  String simulatedDelayMinutesValue(String minutes) {
    return '+$minutes min delay';
  }

  @override
  String get onScheduleLabel => 'On Schedule';

  @override
  String get transferHubTitle => 'Transfer Hub';

  @override
  String get transferWaitingLabel => 'Transfer Waiting';

  @override
  String transferBufferRemaining(String minutes) {
    return 'Remaining transfer wait: $minutes min';
  }

  @override
  String transferBufferImpactedNote(String hub) {
    return 'Leg 1 delay reduced the transfer wait window at $hub.';
  }

  @override
  String get activeLegBadge => 'Active Leg';

  @override
  String get legLockedUntilLeg1Note =>
      'Scheduled — unlocks after Leg 1 is completed';

  @override
  String get trackingStageScheduled => 'Scheduled';

  @override
  String get trackingStageBoarding => 'Boarding';

  @override
  String get trackingStageDeparted => 'Departed';

  @override
  String get trackingStageInTransit => 'In Transit';

  @override
  String get trackingStageApproachingNextStop => 'Approaching Transfer Hub';

  @override
  String get trackingStageArrivedAtTransferPoint => 'Arrived at Transfer Hub';

  @override
  String get trackingStageTransferWaiting => 'Transfer Waiting';

  @override
  String get trackingStageLeg2Boarding => 'Leg 2 Boarding';

  @override
  String get trackingStageLeg2Departed => 'Leg 2 Departed';

  @override
  String get trackingStageLeg2InTransit => 'Leg 2 In Transit';

  @override
  String get trackingStageApproachingDestination => 'Approaching Destination';

  @override
  String get trackingStageCompleted => 'Completed';

  @override
  String get trackingStageDelayed => 'Delayed';

  @override
  String get trackingStageUnavailable => 'Unavailable';

  @override
  String get trackingDemoControlsTitle => 'Demo Simulation Controls';

  @override
  String get trackingDemoDisclaimer =>
      'Offline schematic demo progress — not live GPS telemetry.';

  @override
  String get advanceDemoStageButton => 'Advance Demo Stage';

  @override
  String get simulateDelay15mButton => 'Simulate +15 min Delay';

  @override
  String get resetDemoTrackingButton => 'Reset Demo Tracking';

  @override
  String get trackingReadOnlyBadge => 'Read-Only Tracking';

  @override
  String get trackingGuestReadOnlyNotice =>
      'Verified guest view: tracking progress is visible in read-only mode. Demo controls are available only to the signed-in ticket owner.';

  @override
  String get trackingResetConfirmTitle => 'Reset Demo Tracking?';

  @override
  String trackingResetConfirmDescription(String ticketNumber) {
    return 'Reset simulated stage and delay back to Scheduled (0 min) for ticket $ticketNumber? Your booking, payment, and ticket records remain unchanged.';
  }

  @override
  String get trackingAdvanceSuccessNotice => 'Demo tracking stage advanced.';

  @override
  String get trackingDelaySuccessNotice =>
      'Simulated +15 minutes delay applied.';

  @override
  String get trackingResetSuccessNotice => 'Demo tracking reset to Scheduled.';

  @override
  String get trackingUnavailableTitle => 'Tracking Unavailable';

  @override
  String get trackingUnavailableSubtitle =>
      'Live demo tracking is not available for this ticket right now.';

  @override
  String get trackingUnavailableCancelled =>
      'Cancelled tickets cannot be tracked.';

  @override
  String get trackingUnavailableRevoked =>
      'Tickets transferred via Ticket Flex are no longer active for tracking.';

  @override
  String get trackingUnavailableExpiredOrUsed =>
      'Expired or used tickets are not eligible for active tracking.';

  @override
  String get trackingUnauthorizedSubtitle =>
      'Sign in as the ticket owner or verify your guest ticket number and mobile number to view tracking.';

  @override
  String get trackingGuestMutationForbidden =>
      'Demo tracking controls are only available to signed-in ticket owners.';

  @override
  String get trackingStaleConflictError =>
      'Tracking state changed. Refreshed with the latest schedule progress.';

  @override
  String get trackingSchematicMapTitle => 'Schematic Route Progress';

  @override
  String get trackingSchematicCompleted => 'Completed';

  @override
  String get trackingSchematicActive => 'Active';

  @override
  String get trackingSchematicUpcoming => 'Upcoming';

  @override
  String get trackJourneyButton => 'Track Journey';

  @override
  String get trackingNotifChannelName => 'Journey Tracking Alerts';

  @override
  String get trackingNotifChannelDescription =>
      'Offline demo alerts for journey stages and simulated delays.';

  @override
  String get trackingNotifDepartedDirectTitle => 'Journey Departed';

  @override
  String trackingNotifDepartedDirectBody(String origin, String destination) {
    return 'Your journey from $origin to $destination has departed.';
  }

  @override
  String trackingNotifDepartedTransitTitle(String legNumber) {
    return 'Leg $legNumber Departed';
  }

  @override
  String trackingNotifDepartedTransitBody(
    String legNumber,
    String origin,
    String destination,
  ) {
    return 'Leg $legNumber ($origin to $destination) of your Transit journey has departed.';
  }

  @override
  String get trackingNotifTransferArrivalTitle => 'Arrived at Transfer Hub';

  @override
  String trackingNotifTransferArrivalBody(String transferHub) {
    return 'Your Leg 1 bus has arrived at $transferHub.';
  }

  @override
  String get trackingNotifLeg2BoardingTitle => 'Leg 2 Boarding Started';

  @override
  String trackingNotifLeg2BoardingBody(String origin, String destination) {
    return 'Boarding for Leg 2 ($origin to $destination) has started.';
  }

  @override
  String get trackingNotifCompletedTitle => 'Journey Completed';

  @override
  String trackingNotifCompletedBody(String destination) {
    return 'Your journey to $destination has been completed.';
  }

  @override
  String get trackingNotifDelayTitle => 'Simulated Delay Applied';

  @override
  String trackingNotifDelayDirectBody(
    String minutes,
    String origin,
    String destination,
  ) {
    return 'A simulated +$minutes min delay has been applied to your journey ($origin to $destination).';
  }

  @override
  String trackingNotifDelayTransitBody(String minutes, String legNumber) {
    return 'A simulated +$minutes min delay has been applied to Leg $legNumber of your Transit journey.';
  }
}
