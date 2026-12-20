/// Connects platform notification tap payloads (cold start and warm/foreground)
/// to GoRouter navigation cleanly after session readiness and splash exit.
abstract class IJourneyTrackingNotificationTapHandler {
  Future<void> initialize();
  Future<void> dispose();
}
