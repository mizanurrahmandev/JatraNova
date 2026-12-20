import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';

enum TicketDetailsStatus {
  initial,
  unauthenticated,
  loading,
  loaded,
  notFound,
  revokedExchanged,
  failure,
}

/// Immutable presentation state for Ticket Details (`Phase 2.5 Step 2.6`).
///
/// Intentionally stores only the authoritative [TicketDetailsEntity] (or safe
/// status/failure identifiers) and never retains verification mobile numbers,
/// QR tokens, encrypted payloads, or raw exception strings.
class TicketDetailsState extends Equatable {
  const TicketDetailsState({
    this.status = TicketDetailsStatus.initial,
    this.ticketNumber,
    this.languageCode = AppConstants.defaultLanguageCode,
    this.details,
    this.ticketFlexEligibility,
    this.isTrackingEligible = false,
    this.failureType,
    this.failureCode,
  });

  const TicketDetailsState.initial() : this();

  const TicketDetailsState.unauthenticated({
    String languageCode = AppConstants.defaultLanguageCode,
  }) : this(
         status: TicketDetailsStatus.unauthenticated,
         languageCode: languageCode,
       );

  final TicketDetailsStatus status;
  final String? ticketNumber;
  final String languageCode;
  final TicketDetailsEntity? details;
  final TicketFlexEligibilityEntity? ticketFlexEligibility;
  final bool isTrackingEligible;
  final FailureType? failureType;
  final String? failureCode;

  bool get isLoading => status == TicketDetailsStatus.loading;
  bool get canRetry => status == TicketDetailsStatus.failure;

  @override
  List<Object?> get props => <Object?>[
    status,
    ticketNumber,
    languageCode,
    details,
    ticketFlexEligibility,
    isTrackingEligible,
    failureType,
    failureCode,
  ];

  @override
  String toString() =>
      'TicketDetailsState(status: $status, ticketNumber: $ticketNumber, languageCode: $languageCode, hasDetails: ${details != null}, failureType: $failureType, failureCode: $failureCode)';
}
