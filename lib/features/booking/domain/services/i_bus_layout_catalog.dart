import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';

/// Contract asynchronously resolving a validated physical [BusLayout] for a
/// canonical coach/bus type key.
///
/// The layout catalog remains strictly independent of SQLite trip inventory,
/// seat availability, fares, holds, and Flutter UI widgets.
abstract class IBusLayoutCatalog {
  Future<Either<Failure, BusLayout>> resolveLayoutForCoachType(String busType);
}
