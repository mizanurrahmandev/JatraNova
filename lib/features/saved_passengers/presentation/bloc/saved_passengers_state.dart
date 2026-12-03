import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_entity.dart';

enum SavedPassengersStatus {
  initial,
  loading,
  loaded,
  empty,
  passengerLoaded,
  addSuccess,
  updateSuccess,
  deleteSuccess,
  failure,
}

/// Immutable state for [SavedPassengersBloc].
///
/// Preserves existing [passengers] across refreshes, mutations, and failures,
/// and exposes typed [failureType] / [failureCode] for localized UI mapping.
class SavedPassengersState extends Equatable {
  const SavedPassengersState({
    this.status = SavedPassengersStatus.initial,
    this.passengers = const <SavedPassengerEntity>[],
    this.selectedPassenger,
    this.failureType,
    this.failureCode,
  });

  const SavedPassengersState.initial()
    : status = SavedPassengersStatus.initial,
      passengers = const <SavedPassengerEntity>[],
      selectedPassenger = null,
      failureType = null,
      failureCode = null;

  final SavedPassengersStatus status;
  final List<SavedPassengerEntity> passengers;
  final SavedPassengerEntity? selectedPassenger;
  final FailureType? failureType;
  final String? failureCode;

  bool get isLoading => status == SavedPassengersStatus.loading;
  bool get isEmpty =>
      status == SavedPassengersStatus.empty ||
      (status == SavedPassengersStatus.deleteSuccess && passengers.isEmpty);
  bool get hasPassengers => passengers.isNotEmpty;
  bool get isUnauthorized =>
      status == SavedPassengersStatus.failure &&
      failureType == FailureType.unauthorized;
  bool get isDuplicateMobileConflict =>
      status == SavedPassengersStatus.failure &&
      failureType == FailureType.conflict;
  bool get isOwnMobileValidationError =>
      status == SavedPassengersStatus.failure &&
      failureType == FailureType.validation &&
      failureCode == 'own_mobile_not_allowed';
  bool get isNotFound =>
      status == SavedPassengersStatus.failure &&
      failureType == FailureType.notFound;
  bool get isDatabaseFailure =>
      status == SavedPassengersStatus.failure &&
      failureType == FailureType.database;

  SavedPassengersState copyWith({
    SavedPassengersStatus? status,
    List<SavedPassengerEntity>? passengers,
    SavedPassengerEntity? Function()? selectedPassenger,
    FailureType? Function()? failureType,
    String? Function()? failureCode,
  }) {
    return SavedPassengersState(
      status: status ?? this.status,
      passengers: passengers ?? this.passengers,
      selectedPassenger: selectedPassenger != null
          ? selectedPassenger()
          : this.selectedPassenger,
      failureType: failureType != null ? failureType() : this.failureType,
      failureCode: failureCode != null ? failureCode() : this.failureCode,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    status,
    passengers,
    selectedPassenger,
    failureType,
    failureCode,
  ];
}
