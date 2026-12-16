import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_cancellation_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';

enum DemoRefundStatus {
  initial,
  unauthenticated,
  loading,
  loaded,
  submitting,
  success,
  failure,
}

/// Immutable presentation state for Demo Refund Status & manual completion
/// (`Phase 2.6A Step 4`, `D2`).
///
/// Reuses existing domain read models ([TicketCancellationSummaryEntity],
/// [BookingPaymentStatus], [DemoRefundCompletionResultEntity]) without storing
/// SQLite UUIDs, payment credentials, QR tokens, or owner IDs.
class DemoRefundState extends Equatable {
  const DemoRefundState({
    this.status = DemoRefundStatus.initial,
    this.ticketNumber,
    this.bookingNumber,
    this.languageCode = AppConstants.defaultLanguageCode,
    this.originalTicketPriceMinor,
    this.bookingPaymentStatus,
    this.cancellationSummary,
    this.completionResult,
    this.failureType,
    this.failureCode,
  });

  const DemoRefundState.initial({
    String languageCode = AppConstants.defaultLanguageCode,
  }) : this(languageCode: languageCode);

  const DemoRefundState.unauthenticated({
    String languageCode = AppConstants.defaultLanguageCode,
  }) : this(
         status: DemoRefundStatus.unauthenticated,
         languageCode: languageCode,
       );

  final DemoRefundStatus status;
  final String? ticketNumber;
  final String? bookingNumber;
  final String languageCode;
  final int? originalTicketPriceMinor;
  final BookingPaymentStatus? bookingPaymentStatus;
  final TicketCancellationSummaryEntity? cancellationSummary;
  final DemoRefundCompletionResultEntity? completionResult;
  final FailureType? failureType;
  final String? failureCode;

  bool get isLoading => status == DemoRefundStatus.loading;
  bool get isSubmitting => status == DemoRefundStatus.submitting;
  bool get isPendingDemo =>
      status != DemoRefundStatus.success &&
      cancellationSummary?.refundStatus == TicketRefundStatus.refundPendingDemo;
  bool get isCompletedDemo =>
      status == DemoRefundStatus.success ||
      cancellationSummary?.refundStatus ==
          TicketRefundStatus.refundCompletedDemo;
  bool get isNoRefundApplicable =>
      cancellationSummary?.refundStatus ==
      TicketRefundStatus.noRefundApplicable;
  bool get canSimulateCompletion =>
      status == DemoRefundStatus.loaded &&
      cancellationSummary?.refundStatus == TicketRefundStatus.refundPendingDemo;
  bool get canRetry =>
      status == DemoRefundStatus.failure &&
      (failureType == FailureType.database ||
          failureType == FailureType.unknown);

  @override
  List<Object?> get props => <Object?>[
    status,
    ticketNumber,
    bookingNumber,
    languageCode,
    originalTicketPriceMinor,
    bookingPaymentStatus,
    cancellationSummary,
    completionResult,
    failureType,
    failureCode,
  ];

  @override
  String toString() =>
      'DemoRefundState(status: $status, ticketNumber: $ticketNumber, bookingNumber: $bookingNumber, bookingPaymentStatus: $bookingPaymentStatus, refundStatus: ${cancellationSummary?.refundStatus}, hasCompletionResult: ${completionResult != null}, failureType: $failureType, failureCode: $failureCode)';
}
