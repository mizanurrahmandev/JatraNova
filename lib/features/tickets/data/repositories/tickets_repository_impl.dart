import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/domain/validators/auth_input_normalizer.dart';
import 'package:jatra_nova/features/tickets/data/datasources/tickets_local_datasource.dart';
import 'package:jatra_nova/features/tickets/domain/entities/booking_history_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/my_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_cancellation_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/domain/repositories/i_tickets_repository.dart';
import 'package:jatra_nova/features/tickets/domain/services/booking_history_classifier.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_qr_token_service.dart';
import 'package:jatra_nova/features/tickets/domain/services/my_ticket_classifier.dart';
import 'package:jatra_nova/features/tickets/domain/services/qr_matrix_encoder.dart';
import 'package:sqflite/sqflite.dart';

@LazySingleton(as: ITicketsRepository)
class TicketsRepositoryImpl implements ITicketsRepository {
  TicketsRepositoryImpl(this._localDataSource, this._qrTokenService);

  final ITicketsLocalDataSource _localDataSource;
  final IQrTokenService _qrTokenService;

  @override
  Future<Either<Failure, GuestTicketLookupResult>> lookupGuestTicket({
    required String ticketNumber,
    required String mobileNumber,
    required String languageCode,
  }) async {
    final trimmedTicketNumber = ticketNumber.trim();
    if (trimmedTicketNumber.isEmpty) {
      return const Left<Failure, GuestTicketLookupResult>(
        Failure(type: FailureType.validation, code: 'ticket_number_required'),
      );
    }

    final normalizedMobile = AuthInputNormalizer.normalizeBangladeshMobile(
      mobileNumber,
    );
    if (normalizedMobile == null) {
      return const Left<Failure, GuestTicketLookupResult>(
        Failure(type: FailureType.validation, code: 'mobile_invalid'),
      );
    }

    try {
      final record = await _localDataSource.lookupTicketByNumberAndMobile(
        ticketNumber: trimmedTicketNumber,
        normalizedMobile: normalizedMobile,
        languageCode: languageCode,
      );

      if (record == null) {
        return const Right<Failure, GuestTicketLookupResult>(
          GuestTicketLookupResult.notFound(),
        );
      }

      if (record.isRevokedExchanged) {
        return const Right<Failure, GuestTicketLookupResult>(
          GuestTicketLookupResult.revokedExchanged(),
        );
      }

      return Right<Failure, GuestTicketLookupResult>(
        GuestTicketLookupResult.found(record.ticket!.toEntity()),
      );
    } on DatabaseException {
      return const Left<Failure, GuestTicketLookupResult>(
        Failure(type: FailureType.database, code: 'database_error'),
      );
    } catch (_) {
      return const Left<Failure, GuestTicketLookupResult>(
        Failure(type: FailureType.unknown, code: 'ticket_lookup_failed'),
      );
    }
  }

  @override
  Future<Either<Failure, MyTicketsLoadResult>> loadAuthenticatedTickets({
    required String authenticatedUserId,
    required MyTicketsFilter filter,
    required String languageCode,
    int? nowUtcMs,
  }) async {
    final trimmedUserId = authenticatedUserId.trim();
    if (trimmedUserId.isEmpty) {
      return const Left<Failure, MyTicketsLoadResult>(
        Failure(type: FailureType.unauthorized, code: 'auth_required'),
      );
    }

    final effectiveNowUtcMs =
        nowUtcMs ?? DateTime.now().toUtc().millisecondsSinceEpoch;

    try {
      final models = await _localDataSource.loadTicketsForOwner(
        authenticatedUserId: trimmedUserId,
        languageCode: languageCode,
      );

      final allTickets = models
          .map((model) => model.toEntity(nowUtcMs: effectiveNowUtcMs))
          .toList(growable: false);

      final filtered = allTickets
          .where(
            (MyTicketSummaryEntity ticket) => MyTicketClassifier.matchesFilter(
              category: ticket.category,
              filter: filter,
            ),
          )
          .toList(growable: false);

      final sorted = MyTicketClassifier.sortTickets(
        tickets: filtered,
        filter: filter,
      );

      return Right<Failure, MyTicketsLoadResult>(
        MyTicketsLoadResult(
          filter: filter,
          tickets: sorted,
          totalOwnedCount: allTickets.length,
        ),
      );
    } on DatabaseException {
      return const Left<Failure, MyTicketsLoadResult>(
        Failure(type: FailureType.database, code: 'database_error'),
      );
    } catch (_) {
      return const Left<Failure, MyTicketsLoadResult>(
        Failure(type: FailureType.unknown, code: 'ticket_list_failed'),
      );
    }
  }

