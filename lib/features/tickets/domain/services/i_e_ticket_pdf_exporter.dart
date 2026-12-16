import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';

class ETicketPdfExportResult extends Equatable {
  const ETicketPdfExportResult({
    required this.filePath,
    required this.byteLength,
    required this.includedQr,
    required this.usedAsciiFallback,
  });

  final String filePath;
  final int byteLength;
  final bool includedQr;
  final bool usedAsciiFallback;

  @override
  List<Object?> get props => <Object?>[
    filePath,
    byteLength,
    includedQr,
    usedAsciiFallback,
  ];
}

abstract class IETicketPdfExporter {
  /// Generates a binary PDF (`%PDF-1.4`) containing authoritative E-Ticket
  /// metadata and (only when valid) vector QR modules, saving it locally on
  /// device without claiming success before file bytes are written.
  Future<Either<Failure, ETicketPdfExportResult>> exportTicketPdf({
    required ETicketEntity ticket,
    required String languageCode,
  });

  /// Generates raw binary PDF bytes in memory for testing or export pipelines.
  ({List<int> bytes, bool includedQr, bool usedAsciiFallback}) buildPdfBytes({
    required ETicketEntity ticket,
    required String languageCode,
  });
}
