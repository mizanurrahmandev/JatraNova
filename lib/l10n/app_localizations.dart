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
  /// **'Transit\nJourney'**
  String get connectingJourney;

  /// No description provided for @connectingJourneyDesc.
  ///
  /// In en, this message translates to:
  /// **'Same-operator transfer point'**
  String get connectingJourneyDesc;

  /// No description provided for @ticketHandover.
  ///
  /// In en, this message translates to:
  /// **'Ticket\nFlex'**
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
  /// **'Transit Journey'**
  String get connectingJourneyPlaceholderTitle;

  /// No description provided for @handoverPlaceholderTitle.
  ///
  /// In en, this message translates to:
  /// **'Ticket Flex'**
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
  /// **'Transit'**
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

  /// No description provided for @noDirectBusesTitle.
  ///
  /// In en, this message translates to:
  /// **'No Direct Buses Available'**
  String get noDirectBusesTitle;

  /// No description provided for @noDirectBusesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'There are no direct buses available for this route. You can check whether a Transit Journey is available instead.'**
  String get noDirectBusesSubtitle;

  /// No description provided for @findTransitJourneyCta.
  ///
  /// In en, this message translates to:
  /// **'Find Transit Journey'**
  String get findTransitJourneyCta;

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
  /// **'Transit'**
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
  /// **'Log in to unlock personal details, saved passengers, Ticket Flex, and notifications.'**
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
  /// **'Transfer Point'**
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
  /// **'Transit Details'**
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
  /// **'Ticket Flex Policy'**
  String get ticketExchangePolicyTitle;

  /// No description provided for @exchangeEligibleNotice.
  ///
  /// In en, this message translates to:
  /// **'Eligible for Ticket Flex up to {minutes} minutes before departure (direct tickets only). Split on Original Price: 30% Operator, 50% Exchanger, 20% JatraNova.'**
  String exchangeEligibleNotice(int minutes);

  /// No description provided for @exchangeNotSupportedNotice.
  ///
  /// In en, this message translates to:
  /// **'This operator does not allow Ticket Flex.'**
  String get exchangeNotSupportedNotice;

  /// No description provided for @connectingNonExchangeableNotice.
  ///
  /// In en, this message translates to:
  /// **'Transit Journey tickets cannot use Ticket Flex in this demo.'**
  String get connectingNonExchangeableNotice;

  /// No description provided for @legLabel.
  ///
  /// In en, this message translates to:
  /// **'Leg {order}'**
  String legLabel(int order);

  /// No description provided for @transferPointTitle.
  ///
  /// In en, this message translates to:
  /// **'Transfer Point & Rules'**
  String get transferPointTitle;

  /// No description provided for @transferHubLabel.
  ///
  /// In en, this message translates to:
  /// **'Transfer Point: {hub}'**
  String transferHubLabel(String hub);

  /// No description provided for @layoverWaitLabel.
  ///
  /// In en, this message translates to:
  /// **'Transit waiting time: {duration} (allowed {min}–{max} min)'**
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
  /// **'One Master Booking covers both Transit legs under the same operator with separate seats per leg.'**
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

  /// No description provided for @myTicketsFilterUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get myTicketsFilterUpcoming;

  /// No description provided for @myTicketsFilterCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get myTicketsFilterCompleted;

  /// No description provided for @myTicketsFilterHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get myTicketsFilterHistory;

  /// No description provided for @myTicketsViewTicketButton.
  ///
  /// In en, this message translates to:
  /// **'View Ticket'**
  String get myTicketsViewTicketButton;

  /// No description provided for @myTicketsEmptyAllTitle.
  ///
  /// In en, this message translates to:
  /// **'No Tickets Found'**
  String get myTicketsEmptyAllTitle;

  /// No description provided for @myTicketsEmptyAllSubtitle.
  ///
  /// In en, this message translates to:
  /// **'You haven\'t booked any tickets yet.'**
  String get myTicketsEmptyAllSubtitle;

  /// No description provided for @myTicketsEmptyUpcomingTitle.
  ///
  /// In en, this message translates to:
  /// **'No Upcoming Tickets'**
  String get myTicketsEmptyUpcomingTitle;

  /// No description provided for @myTicketsEmptyUpcomingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your upcoming bus journeys will appear here.'**
  String get myTicketsEmptyUpcomingSubtitle;

  /// No description provided for @myTicketsEmptyCompletedTitle.
  ///
  /// In en, this message translates to:
  /// **'No Completed Tickets'**
  String get myTicketsEmptyCompletedTitle;

  /// No description provided for @myTicketsEmptyCompletedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your completed bus journeys will appear here.'**
  String get myTicketsEmptyCompletedSubtitle;

  /// No description provided for @myTicketsEmptyHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'No Ticket History'**
  String get myTicketsEmptyHistoryTitle;

  /// No description provided for @myTicketsEmptyHistorySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Completed, cancelled, expired, or Ticket Flex tickets will appear here.'**
  String get myTicketsEmptyHistorySubtitle;

  /// No description provided for @myTicketsRefreshTooltip.
  ///
  /// In en, this message translates to:
  /// **'Refresh tickets'**
  String get myTicketsRefreshTooltip;

  /// No description provided for @myTicketsRefreshButton.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get myTicketsRefreshButton;

  /// No description provided for @myTicketsSeatsValue.
  ///
  /// In en, this message translates to:
  /// **'Seats: {seats}'**
  String myTicketsSeatsValue(String seats);

  /// No description provided for @myTicketsTransferHubNote.
  ///
  /// In en, this message translates to:
  /// **'Transfer at {hub} ({minutes} min)'**
  String myTicketsTransferHubNote(String hub, int minutes);

  /// No description provided for @myTicketsTransferHubOnlyNote.
  ///
  /// In en, this message translates to:
  /// **'Transfer at {hub}'**
  String myTicketsTransferHubOnlyNote(String hub);

  /// No description provided for @myTicketsTicketFlexRevokedStatus.
  ///
  /// In en, this message translates to:
  /// **'Revoked (Ticket Flex)'**
  String get myTicketsTicketFlexRevokedStatus;

  /// No description provided for @myTicketsActiveQrAvailableLabel.
  ///
  /// In en, this message translates to:
  /// **'QR Ready'**
  String get myTicketsActiveQrAvailableLabel;

  /// No description provided for @myTicketsNoActiveQrLabel.
  ///
  /// In en, this message translates to:
  /// **'QR Inactive'**
  String get myTicketsNoActiveQrLabel;

  /// No description provided for @myTicketsDemoDataNote.
  ///
  /// In en, this message translates to:
  /// **'Demo tickets stored locally on device'**
  String get myTicketsDemoDataNote;

  /// No description provided for @myTicketsFilterTabSemantic.
  ///
  /// In en, this message translates to:
  /// **'{filter} tickets filter'**
  String myTicketsFilterTabSemantic(String filter);

  /// No description provided for @ticketDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Ticket Details'**
  String get ticketDetailsTitle;

  /// No description provided for @copyTicketNumberTooltip.
  ///
  /// In en, this message translates to:
  /// **'Copy Ticket Number'**
  String get copyTicketNumberTooltip;

  /// No description provided for @ticketNumberCopiedNotice.
  ///
  /// In en, this message translates to:
  /// **'Ticket number copied to clipboard'**
  String get ticketNumberCopiedNotice;

  /// No description provided for @ticketDetailsOperatorCoachTitle.
  ///
  /// In en, this message translates to:
  /// **'Bus & Operator'**
  String get ticketDetailsOperatorCoachTitle;

  /// No description provided for @ticketDetailsPassengerInfoTitle.
  ///
  /// In en, this message translates to:
  /// **'Passenger Information'**
  String get ticketDetailsPassengerInfoTitle;

  /// No description provided for @ticketDetailsEmailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get ticketDetailsEmailLabel;

  /// No description provided for @ticketDetailsBookingStatusLabel.
  ///
  /// In en, this message translates to:
  /// **'Booking Status'**
  String get ticketDetailsBookingStatusLabel;

  /// No description provided for @ticketDetailsPaymentStatusLabel.
  ///
  /// In en, this message translates to:
  /// **'Payment Status'**
  String get ticketDetailsPaymentStatusLabel;

  /// No description provided for @ticketDetailsPaymentAttemptLabel.
  ///
  /// In en, this message translates to:
  /// **'Demo Payment Attempt'**
  String get ticketDetailsPaymentAttemptLabel;

  /// No description provided for @ticketDetailsPaidAtLabel.
  ///
  /// In en, this message translates to:
  /// **'Paid At'**
  String get ticketDetailsPaidAtLabel;

  /// No description provided for @ticketDetailsBookedAtLabel.
  ///
  /// In en, this message translates to:
  /// **'Booked At'**
  String get ticketDetailsBookedAtLabel;

  /// No description provided for @ticketDetailsBookingTotalLabel.
  ///
  /// In en, this message translates to:
  /// **'Booking Total'**
  String get ticketDetailsBookingTotalLabel;

  /// No description provided for @ticketDetailsRefundInfoTitle.
  ///
  /// In en, this message translates to:
  /// **'Refund Summary'**
  String get ticketDetailsRefundInfoTitle;

  /// No description provided for @ticketDetailsRefundAmountLabel.
  ///
  /// In en, this message translates to:
  /// **'Refund Amount ({percent}%)'**
  String ticketDetailsRefundAmountLabel(int percent);

  /// No description provided for @ticketDetailsRefundStatusLabel.
  ///
  /// In en, this message translates to:
  /// **'Refund Status'**
  String get ticketDetailsRefundStatusLabel;

  /// No description provided for @ticketDetailsCancelledAtLabel.
  ///
  /// In en, this message translates to:
  /// **'Cancelled At'**
  String get ticketDetailsCancelledAtLabel;

  /// No description provided for @ticketDetailsCancelReasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get ticketDetailsCancelReasonLabel;

  /// No description provided for @ticketDetailsTicketFlexStatusLabel.
  ///
  /// In en, this message translates to:
  /// **'Ticket Flex'**
  String get ticketDetailsTicketFlexStatusLabel;

  /// No description provided for @ticketDetailsFlexNone.
  ///
  /// In en, this message translates to:
  /// **'Not requested'**
  String get ticketDetailsFlexNone;

  /// No description provided for @ticketDetailsFlexPending.
  ///
  /// In en, this message translates to:
  /// **'Ticket Flex Pending'**
  String get ticketDetailsFlexPending;

  /// No description provided for @ticketDetailsFlexApproved.
  ///
  /// In en, this message translates to:
  /// **'Ticket Flex Approved'**
  String get ticketDetailsFlexApproved;

  /// No description provided for @ticketDetailsFlexRejected.
  ///
  /// In en, this message translates to:
  /// **'Ticket Flex Rejected'**
  String get ticketDetailsFlexRejected;

  /// No description provided for @ticketDetailsFlexCancelled.
  ///
  /// In en, this message translates to:
  /// **'Ticket Flex Cancelled'**
  String get ticketDetailsFlexCancelled;

  /// No description provided for @ticketDetailsFlexDeclined.
  ///
  /// In en, this message translates to:
  /// **'Ticket Flex Declined'**
  String get ticketDetailsFlexDeclined;

  /// No description provided for @ticketDetailsFlexCompleted.
  ///
  /// In en, this message translates to:
  /// **'Ticket Flex Completed'**
  String get ticketDetailsFlexCompleted;

  /// No description provided for @ticketDetailsBookingStatusConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get ticketDetailsBookingStatusConfirmed;

  /// No description provided for @ticketDetailsBookingStatusPartiallyCancelled.
  ///
  /// In en, this message translates to:
  /// **'Partially Cancelled'**
  String get ticketDetailsBookingStatusPartiallyCancelled;

  /// No description provided for @ticketDetailsBookingStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get ticketDetailsBookingStatusCancelled;

  /// No description provided for @ticketDetailsBookingStatusPendingPayment.
  ///
  /// In en, this message translates to:
  /// **'Pending Payment'**
  String get ticketDetailsBookingStatusPendingPayment;

  /// No description provided for @ticketDetailsBookingStatusPaymentFailed.
  ///
  /// In en, this message translates to:
  /// **'Payment Failed'**
  String get ticketDetailsBookingStatusPaymentFailed;

  /// No description provided for @ticketDetailsBookingStatusPaymentCancelled.
  ///
  /// In en, this message translates to:
  /// **'Payment Cancelled'**
  String get ticketDetailsBookingStatusPaymentCancelled;

  /// No description provided for @ticketDetailsPaymentStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get ticketDetailsPaymentStatusPending;

  /// No description provided for @ticketDetailsPaymentStatusPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid (Demo)'**
  String get ticketDetailsPaymentStatusPaid;

  /// No description provided for @ticketDetailsPaymentStatusPartiallyRefundedDemo.
  ///
  /// In en, this message translates to:
  /// **'Partially Refunded (Demo)'**
  String get ticketDetailsPaymentStatusPartiallyRefundedDemo;

  /// No description provided for @ticketDetailsPaymentStatusRefundedDemo.
  ///
  /// In en, this message translates to:
  /// **'Refunded (Demo)'**
  String get ticketDetailsPaymentStatusRefundedDemo;

  /// No description provided for @ticketDetailsAttemptStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get ticketDetailsAttemptStatusPending;

  /// No description provided for @ticketDetailsAttemptStatusSuccess.
  ///
  /// In en, this message translates to:
  /// **'Success (Demo)'**
  String get ticketDetailsAttemptStatusSuccess;

  /// No description provided for @ticketDetailsAttemptStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get ticketDetailsAttemptStatusFailed;

  /// No description provided for @ticketDetailsAttemptStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get ticketDetailsAttemptStatusCancelled;

  /// No description provided for @ticketDetailsRefundStatusPendingDemo.
  ///
  /// In en, this message translates to:
  /// **'Refund Pending (Demo)'**
  String get ticketDetailsRefundStatusPendingDemo;

  /// No description provided for @ticketDetailsRefundStatusCompletedDemo.
  ///
  /// In en, this message translates to:
  /// **'Refund Completed (Demo)'**
  String get ticketDetailsRefundStatusCompletedDemo;

  /// No description provided for @ticketDetailsRefundStatusNone.
  ///
  /// In en, this message translates to:
  /// **'No Refund Applicable'**
  String get ticketDetailsRefundStatusNone;

  /// No description provided for @ticketDetailsRevokedNeutralTitle.
  ///
  /// In en, this message translates to:
  /// **'Ticket No Longer Active'**
  String get ticketDetailsRevokedNeutralTitle;

  /// No description provided for @ticketDetailsRevokedNeutralMessage.
  ///
  /// In en, this message translates to:
  /// **'This ticket is no longer active under Ticket Flex. Private handover details and QR access are unavailable.'**
  String get ticketDetailsRevokedNeutralMessage;

  /// No description provided for @ticketDetailsSignInRequiredSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to view your saved ticket details, or look up a guest ticket from My Tickets.'**
  String get ticketDetailsSignInRequiredSubtitle;

  /// No description provided for @ticketDetailsConnectingLegSeat.
  ///
  /// In en, this message translates to:
  /// **'Leg {order}: {seat}'**
  String ticketDetailsConnectingLegSeat(int order, String seat);

  /// No description provided for @ticketDetailsTransferSummary.
  ///
  /// In en, this message translates to:
  /// **'Transfer Point: {hub}'**
  String ticketDetailsTransferSummary(String hub);

  /// No description provided for @ticketDetailsViewDetailsButton.
  ///
  /// In en, this message translates to:
  /// **'View Details'**
  String get ticketDetailsViewDetailsButton;

  /// No description provided for @ticketDetailsQrUnavailableHint.
  ///
  /// In en, this message translates to:
  /// **'Boarding QR code is inactive for this ticket status.'**
  String get ticketDetailsQrUnavailableHint;

  /// No description provided for @ticketDetailsShareSemantic.
  ///
  /// In en, this message translates to:
  /// **'Export and share ticket PDF'**
  String get ticketDetailsShareSemantic;

  /// No description provided for @bookingHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Booking History'**
  String get bookingHistoryTitle;

  /// No description provided for @bookingHistoryFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get bookingHistoryFilterAll;

  /// No description provided for @bookingHistoryFilterTicketFlex.
  ///
  /// In en, this message translates to:
  /// **'Ticket Flex'**
  String get bookingHistoryFilterTicketFlex;

  /// No description provided for @bookingHistoryFilterSemantic.
  ///
  /// In en, this message translates to:
  /// **'{filter} booking history filter'**
  String bookingHistoryFilterSemantic(String filter);

  /// No description provided for @bookingHistoryOtherStatus.
  ///
  /// In en, this message translates to:
  /// **'Past Record'**
  String get bookingHistoryOtherStatus;

  /// No description provided for @bookingHistoryNoEligibleTicketTitle.
  ///
  /// In en, this message translates to:
  /// **'Ticket Details Unavailable'**
  String get bookingHistoryNoEligibleTicketTitle;

  /// No description provided for @bookingHistoryNoEligibleTicketMessage.
  ///
  /// In en, this message translates to:
  /// **'This booking does not have an issued ticket to view (for example, an incomplete demo payment attempt).'**
  String get bookingHistoryNoEligibleTicketMessage;

  /// No description provided for @bookingHistoryEmptyAllTitle.
  ///
  /// In en, this message translates to:
  /// **'No Bookings Yet'**
  String get bookingHistoryEmptyAllTitle;

  /// No description provided for @bookingHistoryEmptyAllSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your past and upcoming bus bookings will appear here.'**
  String get bookingHistoryEmptyAllSubtitle;

  /// No description provided for @bookingHistoryEmptyCancelledTitle.
  ///
  /// In en, this message translates to:
  /// **'No Cancelled Bookings'**
  String get bookingHistoryEmptyCancelledTitle;

  /// No description provided for @bookingHistoryEmptyCancelledSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Cancelled bookings and refund summaries will appear here.'**
  String get bookingHistoryEmptyCancelledSubtitle;

  /// No description provided for @bookingHistoryEmptyTicketFlexTitle.
  ///
  /// In en, this message translates to:
  /// **'No Ticket Flex Activity'**
  String get bookingHistoryEmptyTicketFlexTitle;

  /// No description provided for @bookingHistoryEmptyTicketFlexSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Bookings with Ticket Flex requests or transfers will appear here.'**
  String get bookingHistoryEmptyTicketFlexSubtitle;

  /// No description provided for @bookingHistorySignInSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to view your authenticated booking history.'**
  String get bookingHistorySignInSubtitle;

  /// No description provided for @bookingHistoryDemoDataNote.
  ///
  /// In en, this message translates to:
  /// **'Demo booking history stored locally on device'**
  String get bookingHistoryDemoDataNote;

  /// No description provided for @bookingHistoryRefreshTooltip.
  ///
  /// In en, this message translates to:
  /// **'Refresh booking history'**
  String get bookingHistoryRefreshTooltip;

  /// No description provided for @bookingHistoryCloseButton.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get bookingHistoryCloseButton;

  /// No description provided for @ticketDetailsCancelTicketButton.
  ///
  /// In en, this message translates to:
  /// **'Cancel Ticket'**
  String get ticketDetailsCancelTicketButton;

  /// No description provided for @ticketDetailsViewRefundStatusButton.
  ///
  /// In en, this message translates to:
  /// **'View Refund Status'**
  String get ticketDetailsViewRefundStatusButton;

  /// No description provided for @cancelTicketTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel Ticket'**
  String get cancelTicketTitle;

  /// No description provided for @cancelTicketHeading.
  ///
  /// In en, this message translates to:
  /// **'Are you sure to cancel this ticket?'**
  String get cancelTicketHeading;

  /// No description provided for @cancelTicketSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Refund eligibility is calculated from your Leg 1 departure cutoff using the operator\'s demo policy.'**
  String get cancelTicketSubtitle;

  /// No description provided for @cancelTicketRefundAmountTitle.
  ///
  /// In en, this message translates to:
  /// **'Estimated Demo Refund'**
  String get cancelTicketRefundAmountTitle;

  /// No description provided for @cancelTicketRefundPercentOfFare.
  ///
  /// In en, this message translates to:
  /// **'{percent}% of original ticket fare'**
  String cancelTicketRefundPercentOfFare(int percent);

  /// No description provided for @cancelTicketZeroRefundTitle.
  ///
  /// In en, this message translates to:
  /// **'0% Refund Tier'**
  String get cancelTicketZeroRefundTitle;

  /// No description provided for @cancelTicketZeroRefundNotice.
  ///
  /// In en, this message translates to:
  /// **'Departure is under 6 hours away. Cancelling now records no refund applicable (৳ 0) in demo data.'**
  String get cancelTicketZeroRefundNotice;

  /// No description provided for @cancelTicketReasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Reason (Optional)'**
  String get cancelTicketReasonLabel;

  /// No description provided for @cancelTicketReasonHint.
  ///
  /// In en, this message translates to:
  /// **'Share why you are cancelling (up to {max} characters)'**
  String cancelTicketReasonHint(int max);

  /// No description provided for @cancelTicketConfirmButton.
  ///
  /// In en, this message translates to:
  /// **'Confirm Cancel'**
  String get cancelTicketConfirmButton;

  /// No description provided for @cancelTicketGoBackButton.
  ///
  /// In en, this message translates to:
  /// **'Go Back'**
  String get cancelTicketGoBackButton;

  /// No description provided for @cancelTicketConnectingNotice.
  ///
  /// In en, this message translates to:
  /// **'This is a Transit Journey ticket. Cancelling will cancel both legs of this passenger\'s Master E-Ticket together while other passengers remain unaffected.'**
  String get cancelTicketConnectingNotice;

  /// No description provided for @cancelTicketCutoffLabel.
  ///
  /// In en, this message translates to:
  /// **'Leg 1 Departure Cutoff'**
  String get cancelTicketCutoffLabel;

  /// No description provided for @cancelTicketOriginalFareLabel.
  ///
  /// In en, this message translates to:
  /// **'Original Ticket Fare'**
  String get cancelTicketOriginalFareLabel;

  /// No description provided for @cancelTicketDemoDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Demo only: Refund amounts and statuses are stored locally on this device. No real bank or payment gateway refund is processed.'**
  String get cancelTicketDemoDisclaimer;

  /// No description provided for @cancelTicketDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel Ticket?'**
  String get cancelTicketDialogTitle;

  /// No description provided for @cancelTicketDialogMessage.
  ///
  /// In en, this message translates to:
  /// **'This permanently cancels this passenger ticket, revokes its boarding QR code, and cannot be undone.'**
  String get cancelTicketDialogMessage;

  /// No description provided for @cancelTicketDialogRefundNote.
  ///
  /// In en, this message translates to:
  /// **'Demo refund to be recorded: {amount} ({percent}%)'**
  String cancelTicketDialogRefundNote(String amount, int percent);

  /// No description provided for @cancelTicketDialogConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Yes, Cancel Ticket'**
  String get cancelTicketDialogConfirmAction;

  /// No description provided for @cancelTicketDialogKeepAction.
  ///
  /// In en, this message translates to:
  /// **'No, Keep Ticket'**
  String get cancelTicketDialogKeepAction;

  /// No description provided for @cancelTicketSuccessNotice.
  ///
  /// In en, this message translates to:
  /// **'Ticket cancelled. Demo refund status has been recorded.'**
  String get cancelTicketSuccessNotice;

  /// No description provided for @cancelTicketSignInSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to cancel your authenticated tickets. Guest tickets are read-only in this demo.'**
  String get cancelTicketSignInSubtitle;

  /// No description provided for @cancelTicketIneligibleTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancellation Unavailable'**
  String get cancelTicketIneligibleTitle;

  /// No description provided for @cancelTicketErrorAlreadyCancelled.
  ///
  /// In en, this message translates to:
  /// **'This ticket has already been cancelled.'**
  String get cancelTicketErrorAlreadyCancelled;

  /// No description provided for @cancelTicketErrorActiveFlex.
  ///
  /// In en, this message translates to:
  /// **'Cancel the active Ticket Flex request for this ticket before cancelling.'**
  String get cancelTicketErrorActiveFlex;

  /// No description provided for @cancelTicketErrorTransferredTicket.
  ///
  /// In en, this message translates to:
  /// **'Tickets received via Ticket Flex cannot be cancelled under standard cancellation.'**
  String get cancelTicketErrorTransferredTicket;

  /// No description provided for @cancelTicketErrorDeparturePassed.
  ///
  /// In en, this message translates to:
  /// **'This trip has already departed, so the ticket can no longer be cancelled.'**
  String get cancelTicketErrorDeparturePassed;

  /// No description provided for @cancelTicketErrorNotFound.
  ///
  /// In en, this message translates to:
  /// **'This ticket could not be found under your signed-in account.'**
  String get cancelTicketErrorNotFound;

  /// No description provided for @cancelTicketErrorConflict.
  ///
  /// In en, this message translates to:
  /// **'This ticket\'s status changed. Refresh and check its latest status.'**
  String get cancelTicketErrorConflict;

  /// No description provided for @cancelTicketErrorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Unable to cancel this ticket right now. Please try again.'**
  String get cancelTicketErrorGeneric;

  /// No description provided for @cancelTicketPreviewLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to load cancellation details right now. Please try again.'**
  String get cancelTicketPreviewLoadFailed;

  /// No description provided for @cancelTicketReasonTooLongError.
  ///
  /// In en, this message translates to:
  /// **'Cancellation reason must be {max} characters or fewer.'**
  String cancelTicketReasonTooLongError(int max);

  /// No description provided for @refundStatusTitle.
  ///
  /// In en, this message translates to:
  /// **'Refund Status'**
  String get refundStatusTitle;

  /// No description provided for @refundStatusPendingTitle.
  ///
  /// In en, this message translates to:
  /// **'Demo Refund Pending'**
  String get refundStatusPendingTitle;

  /// No description provided for @refundStatusPendingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your cancellation is recorded locally. Use the demo action below to simulate refund completion.'**
  String get refundStatusPendingSubtitle;

  /// No description provided for @refundStatusCompletedTitle.
  ///
  /// In en, this message translates to:
  /// **'Demo Refund Completed!'**
  String get refundStatusCompletedTitle;

  /// No description provided for @refundStatusCompletedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'This demo refund has been marked completed locally in the app database.'**
  String get refundStatusCompletedSubtitle;

  /// No description provided for @refundStatusNoRefundTitle.
  ///
  /// In en, this message translates to:
  /// **'No Refund Applicable'**
  String get refundStatusNoRefundTitle;

  /// No description provided for @refundStatusNoRefundSubtitle.
  ///
  /// In en, this message translates to:
  /// **'This ticket was cancelled within the 0% refund tier (under 6 hours before departure), so no demo refund applies.'**
  String get refundStatusNoRefundSubtitle;

  /// No description provided for @refundStatusAmountLabel.
  ///
  /// In en, this message translates to:
  /// **'Refund Amount'**
  String get refundStatusAmountLabel;

  /// No description provided for @refundStatusCancelledDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Cancellation Date'**
  String get refundStatusCancelledDateLabel;

  /// No description provided for @refundStatusOriginalTicketPriceLabel.
  ///
  /// In en, this message translates to:
  /// **'Original Ticket Price'**
  String get refundStatusOriginalTicketPriceLabel;

  /// No description provided for @refundStatusBookingNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Booking Reference'**
  String get refundStatusBookingNumberLabel;

  /// No description provided for @refundStatusPaymentStatusLabel.
  ///
  /// In en, this message translates to:
  /// **'Booking Payment Status'**
  String get refundStatusPaymentStatusLabel;

  /// No description provided for @refundStatusDemoPendingBanner.
  ///
  /// In en, this message translates to:
  /// **'Demo status only: No real payment gateway or bank transfer is triggered automatically. You may simulate completion below.'**
  String get refundStatusDemoPendingBanner;

  /// No description provided for @refundStatusDemoCompletedBanner.
  ///
  /// In en, this message translates to:
  /// **'Demo complete: Recorded locally in this demo database. No real bank or mobile wallet credit occurs.'**
  String get refundStatusDemoCompletedBanner;

  /// No description provided for @refundStatusNoRefundBanner.
  ///
  /// In en, this message translates to:
  /// **'Per policy (under 6 hours before Leg 1 departure), 0% refund applies. No simulated refund is available for this cancellation.'**
  String get refundStatusNoRefundBanner;

  /// No description provided for @refundStatusSimulateButton.
  ///
  /// In en, this message translates to:
  /// **'Simulate Demo Refund Completion'**
  String get refundStatusSimulateButton;

  /// No description provided for @refundStatusSimulateDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Simulate Demo Refund?'**
  String get refundStatusSimulateDialogTitle;

  /// No description provided for @refundStatusSimulateDialogMessage.
  ///
  /// In en, this message translates to:
  /// **'This marks the local demo refund of {amount} as completed and updates the booking\'s demo payment status. No real money is moved.'**
  String refundStatusSimulateDialogMessage(String amount);

  /// No description provided for @refundStatusSimulateDialogConfirm.
  ///
  /// In en, this message translates to:
  /// **'Complete Demo Refund'**
  String get refundStatusSimulateDialogConfirm;

  /// No description provided for @refundStatusBackToTicketsButton.
  ///
  /// In en, this message translates to:
  /// **'Back to Ticket Details'**
  String get refundStatusBackToTicketsButton;

  /// No description provided for @refundStatusSimulateSuccessNotice.
  ///
  /// In en, this message translates to:
  /// **'Demo refund marked as completed locally.'**
  String get refundStatusSimulateSuccessNotice;

  /// No description provided for @refundStatusAlreadyCompletedError.
  ///
  /// In en, this message translates to:
  /// **'This demo refund has already been completed.'**
  String get refundStatusAlreadyCompletedError;

  /// No description provided for @refundStatusNotFoundError.
  ///
  /// In en, this message translates to:
  /// **'No cancellation record found for this ticket under your account.'**
  String get refundStatusNotFoundError;

  /// No description provided for @refundStatusSignInSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to inspect your ticket refund status. Guest lookup does not support refund simulation.'**
  String get refundStatusSignInSubtitle;

  /// No description provided for @refundStatusLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to load refund status right now. Please try again.'**
  String get refundStatusLoadFailed;

  /// No description provided for @refundStatusRefreshTooltip.
  ///
  /// In en, this message translates to:
  /// **'Refresh refund status'**
  String get refundStatusRefreshTooltip;

  /// No description provided for @ticketFlexTitle.
  ///
  /// In en, this message translates to:
  /// **'Ticket Flex'**
  String get ticketFlexTitle;

  /// No description provided for @ticketFlexOutgoingTab.
  ///
  /// In en, this message translates to:
  /// **'Outgoing'**
  String get ticketFlexOutgoingTab;

  /// No description provided for @ticketFlexIncomingTab.
  ///
  /// In en, this message translates to:
  /// **'Incoming'**
  String get ticketFlexIncomingTab;

  /// No description provided for @ticketFlexHubProfileSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage sent and incoming Ticket Flex transfers'**
  String get ticketFlexHubProfileSubtitle;

  /// No description provided for @ticketFlexIncomingProfileTitle.
  ///
  /// In en, this message translates to:
  /// **'Incoming Ticket Flex Requests'**
  String get ticketFlexIncomingProfileTitle;

  /// No description provided for @ticketFlexIncomingProfileSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Review and respond to tickets shared with you'**
  String get ticketFlexIncomingProfileSubtitle;

  /// No description provided for @ticketFlexOutgoingEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No Outgoing Ticket Flex Requests'**
  String get ticketFlexOutgoingEmptyTitle;

  /// No description provided for @ticketFlexOutgoingEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Eligible direct tickets you share via Ticket Flex will appear here.'**
  String get ticketFlexOutgoingEmptySubtitle;

  /// No description provided for @ticketFlexIncomingEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No Incoming Ticket Flex Requests'**
  String get ticketFlexIncomingEmptyTitle;

  /// No description provided for @ticketFlexIncomingEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Ticket Flex transfers shared with your registered mobile will appear here.'**
  String get ticketFlexIncomingEmptySubtitle;

  /// No description provided for @ticketFlexStartCta.
  ///
  /// In en, this message translates to:
  /// **'Start Ticket Flex'**
  String get ticketFlexStartCta;

  /// No description provided for @ticketFlexCreateTitle.
  ///
  /// In en, this message translates to:
  /// **'Ticket Flex Request'**
  String get ticketFlexCreateTitle;

  /// No description provided for @ticketFlexCreateHeroTitle.
  ///
  /// In en, this message translates to:
  /// **'Share Your Direct Ticket'**
  String get ticketFlexCreateHeroTitle;

  /// No description provided for @ticketFlexCreateHeroSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter the recipient\'s details to submit a Ticket Flex request for operator review.'**
  String get ticketFlexCreateHeroSubtitle;

  /// No description provided for @ticketFlexEligibilitySectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Eligibility & Policy'**
  String get ticketFlexEligibilitySectionTitle;

  /// No description provided for @ticketFlexEligibilityEligibleBadge.
  ///
  /// In en, this message translates to:
  /// **'Eligible'**
  String get ticketFlexEligibilityEligibleBadge;

  /// No description provided for @ticketFlexEligibilityIneligibleBadge.
  ///
  /// In en, this message translates to:
  /// **'Not Eligible'**
  String get ticketFlexEligibilityIneligibleBadge;

  /// No description provided for @ticketFlexCutoffDeadlineLabel.
  ///
  /// In en, this message translates to:
  /// **'Operator Cutoff Deadline'**
  String get ticketFlexCutoffDeadlineLabel;

  /// No description provided for @ticketFlexDemoSplitTitle.
  ///
  /// In en, this message translates to:
  /// **'Demo Revenue Split (30 / 50 / 20)'**
  String get ticketFlexDemoSplitTitle;

  /// No description provided for @ticketFlexDemoSplitSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Demo calculation only from Original Ticket Price ({amount}). No real payout is processed.'**
  String ticketFlexDemoSplitSubtitle(String amount);

  /// No description provided for @ticketFlexSplitOperator.
  ///
  /// In en, this message translates to:
  /// **'Bus Operator (30%)'**
  String get ticketFlexSplitOperator;

  /// No description provided for @ticketFlexSplitExchanger.
  ///
  /// In en, this message translates to:
  /// **'Ticket Exchanger (50%)'**
  String get ticketFlexSplitExchanger;

  /// No description provided for @ticketFlexSplitPlatform.
  ///
  /// In en, this message translates to:
  /// **'JatraNova Platform (20%)'**
  String get ticketFlexSplitPlatform;

  /// No description provided for @ticketFlexReceiverFormTitle.
  ///
  /// In en, this message translates to:
  /// **'Recipient Details'**
  String get ticketFlexReceiverFormTitle;

  /// No description provided for @ticketFlexReceiverNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Receiver Full Name'**
  String get ticketFlexReceiverNameLabel;

  /// No description provided for @ticketFlexReceiverNameHint.
  ///
  /// In en, this message translates to:
  /// **'Enter recipient\'s full name'**
  String get ticketFlexReceiverNameHint;

  /// No description provided for @ticketFlexReceiverMobileLabel.
  ///
  /// In en, this message translates to:
  /// **'Receiver Registered Mobile'**
  String get ticketFlexReceiverMobileLabel;

  /// No description provided for @ticketFlexReceiverMobileHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 017XXXXXXXX'**
  String get ticketFlexReceiverMobileHint;

  /// No description provided for @ticketFlexOptionalMessageLabel.
  ///
  /// In en, this message translates to:
  /// **'Optional Message'**
  String get ticketFlexOptionalMessageLabel;

  /// No description provided for @ticketFlexOptionalMessageHint.
  ///
  /// In en, this message translates to:
  /// **'Add a short note for the recipient (max 250 characters)'**
  String get ticketFlexOptionalMessageHint;

  /// No description provided for @ticketFlexMessageLengthCount.
  ///
  /// In en, this message translates to:
  /// **'{count}/250'**
  String ticketFlexMessageLengthCount(int count);

  /// No description provided for @ticketFlexReceiverNotice.
  ///
  /// In en, this message translates to:
  /// **'Two-step demo flow: the Demo Operator reviews first, then the recipient accepts or declines after switching accounts.'**
  String get ticketFlexReceiverNotice;

  /// No description provided for @ticketFlexDemoDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Demo only: Transfers, operator approval, and 30/50/20 splits are simulated in the local database.'**
  String get ticketFlexDemoDisclaimer;

  /// No description provided for @ticketFlexSubmitButton.
  ///
  /// In en, this message translates to:
  /// **'Send Ticket Flex Request'**
  String get ticketFlexSubmitButton;

  /// No description provided for @ticketFlexSubmitConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Submit Ticket Flex Request?'**
  String get ticketFlexSubmitConfirmTitle;

  /// No description provided for @ticketFlexSubmitConfirmDescription.
  ///
  /// In en, this message translates to:
  /// **'Send a Ticket Flex request for ticket {ticketNumber} to {receiver}? Your current ticket remains active until the transfer is completed.'**
  String ticketFlexSubmitConfirmDescription(
    String ticketNumber,
    String receiver,
  );

  /// No description provided for @ticketFlexCreateSuccessNotice.
  ///
  /// In en, this message translates to:
  /// **'Ticket Flex request sent for Demo Operator review.'**
  String get ticketFlexCreateSuccessNotice;

  /// No description provided for @ticketFlexReceiverNameRequiredError.
  ///
  /// In en, this message translates to:
  /// **'Receiver full name is required.'**
  String get ticketFlexReceiverNameRequiredError;

  /// No description provided for @ticketFlexOptionalMessageMaxError.
  ///
  /// In en, this message translates to:
  /// **'Optional message cannot exceed 250 characters.'**
  String get ticketFlexOptionalMessageMaxError;

  /// No description provided for @ticketFlexInvalidArgsError.
  ///
  /// In en, this message translates to:
  /// **'Ticket reference is missing or invalid.'**
  String get ticketFlexInvalidArgsError;

  /// No description provided for @ticketFlexCancelRequestCta.
  ///
  /// In en, this message translates to:
  /// **'Cancel Request'**
  String get ticketFlexCancelRequestCta;

  /// No description provided for @ticketFlexCancelConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel Ticket Flex Request?'**
  String get ticketFlexCancelConfirmTitle;

  /// No description provided for @ticketFlexCancelConfirmDescription.
  ///
  /// In en, this message translates to:
  /// **'Cancel your pending or approved Ticket Flex request for ticket {ticketNumber}? Your ticket stays active for travel.'**
  String ticketFlexCancelConfirmDescription(String ticketNumber);

  /// No description provided for @ticketFlexCancelSuccessNotice.
  ///
  /// In en, this message translates to:
  /// **'Ticket Flex request cancelled.'**
  String get ticketFlexCancelSuccessNotice;

  /// No description provided for @ticketFlexRequestIdLabel.
  ///
  /// In en, this message translates to:
  /// **'Request Ref'**
  String get ticketFlexRequestIdLabel;

  /// No description provided for @ticketFlexReceiverLabel.
  ///
  /// In en, this message translates to:
  /// **'Receiver'**
  String get ticketFlexReceiverLabel;

  /// No description provided for @ticketFlexSenderLabel.
  ///
  /// In en, this message translates to:
  /// **'From Sender'**
  String get ticketFlexSenderLabel;

  /// No description provided for @ticketFlexMessageLabel.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get ticketFlexMessageLabel;

  /// No description provided for @ticketFlexRequestedAtLabel.
  ///
  /// In en, this message translates to:
  /// **'Requested'**
  String get ticketFlexRequestedAtLabel;

  /// No description provided for @ticketFlexCompletedAtLabel.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get ticketFlexCompletedAtLabel;

  /// No description provided for @ticketFlexStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending Operator Review'**
  String get ticketFlexStatusPending;

  /// No description provided for @ticketFlexStatusApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved — Ready for Receiver'**
  String get ticketFlexStatusApproved;

  /// No description provided for @ticketFlexStatusRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected / Declined'**
  String get ticketFlexStatusRejected;

  /// No description provided for @ticketFlexStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get ticketFlexStatusCancelled;

  /// No description provided for @ticketFlexStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Transfer Completed'**
  String get ticketFlexStatusCompleted;

  /// No description provided for @ticketFlexSenderCompletedNote.
  ///
  /// In en, this message translates to:
  /// **'Transfer completed locally. Under sender privacy rules, the recipient\'s replacement ticket and QR remain private to the receiver.'**
  String get ticketFlexSenderCompletedNote;

  /// No description provided for @ticketFlexIncomingTitle.
  ///
  /// In en, this message translates to:
  /// **'Incoming Ticket Flex'**
  String get ticketFlexIncomingTitle;

  /// No description provided for @ticketFlexAcceptButton.
  ///
  /// In en, this message translates to:
  /// **'Accept Ticket'**
  String get ticketFlexAcceptButton;

  /// No description provided for @ticketFlexDeclineButton.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get ticketFlexDeclineButton;

  /// No description provided for @ticketFlexAcceptConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Accept Ticket Flex?'**
  String get ticketFlexAcceptConfirmTitle;

  /// No description provided for @ticketFlexAcceptConfirmDescription.
  ///
  /// In en, this message translates to:
  /// **'Accept this transfer from {sender} on {route}? A new replacement ticket and QR will be issued strictly for your account.'**
  String ticketFlexAcceptConfirmDescription(String sender, String route);

  /// No description provided for @ticketFlexDeclineConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Decline Ticket Flex?'**
  String get ticketFlexDeclineConfirmTitle;

  /// No description provided for @ticketFlexDeclineConfirmDescription.
  ///
  /// In en, this message translates to:
  /// **'Decline this Ticket Flex transfer from {sender}? The sender\'s original ticket will remain active.'**
  String ticketFlexDeclineConfirmDescription(String sender);

  /// No description provided for @ticketFlexAcceptSuccessTitle.
  ///
  /// In en, this message translates to:
  /// **'Replacement Ticket Issued!'**
  String get ticketFlexAcceptSuccessTitle;

  /// No description provided for @ticketFlexAcceptSuccessSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Ownership has been transferred to your account via Ticket Flex.'**
  String get ticketFlexAcceptSuccessSubtitle;

  /// No description provided for @ticketFlexReplacementTicketLabel.
  ///
  /// In en, this message translates to:
  /// **'Replacement Ticket Number'**
  String get ticketFlexReplacementTicketLabel;

  /// No description provided for @ticketFlexRouteLabel.
  ///
  /// In en, this message translates to:
  /// **'Route'**
  String get ticketFlexRouteLabel;

  /// No description provided for @ticketFlexReplacementNonCancellableNote.
  ///
  /// In en, this message translates to:
  /// **'Replacement tickets issued through Ticket Flex cannot be cancelled under standard policy or transferred again.'**
  String get ticketFlexReplacementNonCancellableNote;

  /// No description provided for @ticketFlexViewNewTicketButton.
  ///
  /// In en, this message translates to:
  /// **'View Replacement Ticket'**
  String get ticketFlexViewNewTicketButton;

  /// No description provided for @ticketFlexGoToMyTicketsButton.
  ///
  /// In en, this message translates to:
  /// **'Go to My Tickets'**
  String get ticketFlexGoToMyTicketsButton;

  /// No description provided for @ticketFlexDeclineSuccessNotice.
  ///
  /// In en, this message translates to:
  /// **'Incoming Ticket Flex request declined.'**
  String get ticketFlexDeclineSuccessNotice;

  /// No description provided for @ticketFlexAwaitingOperatorHint.
  ///
  /// In en, this message translates to:
  /// **'Waiting for Demo Operator review before acceptance is available.'**
  String get ticketFlexAwaitingOperatorHint;

  /// No description provided for @ticketFlexSignInSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to create or manage Ticket Flex requests.'**
  String get ticketFlexSignInSubtitle;

  /// No description provided for @ticketFlexIneligibleFallback.
  ///
  /// In en, this message translates to:
  /// **'This ticket is not eligible for Ticket Flex.'**
  String get ticketFlexIneligibleFallback;

  /// No description provided for @ticketFlexIneligibleConnecting.
  ///
  /// In en, this message translates to:
  /// **'Transit journeys are not eligible for Ticket Flex in this demo.'**
  String get ticketFlexIneligibleConnecting;

  /// No description provided for @ticketFlexIneligibleNotIssued.
  ///
  /// In en, this message translates to:
  /// **'Only issued, untraveled tickets can use Ticket Flex.'**
  String get ticketFlexIneligibleNotIssued;

  /// No description provided for @ticketFlexIneligibleBookingStatus.
  ///
  /// In en, this message translates to:
  /// **'Booking must be confirmed or active before starting Ticket Flex.'**
  String get ticketFlexIneligibleBookingStatus;

  /// No description provided for @ticketFlexIneligibleCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled tickets cannot use Ticket Flex.'**
  String get ticketFlexIneligibleCancelled;

  /// No description provided for @ticketFlexIneligibleTransferred.
  ///
  /// In en, this message translates to:
  /// **'Tickets received via Ticket Flex cannot be transferred again.'**
  String get ticketFlexIneligibleTransferred;

  /// No description provided for @ticketFlexIneligibleActiveRequest.
  ///
  /// In en, this message translates to:
  /// **'An active Ticket Flex request already exists for this ticket.'**
  String get ticketFlexIneligibleActiveRequest;

  /// No description provided for @ticketFlexIneligibleOperatorDisabled.
  ///
  /// In en, this message translates to:
  /// **'This bus operator does not permit Ticket Flex.'**
  String get ticketFlexIneligibleOperatorDisabled;

  /// No description provided for @ticketFlexIneligibleCutoffPassed.
  ///
  /// In en, this message translates to:
  /// **'The operator\'s Ticket Flex cutoff window before departure has passed.'**
  String get ticketFlexIneligibleCutoffPassed;

  /// No description provided for @ticketFlexIneligibleInvalidState.
  ///
  /// In en, this message translates to:
  /// **'This ticket cannot enter Ticket Flex right now.'**
  String get ticketFlexIneligibleInvalidState;

  /// No description provided for @ticketFlexErrorReceiverNotFound.
  ///
  /// In en, this message translates to:
  /// **'No registered JatraNova passenger matched that mobile number.'**
  String get ticketFlexErrorReceiverNotFound;

  /// No description provided for @ticketFlexErrorSelfTransfer.
  ///
  /// In en, this message translates to:
  /// **'You cannot transfer a ticket to your own account.'**
  String get ticketFlexErrorSelfTransfer;

  /// No description provided for @ticketFlexErrorConflict.
  ///
  /// In en, this message translates to:
  /// **'This Ticket Flex request has already changed state. Refreshing latest status.'**
  String get ticketFlexErrorConflict;

  /// No description provided for @ticketFlexErrorCutoffPassed.
  ///
  /// In en, this message translates to:
  /// **'The operator cutoff deadline for this transfer has passed.'**
  String get ticketFlexErrorCutoffPassed;

  /// No description provided for @ticketFlexErrorValidation.
  ///
  /// In en, this message translates to:
  /// **'Please check the recipient name, mobile number, and message.'**
  String get ticketFlexErrorValidation;

  /// No description provided for @demoOperatorTitle.
  ///
  /// In en, this message translates to:
  /// **'Demo Operator (Ticket Flex)'**
  String get demoOperatorTitle;

  /// No description provided for @demoOperatorProfileSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Simulate operator approval or rejection for pending Ticket Flex requests'**
  String get demoOperatorProfileSubtitle;

  /// No description provided for @demoOperatorBannerNotice.
  ///
  /// In en, this message translates to:
  /// **'Simulated Demo Operator tool (same-device demo). Approving moves a pending request to receiver acceptance; rejecting returns the ticket cleanly.'**
  String get demoOperatorBannerNotice;

  /// No description provided for @demoOperatorEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No Pending Reviews'**
  String get demoOperatorEmptyTitle;

  /// No description provided for @demoOperatorEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pending Ticket Flex requests waiting for Demo Operator review will appear here.'**
  String get demoOperatorEmptySubtitle;

  /// No description provided for @demoOperatorApproveButton.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get demoOperatorApproveButton;

  /// No description provided for @demoOperatorRejectButton.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get demoOperatorRejectButton;

  /// No description provided for @demoOperatorApproveConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Approve Ticket Flex Request?'**
  String get demoOperatorApproveConfirmTitle;

  /// No description provided for @demoOperatorApproveConfirmDescription.
  ///
  /// In en, this message translates to:
  /// **'Approve request for {route} (Seat {seat}) so the recipient can accept or decline it?'**
  String demoOperatorApproveConfirmDescription(String route, String seat);

  /// No description provided for @demoOperatorRejectConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Reject Ticket Flex Request?'**
  String get demoOperatorRejectConfirmTitle;

  /// No description provided for @demoOperatorRejectConfirmDescription.
  ///
  /// In en, this message translates to:
  /// **'Reject this Ticket Flex request for {route} (Seat {seat})? The original ticket stays active.'**
  String demoOperatorRejectConfirmDescription(String route, String seat);

  /// No description provided for @demoOperatorApprovedNotice.
  ///
  /// In en, this message translates to:
  /// **'Request approved (Demo Operator). Switch to the receiver account to accept or decline.'**
  String get demoOperatorApprovedNotice;

  /// No description provided for @demoOperatorRejectedNotice.
  ///
  /// In en, this message translates to:
  /// **'Request rejected (Demo Operator). The original ticket remains active.'**
  String get demoOperatorRejectedNotice;

  /// No description provided for @demoOperatorSignInSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in with any demo account to inspect and simulate pending Ticket Flex reviews.'**
  String get demoOperatorSignInSubtitle;

  /// No description provided for @notificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationsTitle;

  /// No description provided for @notificationsProfileSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Ticket Flex, cancellation, and demo booking alerts'**
  String get notificationsProfileSubtitle;

  /// No description provided for @notificationsMarkAllReadButton.
  ///
  /// In en, this message translates to:
  /// **'Mark All Read'**
  String get notificationsMarkAllReadButton;

  /// No description provided for @notificationsMarkReadTooltip.
  ///
  /// In en, this message translates to:
  /// **'Mark as read'**
  String get notificationsMarkReadTooltip;

  /// No description provided for @notificationsUnreadCountLabel.
  ///
  /// In en, this message translates to:
  /// **'{count} unread'**
  String notificationsUnreadCountLabel(int count);

  /// No description provided for @notificationsUnreadBadge.
  ///
  /// In en, this message translates to:
  /// **'Unread'**
  String get notificationsUnreadBadge;

  /// No description provided for @notificationsReadBadge.
  ///
  /// In en, this message translates to:
  /// **'Read'**
  String get notificationsReadBadge;

  /// No description provided for @notificationsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No Notifications Yet'**
  String get notificationsEmptyTitle;

  /// No description provided for @notificationsEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your Ticket Flex, cancellation, and booking updates will appear here.'**
  String get notificationsEmptySubtitle;

  /// No description provided for @notificationsSignInSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to view your account notifications.'**
  String get notificationsSignInSubtitle;

  /// No description provided for @notificationsCategoryBooking.
  ///
  /// In en, this message translates to:
  /// **'Booking'**
  String get notificationsCategoryBooking;

  /// No description provided for @notificationsCategoryPayment.
  ///
  /// In en, this message translates to:
  /// **'Payment'**
  String get notificationsCategoryPayment;

  /// No description provided for @notificationsCategoryReminder.
  ///
  /// In en, this message translates to:
  /// **'Reminder'**
  String get notificationsCategoryReminder;

  /// No description provided for @notificationsCategoryDelay.
  ///
  /// In en, this message translates to:
  /// **'Schedule'**
  String get notificationsCategoryDelay;

  /// No description provided for @notificationsCategoryCancellation.
  ///
  /// In en, this message translates to:
  /// **'Cancellation'**
  String get notificationsCategoryCancellation;

  /// No description provided for @notificationsCategoryExchange.
  ///
  /// In en, this message translates to:
  /// **'Ticket Flex'**
  String get notificationsCategoryExchange;

  /// No description provided for @notificationsDeepLinkMissingNotice.
  ///
  /// In en, this message translates to:
  /// **'This notification target is missing or no longer accessible under your account.'**
  String get notificationsDeepLinkMissingNotice;

  /// No description provided for @notificationsMarkedAllReadNotice.
  ///
  /// In en, this message translates to:
  /// **'All notifications marked as read.'**
  String get notificationsMarkedAllReadNotice;

  /// No description provided for @ticketDetailsActiveFlexBanner.
  ///
  /// In en, this message translates to:
  /// **'Active Ticket Flex request status: {status}. Cancel that request first if you want to cancel this ticket.'**
  String ticketDetailsActiveFlexBanner(String status);

  /// No description provided for @ticketDetailsViewFlexStatusButton.
  ///
  /// In en, this message translates to:
  /// **'Manage Ticket Flex Request'**
  String get ticketDetailsViewFlexStatusButton;

  /// No description provided for @refreshActionLabel.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refreshActionLabel;

  /// No description provided for @transitOverviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Transit'**
  String get transitOverviewTitle;

  /// No description provided for @transitGuideBadge.
  ///
  /// In en, this message translates to:
  /// **'Same-Operator Transit'**
  String get transitGuideBadge;

  /// No description provided for @transitGuideTitle.
  ///
  /// In en, this message translates to:
  /// **'How Transit Journeys Work'**
  String get transitGuideTitle;

  /// No description provided for @transitNodeBus1.
  ///
  /// In en, this message translates to:
  /// **'Bus 1'**
  String get transitNodeBus1;

  /// No description provided for @transitNodeHub.
  ///
  /// In en, this message translates to:
  /// **'Transfer Point'**
  String get transitNodeHub;

  /// No description provided for @transitNodeBus2.
  ///
  /// In en, this message translates to:
  /// **'Bus 2'**
  String get transitNodeBus2;

  /// No description provided for @transitChipTwoBuses.
  ///
  /// In en, this message translates to:
  /// **'2 Buses'**
  String get transitChipTwoBuses;

  /// No description provided for @transitChipOneBooking.
  ///
  /// In en, this message translates to:
  /// **'1 Booking'**
  String get transitChipOneBooking;

  /// No description provided for @transitChipOneCheckout.
  ///
  /// In en, this message translates to:
  /// **'1 Checkout'**
  String get transitChipOneCheckout;

  /// No description provided for @transitChipMasterTicketPerPassenger.
  ///
  /// In en, this message translates to:
  /// **'1 Master E-Ticket per passenger'**
  String get transitChipMasterTicketPerPassenger;

  /// No description provided for @transitRuleSameOperator.
  ///
  /// In en, this message translates to:
  /// **'Both legs operate under the same bus operator through a compatible transfer point.'**
  String get transitRuleSameOperator;

  /// No description provided for @transitRuleBufferWindow.
  ///
  /// In en, this message translates to:
  /// **'Transit waiting time must satisfy the active transfer rule of 30–240 minutes.'**
  String get transitRuleBufferWindow;

  /// No description provided for @transitRuleMasterTicket.
  ///
  /// In en, this message translates to:
  /// **'One checkout covers both legs and issues one Master E-Ticket per seat-occupying passenger.'**
  String get transitRuleMasterTicket;

  /// No description provided for @transitQuickSearchTitle.
  ///
  /// In en, this message translates to:
  /// **'Explore Transit Routes'**
  String get transitQuickSearchTitle;

  /// No description provided for @transitQuickSearchSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pick a corridor or try Dhaka → Bogura to view live demo Transit schedules.'**
  String get transitQuickSearchSubtitle;

  /// No description provided for @transitFindBusesButton.
  ///
  /// In en, this message translates to:
  /// **'Search Transit Journeys'**
  String get transitFindBusesButton;

  /// No description provided for @transitAvailablePreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Available Demo Transit Options'**
  String get transitAvailablePreviewTitle;

  /// No description provided for @transitPreviewEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No Transit Schedules for This Selection'**
  String get transitPreviewEmptyTitle;

  /// No description provided for @transitPreviewEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Try another date or route such as Dhaka → Bogura to explore seeded Transit journeys.'**
  String get transitPreviewEmptySubtitle;

  /// No description provided for @transitTapToViewDetails.
  ///
  /// In en, this message translates to:
  /// **'Tap card for details'**
  String get transitTapToViewDetails;

  /// No description provided for @nextLegSelectionButton.
  ///
  /// In en, this message translates to:
  /// **'Next: Leg 2'**
  String get nextLegSelectionButton;

  /// No description provided for @detailsActionButton.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get detailsActionButton;

  /// No description provided for @showTicketFlexInfoLabel.
  ///
  /// In en, this message translates to:
  /// **'Show Ticket Flex information'**
  String get showTicketFlexInfoLabel;

  /// No description provided for @reviewBookingButton.
  ///
  /// In en, this message translates to:
  /// **'Review Booking'**
  String get reviewBookingButton;

  /// No description provided for @bookingSummaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Booking Summary'**
  String get bookingSummaryTitle;

  /// No description provided for @routeLabel.
  ///
  /// In en, this message translates to:
  /// **'Route'**
  String get routeLabel;

  /// No description provided for @operatorBusLabel.
  ///
  /// In en, this message translates to:
  /// **'Operator & Bus'**
  String get operatorBusLabel;

  /// No description provided for @journeyTrackingTitle.
  ///
  /// In en, this message translates to:
  /// **'Journey Tracking'**
  String get journeyTrackingTitle;

  /// No description provided for @journeyProgressTitle.
  ///
  /// In en, this message translates to:
  /// **'Journey Progress'**
  String get journeyProgressTitle;

  /// No description provided for @currentStageLabel.
  ///
  /// In en, this message translates to:
  /// **'Current Stage'**
  String get currentStageLabel;

  /// No description provided for @currentLocationLabel.
  ///
  /// In en, this message translates to:
  /// **'Current Point'**
  String get currentLocationLabel;

  /// No description provided for @nextStopLabel.
  ///
  /// In en, this message translates to:
  /// **'Next Stop'**
  String get nextStopLabel;

  /// No description provided for @scheduledDepartureLabel.
  ///
  /// In en, this message translates to:
  /// **'Scheduled Departure'**
  String get scheduledDepartureLabel;

  /// No description provided for @scheduledArrivalLabel.
  ///
  /// In en, this message translates to:
  /// **'Scheduled Arrival'**
  String get scheduledArrivalLabel;

  /// No description provided for @estimatedDepartureLabel.
  ///
  /// In en, this message translates to:
  /// **'Simulated Departure'**
  String get estimatedDepartureLabel;

  /// No description provided for @estimatedArrivalLabel.
  ///
  /// In en, this message translates to:
  /// **'Estimated Arrival'**
  String get estimatedArrivalLabel;

  /// No description provided for @simulatedDelayLabel.
  ///
  /// In en, this message translates to:
  /// **'Simulated Delay'**
  String get simulatedDelayLabel;

  /// No description provided for @simulatedDelayMinutesValue.
  ///
  /// In en, this message translates to:
  /// **'+{minutes} min delay'**
  String simulatedDelayMinutesValue(String minutes);

  /// No description provided for @onScheduleLabel.
  ///
  /// In en, this message translates to:
  /// **'On Schedule'**
  String get onScheduleLabel;

  /// No description provided for @transferHubTitle.
  ///
  /// In en, this message translates to:
  /// **'Transfer Hub'**
  String get transferHubTitle;

  /// No description provided for @transferWaitingLabel.
  ///
  /// In en, this message translates to:
  /// **'Transfer Waiting'**
  String get transferWaitingLabel;

  /// No description provided for @transferBufferRemaining.
  ///
  /// In en, this message translates to:
  /// **'Remaining transfer wait: {minutes} min'**
  String transferBufferRemaining(String minutes);

  /// No description provided for @transferBufferImpactedNote.
  ///
  /// In en, this message translates to:
  /// **'Leg 1 delay reduced the transfer wait window at {hub}.'**
  String transferBufferImpactedNote(String hub);

  /// No description provided for @activeLegBadge.
  ///
  /// In en, this message translates to:
  /// **'Active Leg'**
  String get activeLegBadge;

  /// No description provided for @legLockedUntilLeg1Note.
  ///
  /// In en, this message translates to:
  /// **'Scheduled — unlocks after Leg 1 is completed'**
  String get legLockedUntilLeg1Note;

  /// No description provided for @trackingStageScheduled.
  ///
  /// In en, this message translates to:
  /// **'Scheduled'**
  String get trackingStageScheduled;

  /// No description provided for @trackingStageBoarding.
  ///
  /// In en, this message translates to:
  /// **'Boarding'**
  String get trackingStageBoarding;

  /// No description provided for @trackingStageDeparted.
  ///
  /// In en, this message translates to:
  /// **'Departed'**
  String get trackingStageDeparted;

  /// No description provided for @trackingStageInTransit.
  ///
  /// In en, this message translates to:
  /// **'In Transit'**
  String get trackingStageInTransit;

  /// No description provided for @trackingStageApproachingNextStop.
  ///
  /// In en, this message translates to:
  /// **'Approaching Transfer Hub'**
  String get trackingStageApproachingNextStop;

  /// No description provided for @trackingStageArrivedAtTransferPoint.
  ///
  /// In en, this message translates to:
  /// **'Arrived at Transfer Hub'**
  String get trackingStageArrivedAtTransferPoint;

  /// No description provided for @trackingStageTransferWaiting.
  ///
  /// In en, this message translates to:
  /// **'Transfer Waiting'**
  String get trackingStageTransferWaiting;

  /// No description provided for @trackingStageLeg2Boarding.
  ///
  /// In en, this message translates to:
  /// **'Leg 2 Boarding'**
  String get trackingStageLeg2Boarding;

  /// No description provided for @trackingStageLeg2Departed.
  ///
  /// In en, this message translates to:
  /// **'Leg 2 Departed'**
  String get trackingStageLeg2Departed;

  /// No description provided for @trackingStageLeg2InTransit.
  ///
  /// In en, this message translates to:
  /// **'Leg 2 In Transit'**
  String get trackingStageLeg2InTransit;

  /// No description provided for @trackingStageApproachingDestination.
  ///
  /// In en, this message translates to:
  /// **'Approaching Destination'**
  String get trackingStageApproachingDestination;

  /// No description provided for @trackingStageCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get trackingStageCompleted;

  /// No description provided for @trackingStageDelayed.
  ///
  /// In en, this message translates to:
  /// **'Delayed'**
  String get trackingStageDelayed;

  /// No description provided for @trackingStageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get trackingStageUnavailable;

  /// No description provided for @trackingDemoControlsTitle.
  ///
  /// In en, this message translates to:
  /// **'Demo Simulation Controls'**
  String get trackingDemoControlsTitle;

  /// No description provided for @trackingDemoDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Offline schematic demo progress — not live GPS telemetry.'**
  String get trackingDemoDisclaimer;

  /// No description provided for @advanceDemoStageButton.
  ///
  /// In en, this message translates to:
  /// **'Advance Demo Stage'**
  String get advanceDemoStageButton;

  /// No description provided for @simulateDelay15mButton.
  ///
  /// In en, this message translates to:
  /// **'Simulate +15 min Delay'**
  String get simulateDelay15mButton;

  /// No description provided for @resetDemoTrackingButton.
  ///
  /// In en, this message translates to:
  /// **'Reset Demo Tracking'**
  String get resetDemoTrackingButton;

  /// No description provided for @trackingReadOnlyBadge.
  ///
  /// In en, this message translates to:
  /// **'Read-Only Tracking'**
  String get trackingReadOnlyBadge;

  /// No description provided for @trackingGuestReadOnlyNotice.
  ///
  /// In en, this message translates to:
  /// **'Verified guest view: tracking progress is visible in read-only mode. Demo controls are available only to the signed-in ticket owner.'**
  String get trackingGuestReadOnlyNotice;

  /// No description provided for @trackingResetConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset Demo Tracking?'**
  String get trackingResetConfirmTitle;

  /// No description provided for @trackingResetConfirmDescription.
  ///
  /// In en, this message translates to:
  /// **'Reset simulated stage and delay back to Scheduled (0 min) for ticket {ticketNumber}? Your booking, payment, and ticket records remain unchanged.'**
  String trackingResetConfirmDescription(String ticketNumber);

  /// No description provided for @trackingAdvanceSuccessNotice.
  ///
  /// In en, this message translates to:
  /// **'Demo tracking stage advanced.'**
  String get trackingAdvanceSuccessNotice;

  /// No description provided for @trackingDelaySuccessNotice.
  ///
  /// In en, this message translates to:
  /// **'Simulated +15 minutes delay applied.'**
  String get trackingDelaySuccessNotice;

  /// No description provided for @trackingResetSuccessNotice.
  ///
  /// In en, this message translates to:
  /// **'Demo tracking reset to Scheduled.'**
  String get trackingResetSuccessNotice;

  /// No description provided for @trackingUnavailableTitle.
  ///
  /// In en, this message translates to:
  /// **'Tracking Unavailable'**
  String get trackingUnavailableTitle;

  /// No description provided for @trackingUnavailableSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Live demo tracking is not available for this ticket right now.'**
  String get trackingUnavailableSubtitle;

  /// No description provided for @trackingUnavailableCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled tickets cannot be tracked.'**
  String get trackingUnavailableCancelled;

  /// No description provided for @trackingUnavailableRevoked.
  ///
  /// In en, this message translates to:
  /// **'Tickets transferred via Ticket Flex are no longer active for tracking.'**
  String get trackingUnavailableRevoked;

  /// No description provided for @trackingUnavailableExpiredOrUsed.
  ///
  /// In en, this message translates to:
  /// **'Expired or used tickets are not eligible for active tracking.'**
  String get trackingUnavailableExpiredOrUsed;

  /// No description provided for @trackingUnauthorizedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in as the ticket owner or verify your guest ticket number and mobile number to view tracking.'**
  String get trackingUnauthorizedSubtitle;

  /// No description provided for @trackingGuestMutationForbidden.
  ///
  /// In en, this message translates to:
  /// **'Demo tracking controls are only available to signed-in ticket owners.'**
  String get trackingGuestMutationForbidden;

  /// No description provided for @trackingStaleConflictError.
  ///
  /// In en, this message translates to:
  /// **'Tracking state changed. Refreshed with the latest schedule progress.'**
  String get trackingStaleConflictError;

  /// No description provided for @trackingSchematicMapTitle.
  ///
  /// In en, this message translates to:
  /// **'Schematic Route Progress'**
  String get trackingSchematicMapTitle;

  /// No description provided for @trackingSchematicCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get trackingSchematicCompleted;

  /// No description provided for @trackingSchematicActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get trackingSchematicActive;

  /// No description provided for @trackingSchematicUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get trackingSchematicUpcoming;

  /// No description provided for @trackJourneyButton.
  ///
  /// In en, this message translates to:
  /// **'Track Journey'**
  String get trackJourneyButton;

  /// No description provided for @trackingNotifChannelName.
  ///
  /// In en, this message translates to:
  /// **'Journey Tracking Alerts'**
  String get trackingNotifChannelName;

  /// No description provided for @trackingNotifChannelDescription.
  ///
  /// In en, this message translates to:
  /// **'Offline demo alerts for journey stages and simulated delays.'**
  String get trackingNotifChannelDescription;

  /// No description provided for @trackingNotifDepartedDirectTitle.
  ///
  /// In en, this message translates to:
  /// **'Journey Departed'**
  String get trackingNotifDepartedDirectTitle;

  /// No description provided for @trackingNotifDepartedDirectBody.
  ///
  /// In en, this message translates to:
  /// **'Your journey from {origin} to {destination} has departed.'**
  String trackingNotifDepartedDirectBody(String origin, String destination);

  /// No description provided for @trackingNotifDepartedTransitTitle.
  ///
  /// In en, this message translates to:
  /// **'Leg {legNumber} Departed'**
  String trackingNotifDepartedTransitTitle(String legNumber);

  /// No description provided for @trackingNotifDepartedTransitBody.
  ///
  /// In en, this message translates to:
  /// **'Leg {legNumber} ({origin} to {destination}) of your Transit journey has departed.'**
  String trackingNotifDepartedTransitBody(
    String legNumber,
    String origin,
    String destination,
  );

  /// No description provided for @trackingNotifTransferArrivalTitle.
  ///
  /// In en, this message translates to:
  /// **'Arrived at Transfer Hub'**
  String get trackingNotifTransferArrivalTitle;

  /// No description provided for @trackingNotifTransferArrivalBody.
  ///
  /// In en, this message translates to:
  /// **'Your Leg 1 bus has arrived at {transferHub}.'**
  String trackingNotifTransferArrivalBody(String transferHub);

  /// No description provided for @trackingNotifLeg2BoardingTitle.
  ///
  /// In en, this message translates to:
  /// **'Leg 2 Boarding Started'**
  String get trackingNotifLeg2BoardingTitle;

  /// No description provided for @trackingNotifLeg2BoardingBody.
  ///
  /// In en, this message translates to:
  /// **'Boarding for Leg 2 ({origin} to {destination}) has started.'**
  String trackingNotifLeg2BoardingBody(String origin, String destination);

  /// No description provided for @trackingNotifCompletedTitle.
  ///
  /// In en, this message translates to:
  /// **'Journey Completed'**
  String get trackingNotifCompletedTitle;

  /// No description provided for @trackingNotifCompletedBody.
  ///
  /// In en, this message translates to:
  /// **'Your journey to {destination} has been completed.'**
  String trackingNotifCompletedBody(String destination);

  /// No description provided for @trackingNotifDelayTitle.
  ///
  /// In en, this message translates to:
  /// **'Simulated Delay Applied'**
  String get trackingNotifDelayTitle;

  /// No description provided for @trackingNotifDelayDirectBody.
  ///
  /// In en, this message translates to:
  /// **'A simulated +{minutes} min delay has been applied to your journey ({origin} to {destination}).'**
  String trackingNotifDelayDirectBody(
    String minutes,
    String origin,
    String destination,
  );

  /// No description provided for @trackingNotifDelayTransitBody.
  ///
  /// In en, this message translates to:
  /// **'A simulated +{minutes} min delay has been applied to Leg {legNumber} of your Transit journey.'**
  String trackingNotifDelayTransitBody(String minutes, String legNumber);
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