  @override
  Future<Either<Failure, ETicketLoadResult>> loadETicket({
    required String ticketNumber,
    String? authenticatedUserId,
    String? guestMobile,
    required String languageCode,
  }) async {
    final trimmedTicketNumber = ticketNumber.trim();
    if (trimmedTicketNumber.isEmpty) {
      return const Left<Failure, ETicketLoadResult>(
        Failure(type: FailureType.validation, code: 'ticket_number_required'),
      );
    }

    final trimmedUserId = authenticatedUserId?.trim();
    String? normalizedGuestMobile;
    if (trimmedUserId == null || trimmedUserId.isEmpty) {
      if (guestMobile == null || guestMobile.trim().isEmpty) {
        return const Right<Failure, ETicketLoadResult>(
          ETicketLoadResult.accessDenied(),
        );
      }
      normalizedGuestMobile = AuthInputNormalizer.normalizeBangladeshMobile(
        guestMobile,
      );
      if (normalizedGuestMobile == null) {
        return const Left<Failure, ETicketLoadResult>(
          Failure(type: FailureType.validation, code: 'mobile_invalid'),
        );
      }
    }

    try {
      final record = await _localDataSource.loadETicketRecord(
        ticketNumber: trimmedTicketNumber,
        authenticatedUserId:
            (trimmedUserId != null && trimmedUserId.isNotEmpty)
            ? trimmedUserId
            : null,
        normalizedGuestMobile: normalizedGuestMobile,
        languageCode: languageCode,
      );

      if (record == null) {
        return const Right<Failure, ETicketLoadResult>(
          ETicketLoadResult.notFound(),
        );
      }
      if (record.isAccessDenied) {
        return const Right<Failure, ETicketLoadResult>(
          ETicketLoadResult.accessDenied(),
        );
      }
      if (record.isRevokedExchanged) {
        return const Right<Failure, ETicketLoadResult>(
          ETicketLoadResult.revokedExchanged(),
        );
      }

      final guestTicket = record.ticket!.toEntity();
      final isStatusEligible =
          MyTicketClassifier.isTicketStatusEligibleForActiveQr(
        ticketStatus: guestTicket.ticketStatus,
        bookingStatus: guestTicket.bookingStatus,
        legs: guestTicket.legs,
      );

      var qrState = ETicketQrState.notEligibleStatus;
      QrCodeMatrix? qrMatrix;

      if (isStatusEligible) {
        final tokenHash = record.activeQrTokenHash;
        final encryptedToken = record.activeEncryptedQrToken;
        final keyVersion = record.activeQrKeyVersion;

        if (tokenHash == null || encryptedToken == null || keyVersion == null) {
          qrState = ETicketQrState.revokedOrMissing;
        } else {
          final recovered = await _qrTokenService.recoverAndVerify(
            ticketId: record.ticketId!,
            encryptedToken: encryptedToken,
            keyVersion: keyVersion,
            expectedTokenHash: tokenHash,
          );
          recovered.fold(
            (_) => qrState = ETicketQrState.decryptionFailed,
            (String rawToken) {
              try {
                qrMatrix = QrMatrixEncoder.encode(rawToken);
                qrState = ETicketQrState.valid;
              } catch (_) {
                qrMatrix = null;
                qrState = ETicketQrState.decryptionFailed;
              }
            },
          );
        }
      }

      return Right<Failure, ETicketLoadResult>(
        ETicketLoadResult.found(
          ETicketEntity(
            ticketNumber: guestTicket.ticketNumber,
            bookingNumber: guestTicket.bookingNumber,
            bookingType: guestTicket.bookingType,
            bookingStatus: guestTicket.bookingStatus,
            ticketStatus: guestTicket.ticketStatus,
            holderName: guestTicket.holderName,
            holderMobile: guestTicket.holderMobile,
            isOwnerAuthenticated: record.isOwnerAuthenticated,
            originalTicketPriceMinor: guestTicket.originalTicketPriceMinor,
            issuedAt: guestTicket.issuedAt,
            legs: guestTicket.legs,
            qrState: qrState,
            qrMatrix: qrMatrix,
          ),
        ),
      );
    } on DatabaseException {
      return const Left<Failure, ETicketLoadResult>(
        Failure(type: FailureType.database, code: 'database_error'),
      );
    } catch (_) {
      return const Left<Failure, ETicketLoadResult>(
        Failure(type: FailureType.unknown, code: 'ticket_lookup_failed'),
      );
    }
  }

