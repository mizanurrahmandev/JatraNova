import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_details_entity.dart';

enum ConnectionDetailsStatus { initial, loading, loaded, failure }

class ConnectionDetailsState extends Equatable {
  const ConnectionDetailsState({
    this.status = ConnectionDetailsStatus.initial,
    this.connection,
    this.failure,
  });

  final ConnectionDetailsStatus status;
  final ConnectionDetailsEntity? connection;
  final Failure? failure;

  bool get isLoading =>
      status == ConnectionDetailsStatus.initial ||
      status == ConnectionDetailsStatus.loading;

  ConnectionDetailsState copyWith({
    ConnectionDetailsStatus? status,
    ConnectionDetailsEntity? Function()? connection,
    Failure? Function()? failure,
  }) {
    return ConnectionDetailsState(
      status: status ?? this.status,
      connection: connection != null ? connection() : this.connection,
      failure: failure != null ? failure() : this.failure,
    );
  }

  @override
  List<Object?> get props => <Object?>[status, connection, failure];
}
