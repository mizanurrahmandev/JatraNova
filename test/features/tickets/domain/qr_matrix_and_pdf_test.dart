import 'dart:convert';
import 'dart:io';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/data/services/e_ticket_pdf_exporter_impl.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_e_ticket_pdf_exporter.dart';
import 'package:jatra_nova/features/tickets/domain/services/qr_matrix_encoder.dart';

void main() {
  const sampleRawToken = 'AbCdEfGhIjKlMnOpQrStUvWxYz0123456789_-AbCdE';

  group('QrMatrixEncoder', () {
    test('encodes 43-char opaque QR token into deterministic 29x29 V3 ISO matrix without exposing raw token in toString',
        () {
      final matrix1 = QrMatrixEncoder.encode(sampleRawToken);
      final matrix2 = QrMatrixEncoder.encode(sampleRawToken);

      expect(matrix1, matrix2);
      expect(matrix1.version, 3);
      expect(matrix1.dimension, 29);
      expect(matrix1.toString(), isNot(contains(sampleRawToken)));

      // Top-left, top-right, bottom-left 7x7 finder outer borders & centers.
      for (final (int r0, int c0) in const <(int, int)>[
        (0, 0),
        (0, 22),
        (22, 0),
      ]) {
        expect(matrix1.isDark(r0, c0), isTrue);
        expect(matrix1.isDark(r0 + 6, c0 + 6), isTrue);
        expect(matrix1.isDark(r0 + 1, c0 + 1), isFalse);
        expect(matrix1.isDark(r0 + 3, c0 + 3), isTrue);
      }

      // Mandatory dark module at (4 * version + 9, 8) = (21, 8).
      expect(matrix1.isDark(4 * 3 + 9, 8), isTrue);
    });

    test('rejects empty and oversized payloads safely', () {
      expect(() => QrMatrixEncoder.encode(''), throwsArgumentError);
      expect(() => QrMatrixEncoder.encode('x' * 120), throwsArgumentError);
    });
  });

  group('ETicketPdfExporterImpl', () {
    final now = DateTime.utc(2026, 12, 18, 8, 0);

    ETicketEntity buildTicket({
      required bool connecting,
      required ETicketQrState qrState,
      String holderName = 'Rahim Uddin',
      String routeOrigin = 'Dhaka',
      String routeDest = 'Chattogram',
      bool includeMatrix = true,
    }) {
      return ETicketEntity(
        ticketNumber: 'TKT-20261216-12345',
        bookingNumber: 'JN-20261216-ABCDE',
        bookingType: connecting ? BookingType.connecting : BookingType.direct,
        bookingStatus: BookingStatus.confirmed,
        ticketStatus: qrState == ETicketQrState.notEligibleStatus
            ? TicketStatus.cancelled
            : TicketStatus.issued,
        holderName: holderName,
        holderMobile: '+8801712345678',
        isOwnerAuthenticated: false,
        originalTicketPriceMinor: connecting ? 100000 : 65000,
        issuedAt: now,
        qrState: qrState,
        qrMatrix: includeMatrix ? QrMatrixEncoder.encode(sampleRawToken) : null,
        legs: <ETicketLegEntity>[
          ETicketLegEntity(
            legOrder: 1,
            busName: 'Coastal Express',
            busType: 'non_ac',
            operatorName: 'Demo Line',
            originName: routeOrigin,
            destinationName: connecting ? 'Rangpur' : routeDest,
            boardingPoint: 'Gabtoli',
            dropOffPoint: connecting ? 'Modern More' : 'Dampara',
            departureAt: now.add(const Duration(hours: 24)),
            arrivalAt: now.add(const Duration(hours: 29)),
            seatNumber: 'A1',
            boardingStatus: TicketLegBoardingStatus.pending,
            transferPoint: connecting ? 'Rangpur' : null,
            bufferMinutes: connecting ? 60 : null,
          ),
          if (connecting)
            ETicketLegEntity(
              legOrder: 2,
              busName: 'North Shuttle',
              busType: 'ac_business',
              operatorName: 'Demo Line',
              originName: 'Rangpur',
              destinationName: 'Bogura',
              boardingPoint: 'Modern More',
              dropOffPoint: 'Satmatha',
              departureAt: now.add(const Duration(hours: 30)),
              arrivalAt: now.add(const Duration(hours: 32)),
              seatNumber: 'B2',
              boardingStatus: TicketLegBoardingStatus.pending,
              transferPoint: 'Rangpur',
              bufferMinutes: 60,
            ),
        ],
      );
    }

    test('exports valid %PDF-1.4 file with connecting legs, vector QR, no secrets/UUIDs, and clean Bangla ASCII fallback',
        () async {
      final tempRoot = await Directory.systemTemp.createTemp('jatra_pdf_test_');
      addTearDown(() async {
        if (await tempRoot.exists()) {
          await tempRoot.delete(recursive: true);
        }
      });

      final exporter = ETicketPdfExporterImpl.withDirectoryProvider(
        () async => tempRoot,
      );

      final result = await exporter.exportTicketPdf(
        ticket: buildTicket(
          connecting: true,
          qrState: ETicketQrState.valid,
          holderName: 'রহিম উদ্দিন',
        ),
        languageCode: 'bn',
      );

      final exported = result.getOrElse(() => throw AssertionError('Expected PDF'));
      expect(exported.includedQr, isTrue);
      expect(exported.usedAsciiFallback, isTrue);
      expect(exported.byteLength, greaterThan(500));

      final bytes = await File(exported.filePath).readAsBytes();
      final pdfText = latin1.decode(bytes);
      expect(pdfText, startsWith('%PDF-1.4'));
      expect(pdfText, endsWith('%%EOF\n'));
      expect(pdfText, contains('TKT-20261216-12345'));
      expect(pdfText, contains('JN-20261216-ABCDE'));
      expect(pdfText, contains('LEG 1:'));
      expect(pdfText, contains('LEG 2:'));
      expect(pdfText, contains('Transfer Hub: Rangpur'));
      expect(pdfText, contains('re f'));
      expect(pdfText, isNot(contains(sampleRawToken)));
    });

    test('omits QR rectangles when QR is revoked or ticket cancelled, and fails gracefully on directory error',
        () async {
      final exporter = ETicketPdfExporterImpl.withDirectoryProvider(
        () async => throw const FileSystemException('Disk full'),
      );

      final builtCancelled = exporter.buildPdfBytes(
        ticket: buildTicket(
          connecting: false,
          qrState: ETicketQrState.notEligibleStatus,
          includeMatrix: false,
        ),
        languageCode: 'en',
      );
      expect(builtCancelled.includedQr, isFalse);
      expect(latin1.decode(builtCancelled.bytes), contains('QR UNAVAILABLE'));

      final failExport = await exporter.exportTicketPdf(
        ticket: buildTicket(connecting: false, qrState: ETicketQrState.valid),
        languageCode: 'en',
      );
      expect(
        failExport,
        const Left<Failure, ETicketPdfExportResult>(
          Failure(type: FailureType.database, code: 'pdf_storage_unavailable'),
        ),
      );
    });
  });
}
