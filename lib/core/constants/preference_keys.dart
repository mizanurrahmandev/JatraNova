/// Keys persisted in [SharedPreferences].
///
/// Passwords and credential hashes must never be stored in SharedPreferences.
abstract final class PreferenceKeys {
  static const String onboardingCompleted = 'onboarding_completed';
  static const String selectedLanguage = 'selected_language';
  static const String banglaNumeralsEnabled = 'bangla_numerals_enabled';
  static const String themeMode = 'theme_mode';
  static const String sessionUserId = 'session_user_id';
  static const String rememberMe = 'remember_me';
  static const String notifBookingUpdates = 'notif_booking_updates';
  static const String notifJourneyAlerts = 'notif_journey_alerts';
  static const String notifTicketExchangeUpdates =
      'notif_ticket_exchange_updates';
  static const String guestBookingSessionId = 'guest_booking_session_id';
  static const String bookingDraftJson = 'booking_draft_json';
}
