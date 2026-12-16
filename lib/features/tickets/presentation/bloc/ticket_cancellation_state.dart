import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_cancellation_entities.dart';

enum TicketCancellationStatus {
  initial,
  unauthenticated,
  loadingPreview,
  previewLoaded,
  submitting,
  success,
  failure,
}

/// Immutable presentation state for the Ticket Cancellation workflow
/// (`Phase 2.6A Step 4`).
///
/// Stores only safe non-sensitive domain entities/status codes and never retains
/// SQLite UUIDs, owner IDs, QR tokens, or passenger PII.
class TicketCancellationState extends Equatable {
  const TicketCancellationState({
    this.status = TicketCancellationStatus.initial,
    this.ticketNumber,
    this.preview,
    this.result,
    this.failureType,
    this.failureCode,
  });

  const TicketCancellationState.initial() : this();

  const TicketCancellationState.unauthenticated()
    : this(status: TicketCancellationStatus.unauthenticated);

  final TicketCancellationStatus status;
  final String? ticketNumber;
  final CancellationPreviewEntity? preview;
  final CancelTicketResultEntity? result;
  final FailureType? failureType;
  final String? failureCode;

  bool get isLoadingPreview => status == TicketCancellationStatus.loadingPreview;
  bool get isSubmitting => status == TicketCancellationStatus.submitting;
  bool get canSubmit =>
      status == TicketCancellationStatus.previewLoaded &&
      (preview?.isEligible ?? false);
  bool get canRetry =>
      status == TicketCancellationStatus.failure &&
      (failureType == FailureType.database ||
          failureType == FailureType.unknown);

  @override
  List<Object?> get props => <Object?>[
    status,
    ticketNumber,
    preview,
    result,
    failureType,
    failureCode,
  ];

  @override
  String toString() =>
      'TicketCancellationState(status: $status, ticketNumber: $ticketNumber, hasPreview: ${preview != null}, hasResult: ${result != null}, failureType: $failureType, failureCode: $failureCode)';
}
