import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_e_ticket_pdf_exporter.dart';

class TicketDetailsPdfState extends Equatable {
  const TicketDetailsPdfState({
    this.isExporting = false,
    this.lastPdfExport,
    this.failure,
    this.isShareNotice = false,
  });

  final bool isExporting;
  final ETicketPdfExportResult? lastPdfExport;
  final Failure? failure;
  final bool isShareNotice;

  TicketDetailsPdfState copyWith({
    bool? isExporting,
    ETicketPdfExportResult? Function()? lastPdfExport,
    Failure? Function()? failure,
    bool? isShareNotice,
  }) {
    return TicketDetailsPdfState(
      isExporting: isExporting ?? this.isExporting,
      lastPdfExport: lastPdfExport != null
          ? lastPdfExport()
          : this.lastPdfExport,
      failure: failure != null ? failure() : this.failure,
      isShareNotice: isShareNotice ?? this.isShareNotice,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    isExporting,
    lastPdfExport,
    failure,
    isShareNotice,
  ];
}
