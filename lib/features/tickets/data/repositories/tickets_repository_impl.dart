import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/domain/validators/auth_input_normalizer.dart';
import 'package:jatra_nova/features/tickets/data/datasources/tickets_local_datasource.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/repositories/i_tickets_repository.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_qr_token_service.dart';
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
          guestTicket.ticketStatus == TicketStatus.issued &&
          guestTicket.bookingStatus == BookingStatus.confirmed;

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
}
