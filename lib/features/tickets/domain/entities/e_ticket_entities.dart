import 'package:equatable/equatable.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/qr_matrix_encoder.dart';

/// Route arguments for opening the passenger-facing E-Ticket Viewer
/// (`RoutePath.eTicket`).
///
/// Intentionally excludes raw QR tokens, token hashes, encryption keys, and
/// database UUIDs (`Phase 2.4C Decision 5`).
class ETicketViewerArgs extends Equatable {
  const ETicketViewerArgs({
    required this.ticketNumber,
    this.guestMobile,
    this.bookingNumberHint,
  });

  final String ticketNumber;
  final String? guestMobile;
  final String? bookingNumberHint;

  bool get isValid => ticketNumber.trim().isNotEmpty;

  @override
  List<Object?> get props => <Object?>[
    ticketNumber,
    guestMobile,
    bookingNumberHint,
  ];
}

/// Resolution status of a ticket's boarding QR code when opened or reopened.
enum ETicketQrState {
  valid,
  revokedOrMissing,
  decryptionFailed,
  notEligibleStatus,
}

/// Authoritative ticket leg snapshot displayed in the E-Ticket Viewer.
typedef ETicketLegEntity = GuestTicketLegEntity;

/// Authoritative passenger-facing E-Ticket aggregate loaded from SQLite and
/// optionally carrying a decrypted, in-memory [qrMatrix] for display/PDF.
///
/// Intentionally omits SQLite internal UUIDs, encrypted tokens, token hashes,
/// and raw QR token strings (`toString()` never prints QR payload data).
class ETicketEntity extends Equatable {
  const ETicketEntity({
    required this.ticketNumber,
    required this.bookingNumber,
    required this.bookingType,
    required this.bookingStatus,
    required this.ticketStatus,
    required this.holderName,
    required this.holderMobile,
    required this.isOwnerAuthenticated,
    required this.originalTicketPriceMinor,
    required this.issuedAt,
    required this.legs,
    required this.qrState,
    this.qrMatrix,
  });

  final String ticketNumber;
  final String bookingNumber;
  final BookingType bookingType;
  final BookingStatus bookingStatus;
  final TicketStatus ticketStatus;
  final String holderName;
  final String holderMobile;
  final bool isOwnerAuthenticated;
  final int originalTicketPriceMinor;
  final DateTime issuedAt;
  final List<ETicketLegEntity> legs;
  final ETicketQrState qrState;
  final QrCodeMatrix? qrMatrix;

  bool get isConnecting => bookingType == BookingType.connecting;
  bool get hasValidQr => qrState == ETicketQrState.valid && qrMatrix != null;

  /// Masks middle digits when displaying passenger mobile on the E-Ticket
  /// summary while preserving last 4 digits for visual confirmation.
  String get maskedHolderMobile {
    final trimmed = holderMobile.trim();
    if (trimmed.length <= 6) return trimmed;
    final prefix = trimmed.substring(0, 5);
    final suffix = trimmed.substring(trimmed.length - 4);
    final maskedLen = trimmed.length - 9;
    final stars = maskedLen > 0 ? List<String>.filled(maskedLen, '*').join() : '***';
    return '$prefix$stars$suffix';
  }

  @override
  List<Object?> get props => <Object?>[
    ticketNumber,
    bookingNumber,
    bookingType,
    bookingStatus,
    ticketStatus,
    holderName,
    holderMobile,
    isOwnerAuthenticated,
    originalTicketPriceMinor,
    issuedAt,
    legs,
    qrState,
    qrMatrix,
  ];
}

enum ETicketLoadStatus { found, revokedExchanged, accessDenied, notFound }

class ETicketLoadResult extends Equatable {
  const ETicketLoadResult._({required this.status, this.ticket});

  const ETicketLoadResult.found(ETicketEntity ticket)
    : this._(status: ETicketLoadStatus.found, ticket: ticket);

  const ETicketLoadResult.revokedExchanged()
    : this._(status: ETicketLoadStatus.revokedExchanged);

  const ETicketLoadResult.accessDenied()
    : this._(status: ETicketLoadStatus.accessDenied);

  const ETicketLoadResult.notFound() : this._(status: ETicketLoadStatus.notFound);

  final ETicketLoadStatus status;
  final ETicketEntity? ticket;

  @override
  List<Object?> get props => <Object?>[status, ticket];
}