  @override
  Future<Either<Failure, TicketDetailsLoadResult>> loadAuthenticatedTicketDetails({
    required String authenticatedUserId,
    required String ticketNumber,
    required String languageCode,
  }) async {
    final trimmedTicketNumber = ticketNumber.trim();
    if (trimmedTicketNumber.isEmpty) {
      return const Left<Failure, TicketDetailsLoadResult>(
        Failure(type: FailureType.validation, code: 'ticket_number_required'),
      );
    }

    final trimmedUserId = authenticatedUserId.trim();
    if (trimmedUserId.isEmpty) {
      return const Left<Failure, TicketDetailsLoadResult>(
        Failure(type: FailureType.unauthorized, code: 'auth_required'),
      );
    }

    try {
      final record = await _localDataSource.loadAuthenticatedTicketDetails(
        authenticatedUserId: trimmedUserId,
        ticketNumber: trimmedTicketNumber,
        languageCode: languageCode,
      );
      return _mapDetailsRecord(record, includeHolderEmail: true);
    } on DatabaseException {
      return const Left<Failure, TicketDetailsLoadResult>(
        Failure(type: FailureType.database, code: 'database_error'),
      );
    } catch (_) {
      return const Left<Failure, TicketDetailsLoadResult>(
        Failure(type: FailureType.unknown, code: 'ticket_details_failed'),
      );
    }
  }

  @override
  Future<Either<Failure, TicketDetailsLoadResult>> loadGuestTicketDetails({
    required String ticketNumber,
    required String mobileNumber,
    required String languageCode,
  }) async {
    final trimmedTicketNumber = ticketNumber.trim();
    if (trimmedTicketNumber.isEmpty) {
      return const Left<Failure, TicketDetailsLoadResult>(
        Failure(type: FailureType.validation, code: 'ticket_number_required'),
      );
    }

    final normalizedMobile = AuthInputNormalizer.normalizeBangladeshMobile(
      mobileNumber,
    );
    if (normalizedMobile == null) {
      return const Left<Failure, TicketDetailsLoadResult>(
        Failure(type: FailureType.validation, code: 'mobile_invalid'),
      );
    }

    try {
      final record = await _localDataSource.loadGuestTicketDetails(
        ticketNumber: trimmedTicketNumber,
        normalizedMobile: normalizedMobile,
        languageCode: languageCode,
      );
      return _mapDetailsRecord(record, includeHolderEmail: false);
    } on DatabaseException {
      return const Left<Failure, TicketDetailsLoadResult>(
        Failure(type: FailureType.database, code: 'database_error'),
      );
    } catch (_) {
      return const Left<Failure, TicketDetailsLoadResult>(
        Failure(type: FailureType.unknown, code: 'ticket_details_failed'),
      );
    }
  }

  Either<Failure, TicketDetailsLoadResult> _mapDetailsRecord(
    TicketDetailsDataRecord? record, {
    required bool includeHolderEmail,
  }) {
    if (record == null) {
      return const Right<Failure, TicketDetailsLoadResult>(
        TicketDetailsLoadResult.notFound(),
      );
    }
    if (record.isRevokedExchanged) {
      return const Right<Failure, TicketDetailsLoadResult>(
        TicketDetailsLoadResult.revokedExchanged(),
      );
    }
    return Right<Failure, TicketDetailsLoadResult>(
      TicketDetailsLoadResult.found(
        record.details!.toEntity(includeHolderEmail: includeHolderEmail),
      ),
    );
  }

