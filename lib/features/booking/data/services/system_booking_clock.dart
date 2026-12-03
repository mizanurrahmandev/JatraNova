import 'package:injectable/injectable.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';

@LazySingleton(as: IBookingClock)
class SystemBookingClock implements IBookingClock {
  @override
  int nowUtcMs() => DateTime.now().toUtc().millisecondsSinceEpoch;
}
