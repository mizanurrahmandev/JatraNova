import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_bn.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('bn'),
    Locale('en'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'JatraNova'**
  String get appName;

  /// No description provided for @appNameFirst.
  ///
  /// In en, this message translates to:
  /// **'Jatra'**
  String get appNameFirst;

  /// No description provided for @appNameSecond.
  ///
  /// In en, this message translates to:
  /// **'Nova'**
  String get appNameSecond;

  /// No description provided for @appTagline.
  ///
  /// In en, this message translates to:
  /// **'Your Journey, Connected.'**
  String get appTagline;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get loading;

  /// No description provided for @errorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errorGeneric;

  /// No description provided for @skip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skip;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @getStarted.
  ///
  /// In en, this message translates to:
  /// **'Get Started'**
  String get getStarted;

  /// No description provided for @onboarding1TitlePrefix.
  ///
  /// In en, this message translates to:
  /// **'Travel Smart\nTravel '**
  String get onboarding1TitlePrefix;

  /// No description provided for @onboarding1TitleHighlight.
  ///
  /// In en, this message translates to:
  /// **'Better'**
  String get onboarding1TitleHighlight;

  /// No description provided for @onboarding1Subtitle.
  ///
  /// In en, this message translates to:
  /// **'Book your bus tickets\nwith ease and comfort.'**
  String get onboarding1Subtitle;

  /// No description provided for @onboarding2TitlePrefix.
  ///
  /// In en, this message translates to:
  /// **'Safe & Reliable\n'**
  String get onboarding2TitlePrefix;

  /// No description provided for @onboarding2TitleHighlight.
  ///
  /// In en, this message translates to:
  /// **'Journey'**
  String get onboarding2TitleHighlight;

  /// No description provided for @onboarding2Subtitle.
  ///
  /// In en, this message translates to:
  /// **'Travel with confidence\nacross Bangladesh.'**
  String get onboarding2Subtitle;

  /// No description provided for @onboarding2TrustPlatform.
  ///
  /// In en, this message translates to:
  /// **'Trusted\nPlatform'**
  String get onboarding2TrustPlatform;

  /// No description provided for @onboarding2TrustSupport.
  ///
  /// In en, this message translates to:
  /// **'24/7\nSupport'**
  String get onboarding2TrustSupport;

  /// No description provided for @onboarding2TrustPayments.
  ///
  /// In en, this message translates to:
  /// **'Secure\nPayments'**
  String get onboarding2TrustPayments;

  /// No description provided for @onboarding3TitlePrefix.
  ///
  /// In en, this message translates to:
  /// **'Flexible & Connected\n'**
  String get onboarding3TitlePrefix;

  /// No description provided for @onboarding3TitleHighlight.
  ///
  /// In en, this message translates to:
  /// **'Journeys'**
  String get onboarding3TitleHighlight;

  /// No description provided for @onboarding3Subtitle.
  ///
  /// In en, this message translates to:
  /// **'Easily exchange tickets and connect\nseamlessly across routes.'**
  String get onboarding3Subtitle;

  /// No description provided for @chooseLanguageTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose Language'**
  String get chooseLanguageTitle;

  /// No description provided for @chooseLanguageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Select your preferred language'**
  String get chooseLanguageSubtitle;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageBangla.
  ///
  /// In en, this message translates to:
  /// **'বাংলা'**
  String get languageBangla;

  /// No description provided for @continueLabel.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueLabel;

  /// No description provided for @welcomePlaceholderTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to JatraNova'**
  String get welcomePlaceholderTitle;

  /// No description provided for @welcomePlaceholderSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome screen will be available in the next step.'**
  String get welcomePlaceholderSubtitle;

  /// No description provided for @welcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to\nJatraNova'**
  String get welcomeTitle;

  /// No description provided for @welcomeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Book, track and manage\nyour journeys with ease.'**
  String get welcomeSubtitle;

  /// No description provided for @login.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get login;

  /// No description provided for @register.
  ///
  /// In en, this message translates to:
  /// **'Register'**
  String get register;

  /// No description provided for @orDivider.
  ///
  /// In en, this message translates to:
  /// **'or'**
  String get orDivider;

  /// No description provided for @continueAsGuest.
  ///
  /// In en, this message translates to:
  /// **'Continue as Guest'**
  String get continueAsGuest;

  /// No description provided for @loginPlaceholderTitle.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get loginPlaceholderTitle;

  /// No description provided for @registerPlaceholderTitle.
  ///
  /// In en, this message translates to:
  /// **'Register'**
  String get registerPlaceholderTitle;

  /// No description provided for @guestHomePlaceholderTitle.
  ///
  /// In en, this message translates to:
  /// **'Guest Home'**
  String get guestHomePlaceholderTitle;

  /// No description provided for @comingSoonSubtitle.
  ///
  /// In en, this message translates to:
  /// **'This screen will be implemented in the next step.'**
  String get comingSoonSubtitle;

  /// No description provided for @loginTitle.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get loginTitle;

  /// No description provided for @loginSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome back!'**
  String get loginSubtitle;

  /// No description provided for @emailHint.
  ///
  /// In en, this message translates to:
  /// **'Email Address'**
  String get emailHint;

  /// No description provided for @passwordHint.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get passwordHint;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot Password?'**
  String get forgotPassword;

  /// No description provided for @orContinueWith.
  ///
  /// In en, this message translates to:
  /// **'or continue with'**
  String get orContinueWith;

  /// No description provided for @continueWithGoogle.
  ///
  /// In en, this message translates to:
  /// **'Google'**
  String get continueWithGoogle;

  /// No description provided for @dontHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account?'**
  String get dontHaveAccount;

  /// No description provided for @emailRequiredError.
  ///
  /// In en, this message translates to:
  /// **'Please enter your email address.'**
  String get emailRequiredError;

  /// No description provided for @emailInvalidError.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email address.'**
  String get emailInvalidError;

  /// No description provided for @passwordRequiredError.
  ///
  /// In en, this message translates to:
  /// **'Please enter your password.'**
  String get passwordRequiredError;

  /// No description provided for @loginNotImplementedNotice.
  ///
  /// In en, this message translates to:
  /// **'Login submission is not yet connected.'**
  String get loginNotImplementedNotice;

  /// No description provided for @socialLoginUnavailableNotice.
  ///
  /// In en, this message translates to:
  /// **'Social login is not available in this offline demo.'**
  String get socialLoginUnavailableNotice;

  /// No description provided for @forgotPasswordPlaceholderTitle.
  ///
  /// In en, this message translates to:
  /// **'Forgot Password'**
  String get forgotPasswordPlaceholderTitle;

  /// No description provided for @createAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Create Account'**
  String get createAccountTitle;

  /// No description provided for @createAccountSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Join JatraNova today'**
  String get createAccountSubtitle;

  /// No description provided for @fullNameHint.
  ///
  /// In en, this message translates to:
  /// **'Full Name'**
  String get fullNameHint;

  /// No description provided for @phoneHint.
  ///
  /// In en, this message translates to:
  /// **'Phone Number'**
  String get phoneHint;

  /// No description provided for @agreeTermsPrefix.
  ///
  /// In en, this message translates to:
  /// **'I agree to the '**
  String get agreeTermsPrefix;

  /// No description provided for @termsAndConditions.
  ///
  /// In en, this message translates to:
  /// **'Terms & Conditions'**
  String get termsAndConditions;

  /// No description provided for @alreadyHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account?'**
  String get alreadyHaveAccount;

  /// No description provided for @fullNameRequiredError.
  ///
  /// In en, this message translates to:
  /// **'Please enter your full name.'**
  String get fullNameRequiredError;

  /// No description provided for @phoneRequiredError.
  ///
  /// In en, this message translates to:
  /// **'Please enter your phone number.'**
  String get phoneRequiredError;

  /// No description provided for @phoneInvalidError.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid phone number.'**
  String get phoneInvalidError;

  /// No description provided for @passwordMinLengthError.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 6 characters.'**
  String get passwordMinLengthError;

  /// No description provided for @termsRequiredError.
  ///
  /// In en, this message translates to:
  /// **'Please agree to the Terms & Conditions.'**
  String get termsRequiredError;

  /// No description provided for @registerNotImplementedNotice.
  ///
  /// In en, this message translates to:
  /// **'Account registration is not yet connected.'**
  String get registerNotImplementedNotice;

  /// No description provided for @resetPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset Your Password'**
  String get resetPasswordTitle;

  /// No description provided for @resetPasswordSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Password recovery is not active in this\nlocal demo. Enter your email to preview.'**
  String get resetPasswordSubtitle;

  /// No description provided for @sendResetLink.
  ///
  /// In en, this message translates to:
  /// **'Continue (Demo)'**
  String get sendResetLink;

  /// No description provided for @backToLogin.
  ///
  /// In en, this message translates to:
  /// **'Back to Login'**
  String get backToLogin;

  /// No description provided for @forgotPasswordNotImplementedNotice.
  ///
  /// In en, this message translates to:
  /// **'Password recovery is not available in this offline demo. No email was sent.'**
  String get forgotPasswordNotImplementedNotice;

  /// No description provided for @greetingMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning,'**
  String get greetingMorning;

  /// No description provided for @greetingAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon,'**
  String get greetingAfternoon;

  /// No description provided for @greetingEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening,'**
  String get greetingEvening;

  /// No description provided for @travelerName.
  ///
  /// In en, this message translates to:
  /// **'Traveler'**
  String get travelerName;

  /// No description provided for @homeHeroSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Where do you want to\ngo today?'**
  String get homeHeroSubtitle;

  /// No description provided for @fromLabel.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get fromLabel;

  /// No description provided for @toLabel.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get toLabel;

  /// No description provided for @dateLabel.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get dateLabel;

  /// No description provided for @passengersLabel.
  ///
  /// In en, this message translates to:
  /// **'Passengers'**
  String get passengersLabel;

  /// No description provided for @passengerSingular.
  ///
  /// In en, this message translates to:
  /// **'{count} Passenger'**
  String passengerSingular(int count);

  /// No description provided for @passengerPlural.
  ///
  /// In en, this message translates to:
  /// **'{count} Passengers'**
  String passengerPlural(int count);

  /// No description provided for @searchBuses.
  ///
  /// In en, this message translates to:
  /// **'Search Buses'**
  String get searchBuses;

  /// No description provided for @popularRoutes.
  ///
  /// In en, this message translates to:
  /// **'Popular Routes'**
  String get popularRoutes;

  /// No description provided for @popularBuses.
  ///
  /// In en, this message translates to:
  /// **'Popular Buses'**
  String get popularBuses;

  /// No description provided for @seeAll.
  ///
  /// In en, this message translates to:
  /// **'See All'**
  String get seeAll;

  /// No description provided for @demoBadge.
  ///
  /// In en, this message translates to:
  /// **'Demo'**
  String get demoBadge;

  /// No description provided for @fromFare.
  ///
  /// In en, this message translates to:
  /// **'From ৳{amount}'**
  String fromFare(String amount);

  /// No description provided for @seatsAvailable.
  ///
  /// In en, this message translates to:
  /// **'{count} Seats Available'**
  String seatsAvailable(int count);

  /// No description provided for @connectingJourney.
  ///
  /// In en, this message translates to:
  /// **'Connecting\nJourney'**
  String get connectingJourney;

  /// No description provided for @connectingJourneyDesc.
  ///
  /// In en, this message translates to:
  /// **'Same-operator hub transfer'**
  String get connectingJourneyDesc;

  /// No description provided for @ticketHandover.
  ///
  /// In en, this message translates to:
  /// **'Ticket\nExchange'**
  String get ticketHandover;

  /// No description provided for @ticketHandoverDesc.
  ///
  /// In en, this message translates to:
  /// **'50% back to exchanger'**
  String get ticketHandoverDesc;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get navSearch;

  /// No description provided for @navMyTickets.
  ///
  /// In en, this message translates to:
  /// **'My Tickets'**
  String get navMyTickets;

  /// No description provided for @navProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get navProfile;

  /// No description provided for @selectOriginTitle.
  ///
  /// In en, this message translates to:
  /// **'Select Origin'**
  String get selectOriginTitle;

  /// No description provided for @selectDestinationTitle.
  ///
  /// In en, this message translates to:
  /// **'Select Destination'**
  String get selectDestinationTitle;

  /// No description provided for @selectPassengersTitle.
  ///
  /// In en, this message translates to:
  /// **'Select Passengers'**
  String get selectPassengersTitle;

  /// No description provided for @sameOriginDestinationError.
  ///
  /// In en, this message translates to:
  /// **'Origin and destination cannot be the same.'**
  String get sameOriginDestinationError;

  /// No description provided for @pastDateError.
  ///
  /// In en, this message translates to:
  /// **'Please select today or a future date.'**
  String get pastDateError;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @notificationsPlaceholderTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationsPlaceholderTitle;

  /// No description provided for @searchResultsPlaceholderTitle.
  ///
  /// In en, this message translates to:
  /// **'Search Results'**
  String get searchResultsPlaceholderTitle;

  /// No description provided for @myTicketsPlaceholderTitle.
  ///
  /// In en, this message translates to:
  /// **'My Tickets'**
  String get myTicketsPlaceholderTitle;

  /// No description provided for @profilePlaceholderTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profilePlaceholderTitle;

  /// No description provided for @connectingJourneyPlaceholderTitle.
  ///
  /// In en, this message translates to:
  /// **'Connecting Journey'**
  String get connectingJourneyPlaceholderTitle;

  /// No description provided for @handoverPlaceholderTitle.
  ///
  /// In en, this message translates to:
  /// **'Ticket Exchange'**
  String get handoverPlaceholderTitle;

  /// No description provided for @searchTagline.
  ///
  /// In en, this message translates to:
  /// **'Travel Smart\nwith JatraNova'**
  String get searchTagline;

  /// No description provided for @invalidPassengersError.
  ///
  /// In en, this message translates to:
  /// **'Select at least 1 adult, up to 4 seats, and infants cannot exceed adults.'**
  String get invalidPassengersError;

  /// No description provided for @searchSubScreenPendingNotice.
  ///
  /// In en, this message translates to:
  /// **'This step will be added in the next screen.'**
  String get searchSubScreenPendingNotice;

  /// No description provided for @selectLocationTitle.
  ///
  /// In en, this message translates to:
  /// **'Select Location'**
  String get selectLocationTitle;

  /// No description provided for @searchCityHint.
  ///
  /// In en, this message translates to:
  /// **'Search city...'**
  String get searchCityHint;

  /// No description provided for @popularCities.
  ///
  /// In en, this message translates to:
  /// **'Popular Cities'**
  String get popularCities;

  /// No description provided for @allCities.
  ///
  /// In en, this message translates to:
  /// **'All Cities'**
  String get allCities;

  /// No description provided for @noCitiesFound.
  ///
  /// In en, this message translates to:
  /// **'No matching cities found.'**
  String get noCitiesFound;

  /// No description provided for @selectDateTitle.
  ///
  /// In en, this message translates to:
  /// **'Select Date'**
  String get selectDateTitle;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @adultsLabel.
  ///
  /// In en, this message translates to:
  /// **'Adults'**
  String get adultsLabel;

  /// No description provided for @adultsAgeRange.
  ///
  /// In en, this message translates to:
  /// **'(12+ years)'**
  String get adultsAgeRange;

  /// No description provided for @childrenLabel.
  ///
  /// In en, this message translates to:
  /// **'Children'**
  String get childrenLabel;

  /// No description provided for @childrenAgeRange.
  ///
  /// In en, this message translates to:
  /// **'(2–12 years, seat required)'**
  String get childrenAgeRange;

  /// No description provided for @infantsLabel.
  ///
  /// In en, this message translates to:
  /// **'Infants'**
  String get infantsLabel;

  /// No description provided for @infantsAgeRange.
  ///
  /// In en, this message translates to:
  /// **'(Under 2 years, no separate seat)'**
  String get infantsAgeRange;

  /// No description provided for @apply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get apply;

  /// No description provided for @seatsRequiredSummary.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 Seat} other{{count} Seats}}'**
  String seatsRequiredSummary(int count);

  /// No description provided for @adultsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 Adult} other{{count} Adults}}'**
  String adultsCount(int count);

  /// No description provided for @childrenCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 Child} other{{count} Children}}'**
  String childrenCount(int count);

  /// No description provided for @infantsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 Infant} other{{count} Infants}}'**
  String infantsCount(int count);

  /// No description provided for @maxSeatsLimitNote.
  ///
  /// In en, this message translates to:
  /// **'Maximum 4 seats (Adults + Children) per booking.'**
  String get maxSeatsLimitNote;

  /// No description provided for @infantsLimitNote.
  ///
  /// In en, this message translates to:
  /// **'Infants cannot exceed the number of adults.'**
  String get infantsLimitNote;

  /// No description provided for @searchResultsTitle.
  ///
  /// In en, this message translates to:
  /// **'Search Results'**
  String get searchResultsTitle;

  /// No description provided for @busesFoundCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 Bus Found} other{{count} Buses Found}}'**
  String busesFoundCount(int count);

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @filterDirect.
  ///
  /// In en, this message translates to:
  /// **'Direct'**
  String get filterDirect;

  /// No description provided for @filterConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting'**
  String get filterConnecting;

  /// No description provided for @seatsCountBadge.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 Seat} other{{count} Seats}}'**
  String seatsCountBadge(int count);

  /// No description provided for @viaHubWait.
  ///
  /// In en, this message translates to:
  /// **'Via {hub} • {wait} wait'**
  String viaHubWait(String hub, String wait);

  /// No description provided for @totalDurationLabel.
  ///
  /// In en, this message translates to:
  /// **'Total {duration}'**
  String totalDurationLabel(String duration);

  /// No description provided for @noBusesFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'No buses found'**
  String get noBusesFoundTitle;

  /// No description provided for @noBusesFoundSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Try changing your route, travel date, or filters.'**
  String get noBusesFoundSubtitle;

  /// No description provided for @clearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear Filters'**
  String get clearFilters;

  /// No description provided for @filterSortPlaceholderTitle.
  ///
  /// In en, this message translates to:
  /// **'Filter & Sort'**
  String get filterSortPlaceholderTitle;

  /// No description provided for @searchResultsLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load buses right now. Please try again.'**
  String get searchResultsLoadError;

  /// No description provided for @durationHoursMinutes.
  ///
  /// In en, this message translates to:
  /// **'{hours}h {minutes}m'**
  String durationHoursMinutes(String hours, String minutes);

  /// No description provided for @connectingJourneyBadge.
  ///
  /// In en, this message translates to:
  /// **'Connecting'**
  String get connectingJourneyBadge;

  /// No description provided for @busDetailsPendingNotice.
  ///
  /// In en, this message translates to:
  /// **'Seat selection will be available in the next phase.'**
  String get busDetailsPendingNotice;

  /// No description provided for @filterAndSortTitle.
  ///
  /// In en, this message translates to:
  /// **'Filter & Sort'**
  String get filterAndSortTitle;

  /// No description provided for @resetLabel.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get resetLabel;

  /// No description provided for @journeyTypeSection.
  ///
  /// In en, this message translates to:
  /// **'Journey Type'**
  String get journeyTypeSection;

  /// No description provided for @sortBySection.
  ///
  /// In en, this message translates to:
  /// **'Sort By'**
  String get sortBySection;

  /// No description provided for @sortDepartureTime.
  ///
  /// In en, this message translates to:
  /// **'Departure Time'**
  String get sortDepartureTime;

  /// No description provided for @sortArrivalTime.
  ///
  /// In en, this message translates to:
  /// **'Arrival Time'**
  String get sortArrivalTime;

  /// No description provided for @sortLowestFare.
  ///
  /// In en, this message translates to:
  /// **'Lowest Fare'**
  String get sortLowestFare;

  /// No description provided for @sortHighestFare.
  ///
  /// In en, this message translates to:
  /// **'Highest Fare'**
  String get sortHighestFare;

  /// No description provided for @busTypeSection.
  ///
  /// In en, this message translates to:
  /// **'Bus Type'**
  String get busTypeSection;

  /// No description provided for @busTypeAc.
  ///
  /// In en, this message translates to:
  /// **'AC'**
  String get busTypeAc;

  /// No description provided for @busTypeNonAc.
  ///
  /// In en, this message translates to:
  /// **'Non-AC'**
  String get busTypeNonAc;

  /// No description provided for @departureTimeSection.
  ///
  /// In en, this message translates to:
  /// **'Departure Time'**
  String get departureTimeSection;

  /// No description provided for @anyTime.
  ///
  /// In en, this message translates to:
  /// **'Any Time'**
  String get anyTime;

  /// No description provided for @timeSlotMorning.
  ///
  /// In en, this message translates to:
  /// **'Morning (5 AM – 12 PM)'**
  String get timeSlotMorning;

  /// No description provided for @timeSlotAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Afternoon (12 PM – 5 PM)'**
  String get timeSlotAfternoon;

  /// No description provided for @timeSlotEvening.
  ///
  /// In en, this message translates to:
  /// **'Evening (5 PM – 9 PM)'**
  String get timeSlotEvening;

  /// No description provided for @timeSlotNight.
  ///
  /// In en, this message translates to:
  /// **'Night (9 PM – 5 AM)'**
  String get timeSlotNight;

  /// No description provided for @fareRangeSection.
  ///
  /// In en, this message translates to:
  /// **'Fare Range'**
  String get fareRangeSection;

  /// No description provided for @operatorSection.
  ///
  /// In en, this message translates to:
  /// **'Operator'**
  String get operatorSection;

  /// No description provided for @allOperators.
  ///
  /// In en, this message translates to:
  /// **'All Operators'**
  String get allOperators;

  /// No description provided for @applyFilters.
  ///
  /// In en, this message translates to:
  /// **'Apply Filters'**
  String get applyFilters;

  /// No description provided for @sessionExpiredNotice.
  ///
  /// In en, this message translates to:
  /// **'Your previous session is no longer valid. Continuing as guest.'**
  String get sessionExpiredNotice;

  /// No description provided for @emailOrMobileHint.
  ///
  /// In en, this message translates to:
  /// **'Email or Mobile Number'**
  String get emailOrMobileHint;

  /// No description provided for @identifierRequiredError.
  ///
  /// In en, this message translates to:
  /// **'Please enter your email or mobile number.'**
  String get identifierRequiredError;

  /// No description provided for @identifierInvalidError.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email or Bangladesh mobile number.'**
  String get identifierInvalidError;

  /// No description provided for @confirmPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Confirm Password'**
  String get confirmPasswordHint;

  /// No description provided for @confirmPasswordRequiredError.
  ///
  /// In en, this message translates to:
  /// **'Please confirm your password.'**
  String get confirmPasswordRequiredError;

  /// No description provided for @passwordMismatchError.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match.'**
  String get passwordMismatchError;

  /// No description provided for @rememberMeLabel.
  ///
  /// In en, this message translates to:
  /// **'Remember Me'**
  String get rememberMeLabel;

  /// No description provided for @invalidCredentialsError.
  ///
  /// In en, this message translates to:
  /// **'Invalid email/mobile number or password.'**
  String get invalidCredentialsError;

  /// No description provided for @emailAlreadyExistsError.
  ///
  /// In en, this message translates to:
  /// **'An account with this email already exists.'**
  String get emailAlreadyExistsError;

  /// No description provided for @mobileAlreadyExistsError.
  ///
  /// In en, this message translates to:
  /// **'An account with this mobile number already exists.'**
  String get mobileAlreadyExistsError;

  /// No description provided for @accountAlreadyExistsError.
  ///
  /// In en, this message translates to:
  /// **'An account with these details already exists.'**
  String get accountAlreadyExistsError;

  /// No description provided for @registrationSuccessMessage.
  ///
  /// In en, this message translates to:
  /// **'Account created successfully.'**
  String get registrationSuccessMessage;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get logout;

  /// No description provided for @guestUserLabel.
  ///
  /// In en, this message translates to:
  /// **'Guest User'**
  String get guestUserLabel;

  /// No description provided for @guestProfileSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Log in to unlock personal details, saved passengers, ticket exchange, and notifications.'**
  String get guestProfileSubtitle;

  /// No description provided for @appPreferencesTitle.
  ///
  /// In en, this message translates to:
  /// **'App Preferences'**
  String get appPreferencesTitle;

  /// No description provided for @appearanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearanceTitle;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @languageTitle.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageTitle;

  /// No description provided for @accountOnlyFeaturesTitle.
  ///
  /// In en, this message translates to:
  /// **'Account Features'**
  String get accountOnlyFeaturesTitle;

  /// No description provided for @loginRequiredBadge.
  ///
  /// In en, this message translates to:
  /// **'Login Required'**
  String get loginRequiredBadge;

  /// No description provided for @personalInformationTitle.
  ///
  /// In en, this message translates to:
  /// **'Personal Information'**
  String get personalInformationTitle;

  /// No description provided for @savedPassengersTitle.
  ///
  /// In en, this message translates to:
  /// **'Saved Passengers'**
  String get savedPassengersTitle;

  /// No description provided for @accountNotificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Account Notifications'**
  String get accountNotificationsTitle;

  /// No description provided for @accountManagementTitle.
  ///
  /// In en, this message translates to:
  /// **'Account Management'**
  String get accountManagementTitle;

  /// No description provided for @guestTicketLookupTitle.
  ///
  /// In en, this message translates to:
  /// **'Find Your Ticket'**
  String get guestTicketLookupTitle;

  /// No description provided for @guestTicketLookupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your Ticket Number and the Mobile Number used for that ticket.'**
  String get guestTicketLookupSubtitle;

  /// No description provided for @ticketNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Ticket Number'**
  String get ticketNumberLabel;

  /// No description provided for @ticketNumberHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. JTN-2026-0001'**
  String get ticketNumberHint;

  /// No description provided for @ticketNumberRequiredError.
  ///
  /// In en, this message translates to:
  /// **'Please enter your Ticket Number.'**
  String get ticketNumberRequiredError;

  /// No description provided for @lookupTicketButton.
  ///
  /// In en, this message translates to:
  /// **'Find Ticket'**
  String get lookupTicketButton;

  /// No description provided for @lookupTicketLoading.
  ///
  /// In en, this message translates to:
  /// **'Looking up your ticket...'**
  String get lookupTicketLoading;

  /// No description provided for @clearLookupButton.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clearLookupButton;

  /// No description provided for @ticketNotFoundError.
  ///
  /// In en, this message translates to:
  /// **'Ticket not found. Please check your Ticket Number and Mobile Number.'**
  String get ticketNotFoundError;

  /// No description provided for @ticketRevokedExchangedNotice.
  ///
  /// In en, this message translates to:
  /// **'This ticket was exchanged and is no longer valid.'**
  String get ticketRevokedExchangedNotice;

  /// No description provided for @ticketSummaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Ticket Summary'**
  String get ticketSummaryTitle;

  /// No description provided for @bookingNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Booking Reference'**
  String get bookingNumberLabel;

  /// No description provided for @journeyTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Journey Type'**
  String get journeyTypeLabel;

  /// No description provided for @ticketStatusLabel.
  ///
  /// In en, this message translates to:
  /// **'Ticket Status'**
  String get ticketStatusLabel;

  /// No description provided for @passengerNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Passenger'**
  String get passengerNameLabel;

  /// No description provided for @ticketPriceLabel.
  ///
  /// In en, this message translates to:
  /// **'Original Fare'**
  String get ticketPriceLabel;

  /// No description provided for @issuedAtLabel.
  ///
  /// In en, this message translates to:
  /// **'Issued On'**
  String get issuedAtLabel;

  /// No description provided for @journeyLegLabel.
  ///
  /// In en, this message translates to:
  /// **'Leg {order}'**
  String journeyLegLabel(int order);

  /// No description provided for @seatLabel.
  ///
  /// In en, this message translates to:
  /// **'Seat'**
  String get seatLabel;

  /// No description provided for @boardingPointLabel.
  ///
  /// In en, this message translates to:
  /// **'Boarding Point'**
  String get boardingPointLabel;

  /// No description provided for @dropOffPointLabel.
  ///
  /// In en, this message translates to:
  /// **'Drop-off Point'**
  String get dropOffPointLabel;

  /// No description provided for @departureLabel.
  ///
  /// In en, this message translates to:
  /// **'Departure'**
  String get departureLabel;

  /// No description provided for @arrivalLabel.
  ///
  /// In en, this message translates to:
  /// **'Arrival'**
  String get arrivalLabel;

  /// No description provided for @transferPointLabel.
  ///
  /// In en, this message translates to:
  /// **'Transfer Hub'**
  String get transferPointLabel;

  /// No description provided for @ticketStatusIssued.
  ///
  /// In en, this message translates to:
  /// **'Issued'**
  String get ticketStatusIssued;

  /// No description provided for @ticketStatusUsed.
  ///
  /// In en, this message translates to:
  /// **'Used'**
  String get ticketStatusUsed;

  /// No description provided for @ticketStatusPartiallyUsed.
  ///
  /// In en, this message translates to:
  /// **'Partially Used'**
  String get ticketStatusPartiallyUsed;

  /// No description provided for @ticketStatusExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get ticketStatusExpired;

  /// No description provided for @ticketStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get ticketStatusCancelled;

  /// No description provided for @ticketStatusInvalidated.
  ///
  /// In en, this message translates to:
  /// **'Invalidated'**
  String get ticketStatusInvalidated;

  /// No description provided for @ticketStatusRevokedExchanged.
  ///
  /// In en, this message translates to:
  /// **'Exchanged'**
  String get ticketStatusRevokedExchanged;

  /// No description provided for @legStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get legStatusPending;

  /// No description provided for @legStatusBoarded.
  ///
  /// In en, this message translates to:
  /// **'Boarded'**
  String get legStatusBoarded;

  /// No description provided for @legStatusMissed.
  ///
  /// In en, this message translates to:
  /// **'Missed'**
  String get legStatusMissed;

  /// No description provided for @legStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get legStatusCancelled;

  /// No description provided for @legStatusInvalidated.
  ///
  /// In en, this message translates to:
  /// **'Invalidated'**
  String get legStatusInvalidated;

  /// No description provided for @authenticatedMyTicketsTitle.
  ///
  /// In en, this message translates to:
  /// **'Your Tickets'**
  String get authenticatedMyTicketsTitle;

  /// No description provided for @authenticatedMyTicketsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your signed-in ticket history will appear here once booking history is connected in a future phase.'**
  String get authenticatedMyTicketsSubtitle;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @loginRequiredDialogMessage.
  ///
  /// In en, this message translates to:
  /// **'Please log in or create an account to access this feature.'**
  String get loginRequiredDialogMessage;

  /// No description provided for @emptyStateTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get emptyStateTitle;

  /// No description provided for @errorDatabase.
  ///
  /// In en, this message translates to:
  /// **'A local storage error occurred. Please try again.'**
  String get errorDatabase;

  /// No description provided for @errorNotFound.
  ///
  /// In en, this message translates to:
  /// **'The requested item could not be found.'**
  String get errorNotFound;

  /// No description provided for @errorValidation.
  ///
  /// In en, this message translates to:
  /// **'Please check your input and try again.'**
  String get errorValidation;

  /// No description provided for @errorConflict.
  ///
  /// In en, this message translates to:
  /// **'This action conflicts with existing data. Please refresh and try again.'**
  String get errorConflict;

  /// No description provided for @errorHoldExpired.
  ///
  /// In en, this message translates to:
  /// **'Your seat hold has expired. Please select your seats again.'**
  String get errorHoldExpired;

  /// No description provided for @errorNotEligible.
  ///
  /// In en, this message translates to:
  /// **'This item is not eligible for the requested action.'**
  String get errorNotEligible;

  /// No description provided for @errorUnauthorized.
  ///
  /// In en, this message translates to:
  /// **'Please log in to continue.'**
  String get errorUnauthorized;

  /// No description provided for @guestBadge.
  ///
  /// In en, this message translates to:
  /// **'Guest'**
  String get guestBadge;

  /// No description provided for @guestHeroExploreSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Explore JatraNova for a better journey'**
  String get guestHeroExploreSubtitle;

  /// No description provided for @accountAccessTitle.
  ///
  /// In en, this message translates to:
  /// **'Account Access'**
  String get accountAccessTitle;

  /// No description provided for @accountAccessSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to unlock more features'**
  String get accountAccessSubtitle;

  /// No description provided for @appPreferencesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Customize your app experience'**
  String get appPreferencesSubtitle;

  /// No description provided for @supportAndInfoTitle.
  ///
  /// In en, this message translates to:
  /// **'Support & Information'**
  String get supportAndInfoTitle;

  /// No description provided for @supportAndInfoSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Get help and learn more'**
  String get supportAndInfoSubtitle;

  /// No description provided for @demoAccountBadge.
  ///
  /// In en, this message translates to:
  /// **'Demo Account'**
  String get demoAccountBadge;

  /// No description provided for @editProfileTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Profile'**
  String get editProfileTitle;

  /// No description provided for @editProfileSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Update your name, phone, and avatar'**
  String get editProfileSubtitle;

  /// No description provided for @personalInformationSubtitle.
  ///
  /// In en, this message translates to:
  /// **'View your passenger details'**
  String get personalInformationSubtitle;

  /// No description provided for @savedPassengersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage friends & family profiles'**
  String get savedPassengersSubtitle;

  /// No description provided for @myBookingsTitle.
  ///
  /// In en, this message translates to:
  /// **'My Bookings'**
  String get myBookingsTitle;

  /// No description provided for @myBookingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Review your booking history'**
  String get myBookingsSubtitle;

  /// No description provided for @notificationPreferencesTitle.
  ///
  /// In en, this message translates to:
  /// **'Notification Preferences'**
  String get notificationPreferencesTitle;

  /// No description provided for @notificationPreferencesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage local demo alerts'**
  String get notificationPreferencesSubtitle;

  /// No description provided for @accountManagementSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage account and session options'**
  String get accountManagementSubtitle;

  /// No description provided for @helpAndSupportTitle.
  ///
  /// In en, this message translates to:
  /// **'Help & Support'**
  String get helpAndSupportTitle;

  /// No description provided for @aboutJatraNovaTitle.
  ///
  /// In en, this message translates to:
  /// **'About JatraNova'**
  String get aboutJatraNovaTitle;

  /// No description provided for @privacyPolicyTitle.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get privacyPolicyTitle;

  /// No description provided for @logoutConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to logout?'**
  String get logoutConfirmTitle;

  /// No description provided for @logoutConfirmDescription.
  ///
  /// In en, this message translates to:
  /// **'You will need to log in again to access your account. Your theme and language preferences will be kept.'**
  String get logoutConfirmDescription;

  /// No description provided for @selectThemeTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose Theme'**
  String get selectThemeTitle;

  /// No description provided for @selectLanguageTitle.
  ///
  /// In en, this message translates to:
  /// **'Select Language'**
  String get selectLanguageTitle;

  /// No description provided for @englishSubtitle.
  ///
  /// In en, this message translates to:
  /// **'English Language'**
  String get englishSubtitle;

  /// No description provided for @banglaSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Bangla Language'**
  String get banglaSubtitle;

  /// No description provided for @comingSoonBadge.
  ///
  /// In en, this message translates to:
  /// **'Soon'**
  String get comingSoonBadge;

  /// No description provided for @chooseAvatarLabel.
  ///
  /// In en, this message translates to:
  /// **'Choose Avatar'**
  String get chooseAvatarLabel;

  /// No description provided for @avatarInitialsLabel.
  ///
  /// In en, this message translates to:
  /// **'Initials'**
  String get avatarInitialsLabel;

  /// No description provided for @avatarPresetTravelerLabel.
  ///
  /// In en, this message translates to:
  /// **'Traveler'**
  String get avatarPresetTravelerLabel;

  /// No description provided for @avatarPresetCommuterLabel.
  ///
  /// In en, this message translates to:
  /// **'Commuter'**
  String get avatarPresetCommuterLabel;

  /// No description provided for @avatarPresetExplorerLabel.
  ///
  /// In en, this message translates to:
  /// **'Explorer'**
  String get avatarPresetExplorerLabel;

  /// No description provided for @avatarPresetClassicLabel.
  ///
  /// In en, this message translates to:
  /// **'Classic'**
  String get avatarPresetClassicLabel;

  /// No description provided for @emailOptionalLabel.
  ///
  /// In en, this message translates to:
  /// **'Email Address (Optional)'**
  String get emailOptionalLabel;

  /// No description provided for @mobileNumberReadOnlyHint.
  ///
  /// In en, this message translates to:
  /// **'Mobile number cannot be changed here.'**
  String get mobileNumberReadOnlyHint;

  /// No description provided for @saveChangesLabel.
  ///
  /// In en, this message translates to:
  /// **'Save Changes'**
  String get saveChangesLabel;

  /// No description provided for @fullNameTooShortError.
  ///
  /// In en, this message translates to:
  /// **'Full name must be at least 2 characters.'**
  String get fullNameTooShortError;

  /// No description provided for @fullNameTooLongError.
  ///
  /// In en, this message translates to:
  /// **'Full name cannot exceed 80 characters.'**
  String get fullNameTooLongError;

  /// No description provided for @profileUpdateSuccessMessage.
  ///
  /// In en, this message translates to:
  /// **'Profile updated successfully.'**
  String get profileUpdateSuccessMessage;

  /// No description provided for @profileUpdateFailedError.
  ///
  /// In en, this message translates to:
  /// **'Could not update profile. Please try again.'**
  String get profileUpdateFailedError;

  /// No description provided for @notProvidedLabel.
  ///
  /// In en, this message translates to:
  /// **'Not provided'**
  String get notProvidedLabel;

  /// No description provided for @accountTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Account Type'**
  String get accountTypeLabel;

  /// No description provided for @addPassengerTitle.
  ///
  /// In en, this message translates to:
  /// **'Add Passenger'**
  String get addPassengerTitle;

  /// No description provided for @editPassengerTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Passenger'**
  String get editPassengerTitle;

  /// No description provided for @deletePassengerTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Passenger'**
  String get deletePassengerTitle;

  /// No description provided for @editActionLabel.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get editActionLabel;

  /// No description provided for @deleteActionLabel.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get deleteActionLabel;

  /// No description provided for @savePassengerLabel.
  ///
  /// In en, this message translates to:
  /// **'Save Passenger'**
  String get savePassengerLabel;

  /// No description provided for @updatePassengerLabel.
  ///
  /// In en, this message translates to:
  /// **'Update Passenger'**
  String get updatePassengerLabel;

  /// No description provided for @displayNameOptionalLabel.
  ///
  /// In en, this message translates to:
  /// **'Display Name (Optional)'**
  String get displayNameOptionalLabel;

  /// No description provided for @displayNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Rahim Bhai (defaults to Full Name)'**
  String get displayNameHint;

  /// No description provided for @displayNameTooLongError.
  ///
  /// In en, this message translates to:
  /// **'Display name cannot exceed 80 characters.'**
  String get displayNameTooLongError;

  /// No description provided for @mobileNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Mobile Number'**
  String get mobileNumberLabel;

  /// No description provided for @mobileBdHint.
  ///
  /// In en, this message translates to:
  /// **'01XXXXXXXXX'**
  String get mobileBdHint;

  /// No description provided for @relationshipOptionalLabel.
  ///
  /// In en, this message translates to:
  /// **'Relationship (Optional)'**
  String get relationshipOptionalLabel;

  /// No description provided for @relationshipParentLabel.
  ///
  /// In en, this message translates to:
  /// **'Parent'**
  String get relationshipParentLabel;

  /// No description provided for @relationshipSpouseLabel.
  ///
  /// In en, this message translates to:
  /// **'Spouse'**
  String get relationshipSpouseLabel;

  /// No description provided for @relationshipFriendLabel.
  ///
  /// In en, this message translates to:
  /// **'Friend'**
  String get relationshipFriendLabel;

  /// No description provided for @relationshipChildLabel.
  ///
  /// In en, this message translates to:
  /// **'Child'**
  String get relationshipChildLabel;

  /// No description provided for @relationshipSiblingLabel.
  ///
  /// In en, this message translates to:
  /// **'Sibling'**
  String get relationshipSiblingLabel;

  /// No description provided for @relationshipOtherLabel.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get relationshipOtherLabel;

  /// No description provided for @relationshipInvalidError.
  ///
  /// In en, this message translates to:
  /// **'Please select a valid relationship option.'**
  String get relationshipInvalidError;

  /// No description provided for @savedPassengersEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No saved passengers yet'**
  String get savedPassengersEmptyTitle;

  /// No description provided for @savedPassengersEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Save friends or family passenger profiles here for faster multi-seat booking.'**
  String get savedPassengersEmptySubtitle;

  /// No description provided for @savedPassengerAddedMessage.
  ///
  /// In en, this message translates to:
  /// **'Saved passenger added successfully.'**
  String get savedPassengerAddedMessage;

  /// No description provided for @savedPassengerUpdatedMessage.
  ///
  /// In en, this message translates to:
  /// **'Saved passenger updated successfully.'**
  String get savedPassengerUpdatedMessage;

  /// No description provided for @savedPassengerDeletedMessage.
  ///
  /// In en, this message translates to:
  /// **'Saved passenger removed successfully.'**
  String get savedPassengerDeletedMessage;

  /// No description provided for @savedPassengerDuplicateMobileError.
  ///
  /// In en, this message translates to:
  /// **'A saved passenger with this mobile number already exists.'**
  String get savedPassengerDuplicateMobileError;

  /// No description provided for @savedPassengerOwnMobileError.
  ///
  /// In en, this message translates to:
  /// **'You cannot save your own account mobile number as a Friend or Family passenger.'**
  String get savedPassengerOwnMobileError;

  /// No description provided for @savedPassengerNotFoundError.
  ///
  /// In en, this message translates to:
  /// **'This saved passenger could not be found.'**
  String get savedPassengerNotFoundError;

  /// No description provided for @deletePassengerConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String deletePassengerConfirmTitle(String name);

  /// No description provided for @deletePassengerConfirmDescription.
  ///
  /// In en, this message translates to:
  /// **'This removes {name} from your Saved Passengers list. Previously created bookings and tickets keep their original passenger details.'**
  String deletePassengerConfirmDescription(String name);

  /// No description provided for @seatsWithInfantsSummary.
  ///
  /// In en, this message translates to:
  /// **'{seatsLabel} • {infantsLabel}'**
  String seatsWithInfantsSummary(String seatsLabel, String infantsLabel);

  /// No description provided for @busDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Bus Details'**
  String get busDetailsTitle;

  /// No description provided for @connectionDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Connection Details'**
  String get connectionDetailsTitle;

  /// No description provided for @selectSeatsButton.
  ///
  /// In en, this message translates to:
  /// **'Select Seats'**
  String get selectSeatsButton;

  /// No description provided for @operatorVerifiedBadge.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get operatorVerifiedBadge;

  /// No description provided for @journeyDurationLabel.
  ///
  /// In en, this message translates to:
  /// **'Journey Duration'**
  String get journeyDurationLabel;

  /// No description provided for @farePerSeatLabel.
  ///
  /// In en, this message translates to:
  /// **'Fare per Seat'**
  String get farePerSeatLabel;

  /// No description provided for @farePerSeatWithCapacity.
  ///
  /// In en, this message translates to:
  /// **'Fare per Seat ({count, plural, =1{1 Seat} other{{count} Seats}})'**
  String farePerSeatWithCapacity(int count);

  /// No description provided for @facilitiesTitle.
  ///
  /// In en, this message translates to:
  /// **'Facilities'**
  String get facilitiesTitle;

  /// No description provided for @facilityAc.
  ///
  /// In en, this message translates to:
  /// **'AC'**
  String get facilityAc;

  /// No description provided for @facilityWifi.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi'**
  String get facilityWifi;

  /// No description provided for @facilityChargingPoint.
  ///
  /// In en, this message translates to:
  /// **'Charging Point'**
  String get facilityChargingPoint;

  /// No description provided for @facilityWater.
  ///
  /// In en, this message translates to:
  /// **'Drinking Water'**
  String get facilityWater;

  /// No description provided for @facilityRecliningSeat.
  ///
  /// In en, this message translates to:
  /// **'Reclining Seat'**
  String get facilityRecliningSeat;

  /// No description provided for @noFacilitiesListed.
  ///
  /// In en, this message translates to:
  /// **'No facilities listed in demo data.'**
  String get noFacilitiesListed;

  /// No description provided for @cancellationPolicyTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancellation Policy (Demo)'**
  String get cancellationPolicyTitle;

  /// No description provided for @cancellationTier24h.
  ///
  /// In en, this message translates to:
  /// **'24+ hours before departure'**
  String get cancellationTier24h;

  /// No description provided for @cancellationTier6h.
  ///
  /// In en, this message translates to:
  /// **'6–24 hours before departure'**
  String get cancellationTier6h;

  /// No description provided for @cancellationTierUnder6h.
  ///
  /// In en, this message translates to:
  /// **'Under 6 hours before departure'**
  String get cancellationTierUnder6h;

  /// No description provided for @refundPercentageLabel.
  ///
  /// In en, this message translates to:
  /// **'{percent}% Demo Refund'**
  String refundPercentageLabel(int percent);

  /// No description provided for @ticketExchangePolicyTitle.
  ///
  /// In en, this message translates to:
  /// **'Ticket Exchange Policy'**
  String get ticketExchangePolicyTitle;

  /// No description provided for @exchangeEligibleNotice.
  ///
  /// In en, this message translates to:
  /// **'Eligible up to {minutes} minutes before departure (direct tickets only). Split on Original Price: 30% Operator, 50% Exchanger, 20% JatraNova.'**
  String exchangeEligibleNotice(int minutes);

  /// No description provided for @exchangeNotSupportedNotice.
  ///
  /// In en, this message translates to:
  /// **'This operator does not allow Ticket Exchange.'**
  String get exchangeNotSupportedNotice;

  /// No description provided for @connectingNonExchangeableNotice.
  ///
  /// In en, this message translates to:
  /// **'Connecting Journey tickets cannot be exchanged in this demo.'**
  String get connectingNonExchangeableNotice;

  /// No description provided for @legLabel.
  ///
  /// In en, this message translates to:
  /// **'Leg {order}'**
  String legLabel(int order);

  /// No description provided for @transferPointTitle.
  ///
  /// In en, this message translates to:
  /// **'Transfer Hub & Rules'**
  String get transferPointTitle;

  /// No description provided for @transferHubLabel.
  ///
  /// In en, this message translates to:
  /// **'Transfer Hub: {hub}'**
  String transferHubLabel(String hub);

  /// No description provided for @layoverWaitLabel.
  ///
  /// In en, this message translates to:
  /// **'Waiting time: {duration} (allowed {min}–{max} min)'**
  String layoverWaitLabel(String duration, int min, int max);

  /// No description provided for @sameOperatorNotice.
  ///
  /// In en, this message translates to:
  /// **'Both legs are operated by {operator}. Separate seats are selected per leg under one Master Booking.'**
  String sameOperatorNotice(String operator);

  /// No description provided for @totalCombinedFareLabel.
  ///
  /// In en, this message translates to:
  /// **'Combined Fare (per passenger)'**
  String get totalCombinedFareLabel;

  /// No description provided for @demoScheduleDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Demo schedule & fares stored locally for demonstration.'**
  String get demoScheduleDisclaimer;

  /// No description provided for @seatSelectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Seat Selection'**
  String get seatSelectionTitle;

  /// No description provided for @selectSeatsPrompt.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Select 1 Seat} other{Select {count} Seats}}'**
  String selectSeatsPrompt(int count);

  /// No description provided for @selectedSeatsLabel.
  ///
  /// In en, this message translates to:
  /// **'Selected Seats'**
  String get selectedSeatsLabel;

  /// No description provided for @noSeatsSelectedYet.
  ///
  /// In en, this message translates to:
  /// **'None selected yet'**
  String get noSeatsSelectedYet;

  /// No description provided for @legendAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get legendAvailable;

  /// No description provided for @legendSelected.
  ///
  /// In en, this message translates to:
  /// **'Selected'**
  String get legendSelected;

  /// No description provided for @legendBooked.
  ///
  /// In en, this message translates to:
  /// **'Booked'**
  String get legendBooked;

  /// No description provided for @legendBlocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked'**
  String get legendBlocked;

  /// No description provided for @legendHeldByOther.
  ///
  /// In en, this message translates to:
  /// **'Held'**
  String get legendHeldByOther;

  /// No description provided for @legendHeldBySelf.
  ///
  /// In en, this message translates to:
  /// **'Your Hold'**
  String get legendHeldBySelf;

  /// No description provided for @layoutDeckMain.
  ///
  /// In en, this message translates to:
  /// **'Main Deck'**
  String get layoutDeckMain;

  /// No description provided for @layoutDeckLower.
  ///
  /// In en, this message translates to:
  /// **'Lower Deck'**
  String get layoutDeckLower;

  /// No description provided for @layoutDeckUpper.
  ///
  /// In en, this message translates to:
  /// **'Upper Deck'**
  String get layoutDeckUpper;

  /// No description provided for @layoutDriverLabel.
  ///
  /// In en, this message translates to:
  /// **'Driver'**
  String get layoutDriverLabel;

  /// No description provided for @layoutDoorLabel.
  ///
  /// In en, this message translates to:
  /// **'Door'**
  String get layoutDoorLabel;

  /// No description provided for @layoutStairsLabel.
  ///
  /// In en, this message translates to:
  /// **'Stairs'**
  String get layoutStairsLabel;

  /// No description provided for @layoutToiletLabel.
  ///
  /// In en, this message translates to:
  /// **'WC'**
  String get layoutToiletLabel;

  /// No description provided for @layoutAisleLabel.
  ///
  /// In en, this message translates to:
  /// **'Aisle'**
  String get layoutAisleLabel;

  /// No description provided for @holdTimerActiveLabel.
  ///
  /// In en, this message translates to:
  /// **'5-min seat hold active: {time} remaining'**
  String holdTimerActiveLabel(String time);

  /// No description provided for @confirmSeatsHoldButton.
  ///
  /// In en, this message translates to:
  /// **'Confirm Seats & Hold'**
  String get confirmSeatsHoldButton;

  /// No description provided for @releaseHoldButton.
  ///
  /// In en, this message translates to:
  /// **'Release Hold'**
  String get releaseHoldButton;

  /// No description provided for @refreshSeatsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Refresh seat availability'**
  String get refreshSeatsTooltip;

  /// No description provided for @holdAcquiredPassengerPendingNotice.
  ///
  /// In en, this message translates to:
  /// **'Seat hold secured for 5 minutes. Passenger Information & Demo Checkout will be available in the next phase.'**
  String get holdAcquiredPassengerPendingNotice;

  /// No description provided for @seatSelectionCountExceededError.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{You can select at most 1 seat.} other{You can select at most {count} seats.}}'**
  String seatSelectionCountExceededError(int count);

  /// No description provided for @seatSelectionIncompleteError.
  ///
  /// In en, this message translates to:
  /// **'Please select all required seats before continuing.'**
  String get seatSelectionIncompleteError;

  /// No description provided for @seatSelectionConflictError.
  ///
  /// In en, this message translates to:
  /// **'One or more selected seats are no longer available. Availability has been refreshed.'**
  String get seatSelectionConflictError;

  /// No description provided for @seatHoldReleasedMessage.
  ///
  /// In en, this message translates to:
  /// **'Your active seat hold has been released.'**
  String get seatHoldReleasedMessage;

  /// No description provided for @totalFareLabel.
  ///
  /// In en, this message translates to:
  /// **'Total Fare'**
  String get totalFareLabel;

  /// No description provided for @acSleeperLabel.
  ///
  /// In en, this message translates to:
  /// **'AC Sleeper'**
  String get acSleeperLabel;

  /// No description provided for @acBusinessLabel.
  ///
  /// In en, this message translates to:
  /// **'AC Business'**
  String get acBusinessLabel;

  /// No description provided for @passengerDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Passenger Details'**
  String get passengerDetailsTitle;

  /// No description provided for @passengerSlotPrimaryLabel.
  ///
  /// In en, this message translates to:
  /// **'Passenger 1 (Account Holder)'**
  String get passengerSlotPrimaryLabel;

  /// No description provided for @passengerSlotNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Passenger {index}'**
  String passengerSlotNumberLabel(int index);

  /// No description provided for @assignedSeatLabel.
  ///
  /// In en, this message translates to:
  /// **'Seat {seat}'**
  String assignedSeatLabel(String seat);

  /// No description provided for @connectingLegSeatsLabel.
  ///
  /// In en, this message translates to:
  /// **'Leg 1: {leg1Seat} • Leg 2: {leg2Seat}'**
  String connectingLegSeatsLabel(String leg1Seat, String leg2Seat);

  /// No description provided for @accountHolderReadOnlyHelper.
  ///
  /// In en, this message translates to:
  /// **'Prefilled from your profile (read-only). Update in Edit Profile before booking if needed.'**
  String get accountHolderReadOnlyHelper;

  /// No description provided for @selectSavedPassengerLabel.
  ///
  /// In en, this message translates to:
  /// **'Select Saved Passenger'**
  String get selectSavedPassengerLabel;

  /// No description provided for @changeSavedPassengerLabel.
  ///
  /// In en, this message translates to:
  /// **'Change Saved Passenger'**
  String get changeSavedPassengerLabel;

  /// No description provided for @duplicateSavedPassengerError.
  ///
  /// In en, this message translates to:
  /// **'Each seat must be assigned to a different saved passenger.'**
  String get duplicateSavedPassengerError;

  /// No description provided for @passengerInfoRequiredError.
  ///
  /// In en, this message translates to:
  /// **'Please complete all required passenger details before continuing.'**
  String get passengerInfoRequiredError;

  /// No description provided for @savedPassengerSelectionRequiredError.
  ///
  /// In en, this message translates to:
  /// **'Please select a saved passenger for each additional seat.'**
  String get savedPassengerSelectionRequiredError;

  /// No description provided for @authenticatedPassengerMismatchError.
  ///
  /// In en, this message translates to:
  /// **'Passenger 1 details must match your signed-in account profile.'**
  String get authenticatedPassengerMismatchError;

  /// No description provided for @guestSavedPassengerNotAllowedError.
  ///
  /// In en, this message translates to:
  /// **'Guest bookings must use manual passenger details instead of saved profiles.'**
  String get guestSavedPassengerNotAllowedError;

  /// No description provided for @seatHoldExpiredTitle.
  ///
  /// In en, this message translates to:
  /// **'Seat Hold Expired'**
  String get seatHoldExpiredTitle;

  /// No description provided for @selectSeatsAgainButton.
  ///
  /// In en, this message translates to:
  /// **'Select Seats Again'**
  String get selectSeatsAgainButton;

  /// No description provided for @passengerTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Passenger Type'**
  String get passengerTypeLabel;

  /// No description provided for @adultTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Adult'**
  String get adultTypeLabel;

  /// No description provided for @childTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Child'**
  String get childTypeLabel;

  /// No description provided for @infantsNoSeatBadge.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 Infant (No seat required)} other{{count} Infants (No seat required)}}'**
  String infantsNoSeatBadge(int count);

  /// No description provided for @clearSelectionLabel.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clearSelectionLabel;

  /// No description provided for @savedPassengerInUseLabel.
  ///
  /// In en, this message translates to:
  /// **'Already assigned'**
  String get savedPassengerInUseLabel;

  /// No description provided for @savedPassengerSnapshotNote.
  ///
  /// In en, this message translates to:
  /// **'Saved snapshot preserved from your booking draft.'**
  String get savedPassengerSnapshotNote;

  /// No description provided for @seatHoldActiveContinueNotice.
  ///
  /// In en, this message translates to:
  /// **'Your 5-minute seat hold is active. Continue to Passenger Details or release your hold.'**
  String get seatHoldActiveContinueNotice;

  /// No description provided for @continueToPassengerDetailsButton.
  ///
  /// In en, this message translates to:
  /// **'Continue to Passenger Details'**
  String get continueToPassengerDetailsButton;

  /// No description provided for @passengerInfoDraftRestoredNotice.
  ///
  /// In en, this message translates to:
  /// **'Your previously entered passenger details were restored.'**
  String get passengerInfoDraftRestoredNotice;

  /// No description provided for @passengerInfoValidatedNotice.
  ///
  /// In en, this message translates to:
  /// **'Passenger details verified. Booking Review will be available in the next step.'**
  String get passengerInfoValidatedNotice;

  /// No description provided for @unownedSavedPassengerError.
  ///
  /// In en, this message translates to:
  /// **'This saved passenger does not belong to your signed-in account.'**
  String get unownedSavedPassengerError;

  /// No description provided for @guestPassengerHelper.
  ///
  /// In en, this message translates to:
  /// **'Enter passenger details manually for this seat.'**
  String get guestPassengerHelper;

  /// No description provided for @selectPassengerRequiredPrompt.
  ///
  /// In en, this message translates to:
  /// **'Choose a saved passenger from your profile for this seat.'**
  String get selectPassengerRequiredPrompt;

  /// No description provided for @bookingReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Booking Review'**
  String get bookingReviewTitle;

  /// No description provided for @fareBreakdownTitle.
  ///
  /// In en, this message translates to:
  /// **'Fare Breakdown'**
  String get fareBreakdownTitle;

  /// No description provided for @baseFareLabel.
  ///
  /// In en, this message translates to:
  /// **'Base Fare'**
  String get baseFareLabel;

  /// No description provided for @legFareLabel.
  ///
  /// In en, this message translates to:
  /// **'Leg {order} Fare'**
  String legFareLabel(int order);

  /// No description provided for @seatFareMultiplier.
  ///
  /// In en, this message translates to:
  /// **'{seatsLabel} × {unitFare}'**
  String seatFareMultiplier(String seatsLabel, String unitFare);

  /// No description provided for @totalPayableLabel.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get totalPayableLabel;

  /// No description provided for @proceedToPaymentButton.
  ///
  /// In en, this message translates to:
  /// **'Proceed to Payment'**
  String get proceedToPaymentButton;

  /// No description provided for @seatsWithListSummary.
  ///
  /// In en, this message translates to:
  /// **'{seatsLabel} ({seatList})'**
  String seatsWithListSummary(String seatsLabel, String seatList);

  /// No description provided for @directJourneyBadge.
  ///
  /// In en, this message translates to:
  /// **'Direct Journey'**
  String get directJourneyBadge;

  /// No description provided for @bookingReviewConnectingNotice.
  ///
  /// In en, this message translates to:
  /// **'One Master Booking covers both legs under the same operator with separate seats per leg.'**
  String get bookingReviewConnectingNotice;

  /// No description provided for @bookingReviewPaymentPendingNotice.
  ///
  /// In en, this message translates to:
  /// **'Booking reviewed. Demo Payment will be available in the next step.'**
  String get bookingReviewPaymentPendingNotice;

  /// No description provided for @bookingReviewMissingTripDataError.
  ///
  /// In en, this message translates to:
  /// **'Required trip or seat details could not be loaded. Please try again.'**
  String get bookingReviewMissingTripDataError;

  /// No description provided for @bookingReviewInvalidDraftError.
  ///
  /// In en, this message translates to:
  /// **'Booking review data is incomplete or out of sync. Please select your seats again.'**
  String get bookingReviewInvalidDraftError;

  /// No description provided for @demoPaymentTitle.
  ///
  /// In en, this message translates to:
  /// **'Demo Payment'**
  String get demoPaymentTitle;

  /// No description provided for @demoPaymentBannerNotice.
  ///
  /// In en, this message translates to:
  /// **'This is a demo payment. No real money will be charged.'**
  String get demoPaymentBannerNotice;

  /// No description provided for @paymentMethodTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment Method'**
  String get paymentMethodTitle;

  /// No description provided for @paymentMethodMobileBanking.
  ///
  /// In en, this message translates to:
  /// **'Mobile Banking (Demo)'**
  String get paymentMethodMobileBanking;

  /// No description provided for @paymentMethodMobileBankingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Simulated local mobile wallet payment'**
  String get paymentMethodMobileBankingSubtitle;

  /// No description provided for @paymentMethodCard.
  ///
  /// In en, this message translates to:
  /// **'Debit / Credit Card (Demo)'**
  String get paymentMethodCard;

  /// No description provided for @paymentMethodCardSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Simulated card checkout without credentials'**
  String get paymentMethodCardSubtitle;

  /// No description provided for @paymentMethodCashDemo.
  ///
  /// In en, this message translates to:
  /// **'Demo Cash'**
  String get paymentMethodCashDemo;

  /// No description provided for @paymentMethodCashDemoSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Simulated counter/cash payment confirmation'**
  String get paymentMethodCashDemoSubtitle;

  /// No description provided for @demoOutcomeSelectorTitle.
  ///
  /// In en, this message translates to:
  /// **'Demo Simulation Outcome'**
  String get demoOutcomeSelectorTitle;

  /// No description provided for @demoOutcomeSuccess.
  ///
  /// In en, this message translates to:
  /// **'Success'**
  String get demoOutcomeSuccess;

  /// No description provided for @demoOutcomeFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get demoOutcomeFailed;

  /// No description provided for @demoOutcomeCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get demoOutcomeCancelled;

  /// No description provided for @paymentSummaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment Summary'**
  String get paymentSummaryTitle;

  /// No description provided for @totalAmountLabel.
  ///
  /// In en, this message translates to:
  /// **'Total Amount'**
  String get totalAmountLabel;

  /// No description provided for @confirmDemoPaymentButton.
  ///
  /// In en, this message translates to:
  /// **'Confirm Demo Payment'**
  String get confirmDemoPaymentButton;

  /// No description provided for @cancelPaymentButton.
  ///
  /// In en, this message translates to:
  /// **'Cancel Payment'**
  String get cancelPaymentButton;

  /// No description provided for @paymentProcessingTitle.
  ///
  /// In en, this message translates to:
  /// **'Processing'**
  String get paymentProcessingTitle;

  /// No description provided for @processingYourPaymentTitle.
  ///
  /// In en, this message translates to:
  /// **'Processing Your Payment...'**
  String get processingYourPaymentTitle;

  /// No description provided for @processingYourPaymentSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Please wait while we confirm your booking locally.'**
  String get processingYourPaymentSubtitle;

  /// No description provided for @processingStepValidatingPayment.
  ///
  /// In en, this message translates to:
  /// **'Validating Demo Payment'**
  String get processingStepValidatingPayment;

  /// No description provided for @processingStepCreatingBooking.
  ///
  /// In en, this message translates to:
  /// **'Creating Booking'**
  String get processingStepCreatingBooking;

  /// No description provided for @processingStepIssuingTickets.
  ///
  /// In en, this message translates to:
  /// **'Issuing Tickets & Confirmation'**
  String get processingStepIssuingTickets;

  /// No description provided for @paymentSuccessfulTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment Successful!'**
  String get paymentSuccessfulTitle;

  /// No description provided for @paymentSuccessfulSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your booking has been confirmed successfully.'**
  String get paymentSuccessfulSubtitle;

  /// No description provided for @bookingIdLabel.
  ///
  /// In en, this message translates to:
  /// **'Booking ID'**
  String get bookingIdLabel;

  /// No description provided for @journeyDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Journey Details'**
  String get journeyDetailsTitle;

  /// No description provided for @issuedTicketNumbersTitle.
  ///
  /// In en, this message translates to:
  /// **'Issued Ticket Numbers'**
  String get issuedTicketNumbersTitle;

  /// No description provided for @guestLookupHintNotice.
  ///
  /// In en, this message translates to:
  /// **'Save your Ticket Number and Mobile Number to find your ticket anytime in My Tickets.'**
  String get guestLookupHintNotice;

  /// No description provided for @eTicketViewerPendingNotice.
  ///
  /// In en, this message translates to:
  /// **'Your tickets and encrypted QR tokens are saved. Full E-Ticket QR & PDF viewer will be available in the next step.'**
  String get eTicketViewerPendingNotice;

  /// No description provided for @goToMyTicketsButton.
  ///
  /// In en, this message translates to:
  /// **'Go to My Tickets'**
  String get goToMyTicketsButton;

  /// No description provided for @backToHomeButton.
  ///
  /// In en, this message translates to:
  /// **'Back to Home'**
  String get backToHomeButton;

  /// No description provided for @bookingFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Booking Failed'**
  String get bookingFailedTitle;

  /// No description provided for @paymentFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment Failed!'**
  String get paymentFailedTitle;

  /// No description provided for @paymentCancelledTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment Cancelled'**
  String get paymentCancelledTitle;

  /// No description provided for @paymentFailedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your demo payment did not succeed. Please try again.'**
  String get paymentFailedSubtitle;

  /// No description provided for @paymentCancelledSubtitle.
  ///
  /// In en, this message translates to:
  /// **'You cancelled the demo payment. No booking or ticket was confirmed.'**
  String get paymentCancelledSubtitle;

  /// No description provided for @paymentFailedDetailBanner.
  ///
  /// In en, this message translates to:
  /// **'Error: Simulated payment failure. Your seat hold remains unchanged if still within the 5-minute window.'**
  String get paymentFailedDetailBanner;

  /// No description provided for @paymentCancelledDetailBanner.
  ///
  /// In en, this message translates to:
  /// **'Cancelled: No charges were made and no tickets were issued.'**
  String get paymentCancelledDetailBanner;

  /// No description provided for @paymentAmountMismatchError.
  ///
  /// In en, this message translates to:
  /// **'Payable amount changed. Please review your booking again.'**
  String get paymentAmountMismatchError;

  /// No description provided for @paymentIdempotencyConflictError.
  ///
  /// In en, this message translates to:
  /// **'This payment request conflicts with an earlier payment attempt.'**
  String get paymentIdempotencyConflictError;

  /// No description provided for @tryAgainButton.
  ///
  /// In en, this message translates to:
  /// **'Try Again'**
  String get tryAgainButton;

  /// No description provided for @goToHomeButton.
  ///
  /// In en, this message translates to:
  /// **'Go to Home'**
  String get goToHomeButton;

  /// No description provided for @demoPaymentInvalidArgsError.
  ///
  /// In en, this message translates to:
  /// **'Payment session data is incomplete. Please return to Seat Selection.'**
  String get demoPaymentInvalidArgsError;

  /// No description provided for @bookingNotificationConfirmedTitle.
  ///
  /// In en, this message translates to:
  /// **'Booking Confirmed'**
  String get bookingNotificationConfirmedTitle;

  /// No description provided for @bookingNotificationConfirmedBody.
  ///
  /// In en, this message translates to:
  /// **'Your demo booking {bookingNumber} is confirmed with {count, plural, =1{1 ticket} other{{count} tickets}}.'**
  String bookingNotificationConfirmedBody(Object bookingNumber, num count);

  /// No description provided for @eTicketTitle.
  ///
  /// In en, this message translates to:
  /// **'E-Ticket'**
  String get eTicketTitle;

  /// No description provided for @viewETicketButton.
  ///
  /// In en, this message translates to:
  /// **'View E-Ticket'**
  String get viewETicketButton;

  /// No description provided for @showQrToBusStaffNotice.
  ///
  /// In en, this message translates to:
  /// **'Show this QR code to the bus staff during boarding.'**
  String get showQrToBusStaffNotice;

  /// No description provided for @haveASafeJourneyBanner.
  ///
  /// In en, this message translates to:
  /// **'Have a Safe Journey with JatraNova!'**
  String get haveASafeJourneyBanner;

  /// No description provided for @downloadTicketButton.
  ///
  /// In en, this message translates to:
  /// **'Download Ticket'**
  String get downloadTicketButton;

  /// No description provided for @downloadPdfButton.
  ///
  /// In en, this message translates to:
  /// **'Download PDF'**
  String get downloadPdfButton;

  /// No description provided for @shareTicketTooltip.
  ///
  /// In en, this message translates to:
  /// **'Share Ticket PDF'**
  String get shareTicketTooltip;

  /// No description provided for @qrCodeSemanticLabel.
  ///
  /// In en, this message translates to:
  /// **'Boarding QR code for this ticket. Show to bus staff for verification.'**
  String get qrCodeSemanticLabel;

  /// No description provided for @qrUnavailableTitle.
  ///
  /// In en, this message translates to:
  /// **'QR Code Unavailable'**
  String get qrUnavailableTitle;

  /// No description provided for @qrRevokedOrMissingMessage.
  ///
  /// In en, this message translates to:
  /// **'This ticket no longer has an active QR code and cannot be used for boarding.'**
  String get qrRevokedOrMissingMessage;

  /// No description provided for @qrDecryptFailedMessage.
  ///
  /// In en, this message translates to:
  /// **'Unable to decrypt this ticket\'s local QR code on this device. No replacement token was generated.'**
  String get qrDecryptFailedMessage;

  /// No description provided for @qrNotEligibleStatusMessage.
  ///
  /// In en, this message translates to:
  /// **'An active boarding QR code is only shown for confirmed, valid issued tickets.'**
  String get qrNotEligibleStatusMessage;

  /// No description provided for @ticketAccessDeniedError.
  ///
  /// In en, this message translates to:
  /// **'You do not have permission to view this ticket.'**
  String get ticketAccessDeniedError;

  /// No description provided for @ticketNotFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'Ticket Not Found'**
  String get ticketNotFoundTitle;

  /// No description provided for @ticketNotFoundSubtitle.
  ///
  /// In en, this message translates to:
  /// **'We could not find a matching ticket record on this device.'**
  String get ticketNotFoundSubtitle;

  /// No description provided for @pdfExportSuccessNotice.
  ///
  /// In en, this message translates to:
  /// **'E-Ticket PDF saved locally: {filePath}'**
  String pdfExportSuccessNotice(String filePath);

  /// No description provided for @pdfExportFailedError.
  ///
  /// In en, this message translates to:
  /// **'Could not export E-Ticket PDF locally. Please try again.'**
  String get pdfExportFailedError;

  /// No description provided for @pdfShareUnavailableNotice.
  ///
  /// In en, this message translates to:
  /// **'E-Ticket PDF saved to {filePath}. OS share sheet is unavailable without share_plus.'**
  String pdfShareUnavailableNotice(String filePath);

  /// No description provided for @bookingCopiedNotice.
  ///
  /// In en, this message translates to:
  /// **'Booking ID copied to clipboard'**
  String get bookingCopiedNotice;

  /// No description provided for @copyBookingIdTooltip.
  ///
  /// In en, this message translates to:
  /// **'Copy Booking ID'**
  String get copyBookingIdTooltip;

  /// No description provided for @demoTicketNotice.
  ///
  /// In en, this message translates to:
  /// **'Demo E-Ticket (Local Offline Data)'**
  String get demoTicketNotice;

  /// No description provided for @eTicketPerPassengerNote.
  ///
  /// In en, this message translates to:
  /// **'1 Master E-Ticket per seat-occupying passenger'**
  String get eTicketPerPassengerNote;

  /// No description provided for @pdfAsciiFallbackNote.
  ///
  /// In en, this message translates to:
  /// **'Note: Exported PDF uses English ASCII text where Bangla font embedding is unavailable.'**
  String get pdfAsciiFallbackNote;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['bn', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'bn':
      return AppLocalizationsBn();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
