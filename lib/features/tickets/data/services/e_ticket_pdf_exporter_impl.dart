import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_e_ticket_pdf_exporter.dart';

typedef PdfOutputDirectoryProvider = Future<Directory> Function();

/// Dependency-free local `%PDF-1.4` generator and file exporter
/// (`Phase 2.4E Step 6`).
///
/// Uses Base-14 `Helvetica` / `Helvetica-Bold` Type1 fonts with vector QR
/// rectangle operators (`re f`), avoiding unapproved third-party PDF packages.
/// Non-ASCII Unicode scripts (such as Bangla glyph shaping) safely fall back
/// to ASCII-safe representations because Base-14 fonts do not embed
/// `NotoSansBengali` TrueType shaping.
@LazySingleton(as: IETicketPdfExporter)
class ETicketPdfExporterImpl implements IETicketPdfExporter {
  ETicketPdfExporterImpl() : _directoryProvider = _defaultDirectoryProvider;

  @visibleForTesting
  ETicketPdfExporterImpl.withDirectoryProvider(this._directoryProvider);

  final PdfOutputDirectoryProvider _directoryProvider;

  static Future<Directory> _defaultDirectoryProvider() async =>
      Directory.systemTemp;

  @override
  Future<Either<Failure, ETicketPdfExportResult>> exportTicketPdf({
    required ETicketEntity ticket,
    required String languageCode,
  }) async {
    try {
      final built = buildPdfBytes(ticket: ticket, languageCode: languageCode);
      if (built.bytes.isEmpty) {
        return const Left<Failure, ETicketPdfExportResult>(
          Failure(type: FailureType.unknown, code: 'pdf_generation_failed'),
        );
      }

      final baseDir = await _directoryProvider();
      final exportDir = Directory(
        '${baseDir.path}${Platform.pathSeparator}jatranova_tickets',
      );
      if (!await exportDir.exists()) {
        await exportDir.create(recursive: true);
      }

      final sanitizedNumber = ticket.ticketNumber.replaceAll(
        RegExp(r'[^A-Za-z0-9_-]'),
        '_',
      );
      final file = File(
        '${exportDir.path}${Platform.pathSeparator}JatraNova_$sanitizedNumber.pdf',
      );
      await file.writeAsBytes(built.bytes, flush: true);

      if (!await file.exists() || await file.length() <= 0) {
        return const Left<Failure, ETicketPdfExportResult>(
          Failure(type: FailureType.database, code: 'pdf_write_failed'),
        );
      }

      return Right<Failure, ETicketPdfExportResult>(
        ETicketPdfExportResult(
          filePath: file.path,
          byteLength: built.bytes.length,
          includedQr: built.includedQr,
          usedAsciiFallback: built.usedAsciiFallback,
        ),
      );
    } on FileSystemException {
      return const Left<Failure, ETicketPdfExportResult>(
        Failure(type: FailureType.database, code: 'pdf_storage_unavailable'),
      );
    } catch (_) {
      return const Left<Failure, ETicketPdfExportResult>(
        Failure(type: FailureType.unknown, code: 'pdf_generation_failed'),
      );
    }
  }

