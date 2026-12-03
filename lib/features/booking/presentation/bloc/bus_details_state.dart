import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_details_entity.dart';

enum BusDetailsStatus { initial, loading, loaded, failure }

class BusDetailsState extends Equatable {
  const BusDetailsState({
    this.status = BusDetailsStatus.initial,
    this.trip,
    this.failure,
  });

  final BusDetailsStatus status;
  final TripDetailsEntity? trip;
  final Failure? failure;

  bool get isLoading =>
      status == BusDetailsStatus.initial || status == BusDetailsStatus.loading;

  BusDetailsState copyWith({
    BusDetailsStatus? status,
    TripDetailsEntity? Function()? trip,
    Failure? Function()? failure,
  }) {
    return BusDetailsState(
      status: status ?? this.status,
      trip: trip != null ? trip() : this.trip,
      failure: failure != null ? failure() : this.failure,
    );
  }

  @override
  List<Object?> get props => <Object?>[status, trip, failure];
}