  @override
  Future<Either<Failure, BookingHistoryLoadResult>>
  loadAuthenticatedBookingHistory({
    required String authenticatedUserId,
    required BookingHistoryFilter filter,
    required String languageCode,
    int? nowUtcMs,
  }) async {
    final trimmedUserId = authenticatedUserId.trim();
    if (trimmedUserId.isEmpty) {
      return const Left<Failure, BookingHistoryLoadResult>(
        Failure(type: FailureType.unauthorized, code: 'auth_required'),
      );
    }

    final effectiveNowUtcMs =
        nowUtcMs ?? DateTime.now().toUtc().millisecondsSinceEpoch;

    try {
      final models = await _localDataSource.loadBookingHistoryForUser(
        authenticatedUserId: trimmedUserId,
        languageCode: languageCode,
      );

      final allEntries = models
          .map((model) => model.toEntity(nowUtcMs: effectiveNowUtcMs))
          .toList(growable: false);

      final filtered = allEntries
          .where(
            (BookingHistoryEntryEntity entry) =>
                BookingHistoryClassifier.matchesFilter(
                  entry: entry,
                  filter: filter,
                ),
          )
          .toList(growable: false);

      final sorted = BookingHistoryClassifier.sortEntries(
        entries: filtered,
        filter: filter,
      );

      return Right<Failure, BookingHistoryLoadResult>(
        BookingHistoryLoadResult(
          filter: filter,
          entries: sorted,
          totalBookingCount: allEntries.length,
        ),
      );
    } on DatabaseException {
      return const Left<Failure, BookingHistoryLoadResult>(
        Failure(type: FailureType.database, code: 'database_error'),
      );
    } catch (_) {
      return const Left<Failure, BookingHistoryLoadResult>(
        Failure(type: FailureType.unknown, code: 'booking_history_failed'),
      );
    }
  }

  @override
  Future<Either<Failure, CancellationPreviewEntity>>
  loadAuthenticatedCancellationPreview({
    required String authenticatedUserId,
    required String ticketNumber,
    required int nowUtcMs,
  }) {
    return _guardAuthenticatedTicketAction<CancellationPreviewEntity>(
      authenticatedUserId: authenticatedUserId,
      ticketNumber: ticketNumber,
      unknownErrorCode: 'cancellation_preview_failed',
      action: (String userId, String trimmedTicket) =>
          _localDataSource.loadAuthenticatedCancellationPreview(
            authenticatedUserId: userId,
            ticketNumber: trimmedTicket,
            nowUtcMs: nowUtcMs,
          ),
    );
  }

  @override
  Future<Either<Failure, CancelTicketResultEntity>> cancelAuthenticatedTicket({
    required String authenticatedUserId,
    required String ticketNumber,
    String? reason,
    required String languageCode,
    required int nowUtcMs,
  }) {
    return _guardAuthenticatedTicketAction<CancelTicketResultEntity>(
      authenticatedUserId: authenticatedUserId,
      ticketNumber: ticketNumber,
      unknownErrorCode: 'ticket_cancellation_failed',
      action: (String userId, String trimmedTicket) =>
          _localDataSource.cancelAuthenticatedTicket(
            authenticatedUserId: userId,
            ticketNumber: trimmedTicket,
            reason: reason,
            languageCode: languageCode,
            nowUtcMs: nowUtcMs,
          ),
    );
  }

  @override
  Future<Either<Failure, DemoRefundCompletionResultEntity>>
  completeAuthenticatedDemoRefund({
    required String authenticatedUserId,
    required String ticketNumber,
    required String languageCode,
    required int nowUtcMs,
  }) {
    return _guardAuthenticatedTicketAction<DemoRefundCompletionResultEntity>(
      authenticatedUserId: authenticatedUserId,
      ticketNumber: ticketNumber,
      unknownErrorCode: 'demo_refund_completion_failed',
      action: (String userId, String trimmedTicket) =>
          _localDataSource.completeAuthenticatedDemoRefund(
            authenticatedUserId: userId,
            ticketNumber: trimmedTicket,
            languageCode: languageCode,
            nowUtcMs: nowUtcMs,
          ),
    );
  }

  Future<Either<Failure, T>> _guardAuthenticatedTicketAction<T>({
    required String authenticatedUserId,
    required String ticketNumber,
    required String unknownErrorCode,
    required Future<T> Function(String userId, String ticketNumber) action,
  }) async {
    final trimmedUserId = authenticatedUserId.trim();
    if (trimmedUserId.isEmpty) {
      return Left<Failure, T>(
        const Failure(type: FailureType.unauthorized, code: 'auth_required'),
      );
    }

    final trimmedTicketNumber = ticketNumber.trim();
    if (trimmedTicketNumber.isEmpty) {
      return Left<Failure, T>(
        const Failure(
          type: FailureType.validation,
          code: 'ticket_number_required',
        ),
      );
    }

    try {
      final result = await action(trimmedUserId, trimmedTicketNumber);
      return Right<Failure, T>(result);
    } on TicketsLocalException catch (e) {
      return Left<Failure, T>(e.failure);
    } on DatabaseException {
      return Left<Failure, T>(
        const Failure(type: FailureType.database, code: 'database_error'),
      );
    } catch (_) {
      return Left<Failure, T>(
        Failure(type: FailureType.unknown, code: unknownErrorCode),
      );
    }
  }
}