  @override
  ({List<int> bytes, bool includedQr, bool usedAsciiFallback}) buildPdfBytes({
    required ETicketEntity ticket,
    required String languageCode,
  }) {
    var usedAsciiFallback = false;
    String sanitize(String input, {String placeholder = 'N/A'}) {
      final buffer = StringBuffer();
      var hadNonAscii = false;
      for (final rune in input.runes) {
        if (rune >= 32 && rune <= 126) {
          buffer.writeCharCode(rune);
        } else if (rune == 0x09F3) {
          buffer.write('BDT ');
          hadNonAscii = true;
        } else if (rune == 0x2192) {
          buffer.write('->');
          hadNonAscii = true;
        } else if (rune == 0x2022 || rune == 0x00B7) {
          buffer.write(' | ');
          hadNonAscii = true;
        } else if (rune == 0x2013 || rune == 0x2014) {
          buffer.write('-');
          hadNonAscii = true;
        } else {
          hadNonAscii = true;
        }
      }
      if (hadNonAscii) {
        usedAsciiFallback = true;
      }
      final cleaned = buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
      return cleaned.isEmpty ? placeholder : cleaned;
    }

    String escapePdfString(String s) =>
        s.replaceAll(r'\', r'\\').replaceAll('(', r'\(').replaceAll(')', r'\)');

    final content = StringBuffer();
    void drawText(
      String raw,
      double x,
      double y, {
      bool bold = false,
      int size = 10,
      String rgb = '0.04 0.13 0.27',
    }) {
      final font = bold ? '/F2' : '/F1';
      final safe = escapePdfString(sanitize(raw));
      content.writeln('BT $rgb rg $font $size Tf $x $y Td ($safe) Tj ET');
    }

    void drawRule(double x1, double y, double x2) {
      content.writeln('0.88 0.91 0.94 RG 0.8 w $x1 $y m $x2 $y l S');
    }

    // Header bar (deep navy)
    content.writeln('0.07 0.23 0.44 rg 36 756 523 56 re f');
    drawText(
      'JatraNova - Demo E-Ticket',
      50,
      786,
      bold: true,
      size: 16,
      rgb: '1 1 1',
    );
    drawText(
      'Offline Local Demo Ticket (No real travel settlement)',
      50,
      768,
      size: 9,
      rgb: '0.85 0.91 0.98',
    );

    final statusLabel = switch (ticket.ticketStatus) {
      TicketStatus.issued => 'CONFIRMED / ISSUED',
      TicketStatus.used => 'USED',
      TicketStatus.partiallyUsed => 'PARTIALLY USED',
      TicketStatus.expired => 'EXPIRED',
      TicketStatus.revokedExchanged => 'EXCHANGED / REVOKED',
      TicketStatus.cancelled => 'CANCELLED',
      TicketStatus.invalidated => 'INVALIDATED',
    };

    drawText('Status: $statusLabel', 50, 730, bold: true, size: 11);
    drawText('Ticket Number: ${ticket.ticketNumber}', 50, 712, bold: true, size: 11);
    drawText('Booking Reference: ${ticket.bookingNumber}', 50, 696, size: 10);
    drawText(
      'Journey Type: ${ticket.isConnecting ? 'Same-Operator Connecting' : 'Direct'}',
      50,
      680,
      size: 10,
    );

    final taka = ticket.originalTicketPriceMinor ~/ AppConstants.poishaPerTaka;
    drawText('Passenger: ${ticket.holderName}', 50, 658, bold: true, size: 10);
    drawText('Mobile: ${ticket.maskedHolderMobile}', 50, 643, size: 10);
    drawText('Original Price: BDT $taka', 50, 628, size: 10);
    drawText(
      'Issued At: ${_formatAsciiDateTime(ticket.issuedAt)}',
      50,
      613,
      size: 10,
    );

    // Draw real QR modules ONLY when active and decrypted cleanly.
    final qrMatrix = ticket.qrMatrix;
    final includeQr = ticket.qrState == ETicketQrState.valid && qrMatrix != null;
    if (includeQr) {
      const boxX = 415.0;
      const boxY = 610.0;
      const boxSize = 132.0;
      const quietModules = 2;
      final totalModules = qrMatrix.dimension + (quietModules * 2);
      final modSize = boxSize / totalModules;

      // White quiet zone + light border.
      content.writeln('1 1 1 rg $boxX $boxY $boxSize $boxSize re f');
      content.writeln(
        '0.75 0.80 0.88 RG 0.8 w $boxX $boxY $boxSize $boxSize re S',
      );
      content.writeln('0 0 0 rg');
      for (var r = 0; r < qrMatrix.dimension; r++) {
        for (var c = 0; c < qrMatrix.dimension; c++) {
          if (!qrMatrix.isDark(r, c)) continue;
          final rx = boxX + (c + quietModules) * modSize;
          final ry =
              boxY + boxSize - (r + quietModules + 1) * modSize;
          content.writeln(
            '${rx.toStringAsFixed(2)} ${ry.toStringAsFixed(2)} '
            '${modSize.toStringAsFixed(2)} ${modSize.toStringAsFixed(2)} re f',
          );
        }
      }
      drawText('Show QR to bus staff', 428, 596, size: 9);
    } else {
      drawText(
        'QR UNAVAILABLE (${ticket.qrState.name})',
        385,
        665,
        bold: true,
        size: 9,
        rgb: '0.78 0.14 0.14',
      );
    }

    drawRule(48, 582, 548);

    var cursorY = 560.0;
    for (final leg in ticket.legs) {
      final header = ticket.isConnecting
          ? 'LEG ${leg.legOrder}: ${leg.originName} -> ${leg.destinationName}'
          : 'JOURNEY DETAILS: ${leg.originName} -> ${leg.destinationName}';
      drawText(header, 50, cursorY, bold: true, size: 11);
      cursorY -= 16;
      drawText(
        'Operator: ${leg.operatorName} | Coach: ${leg.busName} (${leg.busType})',
        50,
        cursorY,
      );
      cursorY -= 15;
      drawText('Seat: ${leg.seatNumber} | Boarding Status: ${leg.boardingStatus.name}', 50, cursorY);
      cursorY -= 15;
      drawText(
        'Departure: ${_formatAsciiDateTime(leg.departureAt)} | Boarding: ${leg.boardingPoint}',
        50,
        cursorY,
      );
      cursorY -= 15;
      drawText(
        'Arrival: ${_formatAsciiDateTime(leg.arrivalAt)} | Drop-off: ${leg.dropOffPoint}',
        50,
        cursorY,
      );
      if (leg.transferPoint != null && leg.transferPoint!.isNotEmpty) {
        cursorY -= 15;
        final waitLabel = leg.bufferMinutes != null
            ? ' (Wait: ${leg.bufferMinutes} min)'
            : '';
        drawText('Transfer Hub: ${leg.transferPoint}$waitLabel', 50, cursorY);
      }
      cursorY -= 22;
      drawRule(48, cursorY + 8, 548);
    }

    if (usedAsciiFallback) {
      drawText(
        'Note: Exported PDF uses English ASCII text where localized script glyphs are unavailable.',
        50,
        64,
        size: 8,
        rgb: '0.4 0.45 0.52',
      );
    }

    final streamStr = content.toString();
    final streamBytes = utf8.encode(streamStr);

    final out = BytesBuilder();
    void writeAscii(String s) => out.add(latin1.encode(s));

    writeAscii('%PDF-1.4\n');

    final offsets = <int>[0]; // object 0 is free entry
    void addObject(int id, String body) {
      offsets.add(out.length);
      writeAscii('$id 0 obj\n$body\nendobj\n');
    }

    addObject(1, '<< /Type /Catalog /Pages 2 0 R >>');
    addObject(2, '<< /Type /Pages /Kids [3 0 R] /Count 1 >>');
    addObject(
      3,
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
      '/Resources << /Font << /F1 4 0 R /F2 5 0 R >> >> /Contents 6 0 R >>',
    );
    addObject(
      4,
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>',
    );
    addObject(
      5,
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>',
    );

    offsets.add(out.length);
    writeAscii('6 0 obj\n<< /Length ${streamBytes.length} >>\nstream\n');
    out.add(streamBytes);
    writeAscii('\nendstream\nendobj\n');

    final xrefOffset = out.length;
    writeAscii('xref\n0 ${offsets.length}\n');
    writeAscii('0000000000 65535 f \n');
    for (var i = 1; i < offsets.length; i++) {
      writeAscii('${offsets[i].toString().padLeft(10, '0')} 00000 n \n');
    }
    writeAscii(
      'trailer\n<< /Size ${offsets.length} /Root 1 0 R >>\n'
      'startxref\n$xrefOffset\n%%EOF\n',
    );

    return (
      bytes: out.toBytes(),
      includedQr: includeQr,
      usedAsciiFallback: usedAsciiFallback,
    );
  }

  static String _formatAsciiDateTime(DateTime dateTime) {
    const months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final local = dateTime.toLocal();
    final dd = local.day.toString().padLeft(2, '0');
    final month = months[local.month - 1];
    final yyyy = local.year.toString();
    final hour24 = local.hour;
    final period = hour24 >= 12 ? 'PM' : 'AM';
    final hour12 = (hour24 % 12 == 0 ? 12 : hour24 % 12).toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$dd $month $yyyy, $hour12:$mm $period';
  }
}
