import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';

/// Contract resolving a validated [BusLayout] for a coach type.
///
/// The current SQLite v2 schema does not persist coach layout blueprints, so
/// Phase 2.4B uses a clearly separated typed local catalog for existing demo
/// coach types (`non_ac`, `ac_business`, `ac_sleeper`).
abstract class IBusLayoutCatalog {
  Either<Failure, BusLayout> resolveLayoutForCoachType(String busType);
}
