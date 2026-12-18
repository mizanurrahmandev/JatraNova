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

    test('encodes V1 through V5 short, realistic, long, and symbol dummy tokens with ISO structural patterns',
        () {
      final cases = <({String token, int version, int dim, int? align})>[
        (token: 'DUMMY_V1_1', version: 1, dim: 21, align: null),
        (token: 'DUMMY_V2_OPAQUE_TOKEN_24', version: 2, dim: 25, align: 18),
        (token: 'DUMMY_SYM_!@#\$-_+=?/~012', version: 2, dim: 25, align: 18),
        (
          token: 'TestDummyToken_0123456789_AbCdEfGhIjKlMnOpQ',
          version: 3,
          dim: 29,
          align: 22,
        ),
        (token: 'DUMMY_V4_${'A1b2C3d4E5' * 6}Z', version: 4, dim: 33, align: 26),
        (token: 'DUMMY_V5_MAX_${'x9Y8z7W6v5' * 9}123', version: 5, dim: 37, align: 30),
      ];

      for (final c in cases) {
        final matrix = QrMatrixEncoder.encode(c.token);
        expect(matrix.version, c.version);
        expect(matrix.dimension, c.dim);
        expect(matrix.toString(), isNot(contains(c.token)));

        // Three 7x7 finder patterns + 1-module light separators.
        for (final (int r0, int c0) in <(int, int)>[
          (0, 0),
          (0, c.dim - 7),
          (c.dim - 7, 0),
        ]) {
          expect(matrix.isDark(r0, c0), isTrue);
          expect(matrix.isDark(r0 + 6, c0 + 6), isTrue);
          expect(matrix.isDark(r0 + 1, c0 + 1), isFalse);
          expect(matrix.isDark(r0 + 3, c0 + 3), isTrue);
        }

        // Timing patterns (row 6 and col 6 alternating from 8..dim-9).
        for (var i = 8; i < c.dim - 8; i++) {
          expect(matrix.isDark(6, i), i.isEven);
          expect(matrix.isDark(i, 6), i.isEven);
        }

        // Alignment pattern for V2..V5.
        if (c.align != null) {
          final ac = c.align!;
          expect(matrix.isDark(ac, ac), isTrue);
          expect(matrix.isDark(ac - 1, ac - 1), isFalse);
          expect(matrix.isDark(ac - 2, ac - 2), isTrue);
        }

        // Mandatory dark module.
        expect(matrix.isDark(4 * c.version + 9, 8), isTrue);
      }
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
      expect(pdfText, contains('Journey Type: Same-Operator Transit'));
      expect(pdfText, contains('LEG 1:'));
      expect(pdfText, contains('LEG 2:'));
      expect(pdfText, contains('Transfer Point: Rangpur'));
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

    test('wraps long passenger names, ticket numbers, and journey details without overlapping QR and safely overwrites existing file',
        () async {
      final tempRoot = await Directory.systemTemp.createTemp('jatra_pdf_long_');
      addTearDown(() async {
        if (await tempRoot.exists()) {
          await tempRoot.delete(recursive: true);
        }
      });

      final exporter = ETicketPdfExporterImpl.withDirectoryProvider(
        () async => tempRoot,
      );

      final longTicket = ETicketEntity(
        ticketNumber: 'TKT-20261216-99887766554433221100',
        bookingNumber: 'JN-20261216-LONGREF99887766',
        bookingType: BookingType.connecting,
        bookingStatus: BookingStatus.confirmed,
        ticketStatus: TicketStatus.issued,
        holderName:
            'Muhammad Abdul Karim Chowdhury Al-Mansur Siddiqui Bangladesh',
        holderMobile: '+8801712345678',
        isOwnerAuthenticated: true,
        originalTicketPriceMinor: 150000,
        issuedAt: now,
        qrState: ETicketQrState.valid,
        qrMatrix: QrMatrixEncoder.encode(sampleRawToken),
        legs: <ETicketLegEntity>[
          ETicketLegEntity(
            legOrder: 1,
            busName: 'Scania Double-Decker Platinum Sleeper Coach 2026 Edition',
            busType: 'ac_sleeper',
            operatorName: 'Super Luxury Intercity Paribahan Express Limited',
            originName: 'Dhaka (Gabtoli Intercity Terminal Gate 4)',
            destinationName: 'Rangpur (Modern More Central Hub Bay 7)',
            boardingPoint: 'Gabtoli Intercity Terminal Counter #12, Platform B',
            dropOffPoint: 'Modern More Central Transfer Terminal Gate 3',
            departureAt: now.add(const Duration(hours: 24)),
            arrivalAt: now.add(const Duration(hours: 30)),
            seatNumber: 'U-D12',
            boardingStatus: TicketLegBoardingStatus.pending,
            transferPoint: 'Rangpur (Modern More Central Hub)',
            bufferMinutes: 60,
          ),
        ],
      );

      final firstRes = await exporter.exportTicketPdf(
        ticket: longTicket,
        languageCode: 'en',
      );
      final firstExport = firstRes.getOrElse(
        () => throw AssertionError('Expected long-text PDF export'),
      );
      final firstText = latin1.decode(
        await File(firstExport.filePath).readAsBytes(),
      );
      expect(firstText, startsWith('%PDF-1.4\n'));
      expect(firstText, contains('\nxref\n'));
      expect(firstText, contains('\ntrailer\n'));
      expect(firstText, endsWith('%%EOF\n'));
      // Long passenger name wraps across multiple Tj lines instead of overflowing.
      expect(
        firstText,
        contains('(Passenger: Muhammad Abdul Karim Chowdhury Al-Mansur Siddiqui) Tj'),
      );
      expect(firstText, contains('(Bangladesh) Tj'));
      expect(firstText, isNot(contains(sampleRawToken)));

      // Overwriting the same ticket PDF replaces previous contents cleanly.
      final updatedTicket = ETicketEntity(
        ticketNumber: longTicket.ticketNumber,
        bookingNumber: longTicket.bookingNumber,
        bookingType: longTicket.bookingType,
        bookingStatus: longTicket.bookingStatus,
        ticketStatus: longTicket.ticketStatus,
        holderName: 'Overwritten Holder',
        holderMobile: longTicket.holderMobile,
        isOwnerAuthenticated: longTicket.isOwnerAuthenticated,
        originalTicketPriceMinor: longTicket.originalTicketPriceMinor,
        issuedAt: longTicket.issuedAt,
        qrState: longTicket.qrState,
        qrMatrix: longTicket.qrMatrix,
        legs: longTicket.legs,
      );
      final overwriteRes = await exporter.exportTicketPdf(
        ticket: updatedTicket,
        languageCode: 'en',
      );
      final overwriteExport = overwriteRes.getOrElse(
        () => throw AssertionError('Expected overwrite PDF export'),
      );
      expect(overwriteExport.filePath, firstExport.filePath);
      final overwrittenText = latin1.decode(
        await File(overwriteExport.filePath).readAsBytes(),
      );
      expect(overwrittenText, contains('Passenger: Overwritten Holder'));
      expect(overwrittenText, isNot(contains('Bangladesh')));
      expect(overwrittenText, endsWith('%%EOF\n'));
    });
  });
}
