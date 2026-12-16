import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_e_ticket_pdf_exporter.dart';

enum ETicketViewStatus {
  initial,
  loading,
  loaded,
  notFound,
  revokedExchanged,
  accessDenied,
  failure,
}

class ETicketState extends Equatable {
  const ETicketState({
    this.status = ETicketViewStatus.initial,
    this.args,
    this.languageCode = AppConstants.defaultLanguageCode,
    this.ticket,
    this.fatalFailure,
    this.isExportingPdf = false,
    this.lastPdfExport,
    this.isShareNotice = false,
    this.pdfFailure,
  });

  final ETicketViewStatus status;
  final ETicketViewerArgs? args;
  final String languageCode;
  final ETicketEntity? ticket;
  final Failure? fatalFailure;
  final bool isExportingPdf;
  final ETicketPdfExportResult? lastPdfExport;
  final bool isShareNotice;
  final Failure? pdfFailure;

  ETicketState copyWith({
    ETicketViewStatus? status,
    ETicketViewerArgs? Function()? args,
    String? languageCode,
    ETicketEntity? Function()? ticket,
    Failure? Function()? fatalFailure,
    bool? isExportingPdf,
    ETicketPdfExportResult? Function()? lastPdfExport,
    bool? isShareNotice,
    Failure? Function()? pdfFailure,
  }) {
    return ETicketState(
      status: status ?? this.status,
      args: args != null ? args() : this.args,
      languageCode: languageCode ?? this.languageCode,
      ticket: ticket != null ? ticket() : this.ticket,
      fatalFailure: fatalFailure != null ? fatalFailure() : this.fatalFailure,
      isExportingPdf: isExportingPdf ?? this.isExportingPdf,
      lastPdfExport: lastPdfExport != null ? lastPdfExport() : this.lastPdfExport,
      isShareNotice: isShareNotice ?? this.isShareNotice,
      pdfFailure: pdfFailure != null ? pdfFailure() : this.pdfFailure,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    status,
    args,
    languageCode,
    ticket,
    fatalFailure,
    isExportingPdf,
    lastPdfExport,
    isShareNotice,
    pdfFailure,
  ];
}
