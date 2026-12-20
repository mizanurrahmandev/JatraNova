import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/tracking_stage.dart';

/// Lifecycle states for Journey Tracking presentation state management.
enum JourneyTrackingStatus {
  initial,
  loading,
  loaded,
  mutating,
  mutationSuccess,
  unavailable,
  unauthorized,
  error,
}

/// Approved demo control mutation currently executing or most recently attempted.
enum JourneyTrackingMutationType { advanceStage, simulateDelay, resetTracking }

/// Immutable presentation state for [JourneyTrackingBloc].
///
/// Wraps the domain-computed [JourneyTrackingEntity] directly without duplicating
/// its fields, while exposing safe status, availability, and mutation feedback.
class JourneyTrackingState extends Equatable {
  const JourneyTrackingState({
    this.status = JourneyTrackingStatus.initial,
    this.ticketNumber,
    this.languageCode = AppConstants.defaultLanguageCode,
    this.tracking,
    this.loadStatus,
    this.ineligibilityReason,
    this.activeMutation,
    this.failureType,
    this.failureCode,
  });

  const JourneyTrackingState.initial({
    String languageCode = AppConstants.defaultLanguageCode,
  }) : this(languageCode: languageCode);

  const JourneyTrackingState.unauthorized({
    String languageCode = AppConstants.defaultLanguageCode,
    String? ticketNumber,
    JourneyTrackingEntity? tracking,
    JourneyTrackingMutationType? activeMutation,
    String failureCode = 'auth_required',
  }) : this(
         status: JourneyTrackingStatus.unauthorized,
         ticketNumber: ticketNumber,
         languageCode: languageCode,
         tracking: tracking,
         activeMutation: activeMutation,
         failureType: FailureType.unauthorized,
         failureCode: failureCode,
       );

  final JourneyTrackingStatus status;
  final String? ticketNumber;
  final String languageCode;
  final JourneyTrackingEntity? tracking;
  final JourneyTrackingLoadStatus? loadStatus;
  final TrackingIneligibilityReason? ineligibilityReason;
  final JourneyTrackingMutationType? activeMutation;
  final FailureType? failureType;
  final String? failureCode;

  bool get isLoading => status == JourneyTrackingStatus.loading;
  bool get isMutating => status == JourneyTrackingStatus.mutating;
  bool get hasTracking => tracking != null && !tracking!.isUnavailable;
  bool get isGuestReadOnly => tracking?.isReadOnly ?? false;
  bool get canUseDemoControls =>
      !isMutating &&
      tracking != null &&
      !tracking!.isReadOnly &&
      !tracking!.isUnavailable &&
      (tracking!.canAdvanceStage ||
          tracking!.canSimulateDelay ||
          tracking!.canResetTracking);
  bool get canAdvanceStage => !isMutating && (tracking?.canAdvanceStage ?? false);
  bool get canSimulateDelay => !isMutating && (tracking?.canSimulateDelay ?? false);
  bool get canResetTracking => !isMutating && (tracking?.canResetTracking ?? false);
  bool get canRetry =>
      status == JourneyTrackingStatus.error &&
      (failureType == FailureType.database || failureType == FailureType.unknown);

  @override
  List<Object?> get props => <Object?>[
    status,
    ticketNumber,
    languageCode,
    tracking,
    loadStatus,
    ineligibilityReason,
    activeMutation,
    failureType,
    failureCode,
  ];

  @override
  String toString() =>
      'JourneyTrackingState(status: $status, ticketNumber: $ticketNumber, languageCode: $languageCode, stage: ${tracking?.stage}, loadStatus: $loadStatus, ineligibilityReason: $ineligibilityReason, activeMutation: $activeMutation, failureType: $failureType, failureCode: $failureCode)';
}
