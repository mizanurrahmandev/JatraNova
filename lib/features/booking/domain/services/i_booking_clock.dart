/// Abstraction over current UTC epoch milliseconds to support deterministic
/// lazy-expiry and hold-countdown verification in tests.
abstract class IBookingClock {
  int nowUtcMs();
}
