import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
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

    final pageStreams = <StringBuffer>[StringBuffer()];
    var currentPageIndex = 0;

    StringBuffer activeContent() => pageStreams[currentPageIndex];

    void startNewPage() {
      pageStreams.add(StringBuffer());
      currentPageIndex++;
    }

    void drawTextLine(
      String safeLine,
      double x,
      double y, {
      bool bold = false,
      int size = 10,
      String rgb = '0.04 0.13 0.27',
    }) {
      final font = bold ? '/F2' : '/F1';
      final escaped = escapePdfString(safeLine);
      activeContent().writeln(
        'BT $rgb rg $font $size Tf $x ${y.toStringAsFixed(2)} Td ($escaped) Tj ET',
      );
    }

    void drawText(
      String raw,
      double x,
      double y, {
      bool bold = false,
      int size = 10,
      String rgb = '0.04 0.13 0.27',
    }) {
      drawTextLine(
        sanitize(raw),
        x,
        y,
        bold: bold,
        size: size,
        rgb: rgb,
      );
    }

    double drawWrappedText(
      String raw,
      double x,
      double startY, {
      required double maxWidth,
      bool bold = false,
      int size = 10,
      double? lineHeight,
      String rgb = '0.04 0.13 0.27',
      bool allowPageBreak = false,
    }) {
      final step = lineHeight ?? (size + 4.0);
      final lines = _wrapAsciiText(
        sanitize(raw),
        maxWidthPt: maxWidth,
        fontSize: size,
        bold: bold,
      );
      var y = startY;
      for (final line in lines) {
        if (allowPageBreak && y < 86.0) {
          startNewPage();
          y = 786.0;
        }
        drawTextLine(line, x, y, bold: bold, size: size, rgb: rgb);
        y -= step;
      }
      return y;
    }

    void drawRule(double x1, double y, double x2) {
      activeContent().writeln(
        '0.88 0.91 0.94 RG 0.8 w $x1 ${y.toStringAsFixed(2)} m $x2 ${y.toStringAsFixed(2)} l S',
      );
    }

    // Header bar (deep navy)
    activeContent().writeln('0.07 0.23 0.44 rg 36 756 523 56 re f');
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

    // Keep top metadata strictly left of the QR box (boxX = 415.0) with a clear gap.
    const metaMaxWidth = 350.0;
    var metaY = 730.0;
    metaY = drawWrappedText(
      'Status: $statusLabel',
      50,
      metaY,
      maxWidth: metaMaxWidth,
      bold: true,
      size: 11,
      lineHeight: 15.0,
    );
    metaY -= 2.0;
    metaY = drawWrappedText(
      'Ticket Number: ${ticket.ticketNumber}',
      50,
      metaY,
      maxWidth: metaMaxWidth,
      bold: true,
      size: 11,
      lineHeight: 15.0,
    );
    metaY -= 1.0;
    metaY = drawWrappedText(
      'Booking Reference: ${ticket.bookingNumber}',
      50,
      metaY,
      maxWidth: metaMaxWidth,
      size: 10,
      lineHeight: 14.0,
    );
    metaY = drawWrappedText(
      'Journey Type: ${ticket.isConnecting ? 'Same-Operator Connecting' : 'Direct'}',
      50,
      metaY,
      maxWidth: metaMaxWidth,
      size: 10,
      lineHeight: 14.0,
    );
    metaY -= 6.0;

    final taka = ticket.originalTicketPriceMinor ~/ AppConstants.poishaPerTaka;
    metaY = drawWrappedText(
      'Passenger: ${ticket.holderName}',
      50,
      metaY,
      maxWidth: metaMaxWidth,
      bold: true,
      size: 10,
      lineHeight: 14.0,
    );
    metaY = drawWrappedText(
      'Mobile: ${ticket.maskedHolderMobile}',
      50,
      metaY,
      maxWidth: metaMaxWidth,
      size: 10,
      lineHeight: 14.0,
    );
    metaY = drawWrappedText(
      'Original Price: BDT $taka',
      50,
      metaY,
      maxWidth: metaMaxWidth,
      size: 10,
      lineHeight: 14.0,
    );
    metaY = drawWrappedText(
      'Issued At: ${_formatAsciiDateTime(ticket.issuedAt)}',
      50,
      metaY,
      maxWidth: metaMaxWidth,
      size: 10,
      lineHeight: 14.0,
    );

    // Draw real QR modules ONLY when active and decrypted cleanly.
    final qrMatrix = ticket.qrMatrix;
    final includeQr = ticket.qrState == ETicketQrState.valid && qrMatrix != null;
    if (includeQr) {
      const boxX = 415.0;
      const boxY = 610.0;
      const boxSize = 132.0;
      const quietModules = 4;
      final totalModules = qrMatrix.dimension + (quietModules * 2);
      final modSize = boxSize / totalModules;

      // White quiet zone + light border.
      activeContent().writeln('1 1 1 rg $boxX $boxY $boxSize $boxSize re f');
      activeContent().writeln(
        '0.75 0.80 0.88 RG 0.8 w $boxX $boxY $boxSize $boxSize re S',
      );
      activeContent().writeln('0 0 0 rg');
      for (var r = 0; r < qrMatrix.dimension; r++) {
        for (var c = 0; c < qrMatrix.dimension; c++) {
          if (!qrMatrix.isDark(r, c)) continue;
          final rx = boxX + (c + quietModules) * modSize;
          final ry =
              boxY + boxSize - (r + quietModules + 1) * modSize;
          activeContent().writeln(
            '${rx.toStringAsFixed(2)} ${ry.toStringAsFixed(2)} '
            '${modSize.toStringAsFixed(2)} ${modSize.toStringAsFixed(2)} re f',
          );
        }
      }
      drawText('Show QR to bus staff', 428, 596, size: 9);
    } else {
      drawText(
        'QR UNAVAILABLE',
        420,
        678,
        bold: true,
        size: 9,
        rgb: '0.78 0.14 0.14',
      );
      drawText(
        '(${ticket.qrState.name})',
        420,
        664,
        bold: true,
        size: 9,
        rgb: '0.78 0.14 0.14',
      );
    }

    final dividerY = math.min(582.0, metaY - 6.0);
    drawRule(48, dividerY, 548);

    const bodyMaxWidth = 496.0;
    var cursorY = dividerY - 22.0;
    for (final leg in ticket.legs) {
      if (cursorY < 160.0) {
        startNewPage();
        cursorY = 786.0;
      }
      final header = ticket.isConnecting
          ? 'LEG ${leg.legOrder}: ${leg.originName} -> ${leg.destinationName}'
          : 'JOURNEY DETAILS: ${leg.originName} -> ${leg.destinationName}';
      cursorY = drawWrappedText(
        header,
        50,
        cursorY,
        maxWidth: bodyMaxWidth,
        bold: true,
        size: 11,
        lineHeight: 15.0,
        allowPageBreak: true,
      );
      cursorY -= 1.0;
      cursorY = drawWrappedText(
        'Operator: ${leg.operatorName} | Coach: ${leg.busName} (${leg.busType})',
        50,
        cursorY,
        maxWidth: bodyMaxWidth,
        lineHeight: 14.0,
        allowPageBreak: true,
      );
      cursorY = drawWrappedText(
        'Seat: ${leg.seatNumber} | Boarding Status: ${leg.boardingStatus.name}',
        50,
        cursorY,
        maxWidth: bodyMaxWidth,
        lineHeight: 14.0,
        allowPageBreak: true,
      );
      cursorY = drawWrappedText(
        'Departure: ${_formatAsciiDateTime(leg.departureAt)} | Boarding: ${leg.boardingPoint}',
        50,
        cursorY,
        maxWidth: bodyMaxWidth,
        lineHeight: 14.0,
        allowPageBreak: true,
      );
      cursorY = drawWrappedText(
        'Arrival: ${_formatAsciiDateTime(leg.arrivalAt)} | Drop-off: ${leg.dropOffPoint}',
        50,
        cursorY,
        maxWidth: bodyMaxWidth,
        lineHeight: 14.0,
        allowPageBreak: true,
      );
      if (leg.transferPoint != null && leg.transferPoint!.isNotEmpty) {
        final waitLabel = leg.bufferMinutes != null
            ? ' (Wait: ${leg.bufferMinutes} min)'
            : '';
        cursorY = drawWrappedText(
          'Transfer Hub: ${leg.transferPoint}$waitLabel',
          50,
          cursorY,
          maxWidth: bodyMaxWidth,
          lineHeight: 14.0,
          allowPageBreak: true,
        );
      }
      cursorY -= 8.0;
      drawRule(48, cursorY + 4.0, 548);
      cursorY -= 16.0;
    }

    if (usedAsciiFallback) {
      var noteY = 64.0;
      if (cursorY < 84.0) {
        startNewPage();
        noteY = 786.0;
      }
      drawText(
        'Note: Exported PDF uses English ASCII text where localized script glyphs are unavailable.',
        50,
        noteY,
        size: 8,
        rgb: '0.4 0.45 0.52',
      );
    }

    final out = BytesBuilder();
    void writeAscii(String s) => out.add(latin1.encode(s));

    writeAscii('%PDF-1.4\n');

    final pageCount = pageStreams.length;
    final pageObjIds = List<int>.generate(pageCount, (int i) => 6 + i * 2);
    final kidsRef = pageObjIds.map((int id) => '$id 0 R').join(' ');

    final offsets = <int>[0]; // object 0 is free entry
    void addObject(int id, String body) {
      offsets.add(out.length);
      writeAscii('$id 0 obj\n$body\nendobj\n');
    }

    addObject(1, '<< /Type /Catalog /Pages 2 0 R >>');
    addObject(2, '<< /Type /Pages /Kids [$kidsRef] /Count $pageCount >>');
    addObject(3, '<< /Font << /F1 4 0 R /F2 5 0 R >> >>');
    addObject(
      4,
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>',
    );
    addObject(
      5,
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>',
    );

    for (var i = 0; i < pageCount; i++) {
      final pageId = 6 + i * 2;
      final contentId = pageId + 1;
      addObject(
        pageId,
        '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
        '/Resources 3 0 R /Contents $contentId 0 R >>',
      );
      final streamBytes = utf8.encode(pageStreams[i].toString());
      offsets.add(out.length);
      writeAscii('$contentId 0 obj\n<< /Length ${streamBytes.length} >>\nstream\n');
      out.add(streamBytes);
      writeAscii('\nendstream\nendobj\n');
    }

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

  static List<String> _wrapAsciiText(
    String text, {
    required double maxWidthPt,
    required int fontSize,
    required bool bold,
  }) {
    if (text.isEmpty) return const <String>[''];
    if (_estimateTextWidth(text, fontSize: fontSize, bold: bold) <= maxWidthPt) {
      return <String>[text];
    }

    final lines = <String>[];
    final words = text.split(' ');
    var current = StringBuffer();

    void flushCurrent() {
      if (current.isNotEmpty) {
        lines.add(current.toString());
        current = StringBuffer();
      }
    }

    for (final word in words) {
      if (word.isEmpty) continue;
      final candidate = current.isEmpty ? word : '${current.toString()} $word';
      if (_estimateTextWidth(candidate, fontSize: fontSize, bold: bold) <=
          maxWidthPt) {
        if (current.isNotEmpty) current.write(' ');
        current.write(word);
        continue;
      }

      if (current.isNotEmpty) {
        flushCurrent();
      }

      if (_estimateTextWidth(word, fontSize: fontSize, bold: bold) <=
          maxWidthPt) {
        current.write(word);
        continue;
      }

      // Break oversized unbroken tokens (e.g. long ticket/booking IDs) safely.
      final chunk = StringBuffer();
      for (var i = 0; i < word.length; i++) {
        final ch = word[i];
        final next = '${chunk.toString()}$ch';
        if (chunk.isNotEmpty &&
            _estimateTextWidth(next, fontSize: fontSize, bold: bold) >
                maxWidthPt) {
          lines.add(chunk.toString());
          chunk
            ..clear()
            ..write(ch);
        } else {
          chunk.write(ch);
        }
      }
      if (chunk.isNotEmpty) {
        current.write(chunk.toString());
      }
    }

    flushCurrent();
    return lines.isEmpty ? <String>[text] : lines;
  }

  static double _estimateTextWidth(
    String text, {
    required int fontSize,
    required bool bold,
  }) {
    var units = 0;
    for (final code in text.codeUnits) {
      units += _helveticaGlyphWidth(code, bold: bold);
    }
    return (units * fontSize) / 1000.0;
  }

  static int _helveticaGlyphWidth(int code, {required bool bold}) {
    final base = switch (code) {
      32 || 39 || 105 || 108 => 278, // space, ', i, l
      33 || 44 || 46 || 58 || 59 || 73 || 106 || 124 => 290, // ! , . : ; I j |
      40 || 41 || 45 || 47 || 91 || 93 || 102 || 114 || 116 => 340, // ( ) - / [ ] f r t
      34 || 42 || 92 => 390,
      74 || 99 || 101 || 107 || 115 || 118 || 120 || 122 => 520, // J c e k s v x z
      65 || 66 || 67 || 69 || 70 || 75 || 76 || 80 || 82 || 83 || 84 || 85 || 86 || 88 || 89 || 90 => 675,
      68 || 71 || 72 || 78 || 79 || 81 => 750,
      77 || 109 => 850,
      87 || 119 => 950,
      37 || 38 || 64 => 980,
      _ => 570,
    };
    return bold ? (base * 1.08).round() : base;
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
