import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/entities/my_ticket_entities.dart';

enum MyTicketsStatus {
  initial,
  unauthenticated,
  loading,
  loaded,
  empty,
  failure,
}

/// Immutable presentation state for authenticated My Tickets listing.
///
/// Intentionally holds only safe ticket summaries, filter selection, counts,
/// and [FailureType]/[failureCode] — never raw credentials, QR tokens,
/// encrypted tokens, or sensitive session secrets.
class MyTicketsState extends Equatable {
  const MyTicketsState({
    this.status = MyTicketsStatus.initial,
    this.selectedFilter = MyTicketsFilter.upcoming,
    this.languageCode = AppConstants.defaultLanguageCode,
    this.tickets = const <MyTicketSummaryEntity>[],
    this.totalOwnedCount = 0,
    this.failureType,
    this.failureCode,
  });

  const MyTicketsState.initial() : this();

  const MyTicketsState.unauthenticated({
    MyTicketsFilter selectedFilter = MyTicketsFilter.upcoming,
    String languageCode = AppConstants.defaultLanguageCode,
  }) : this(
         status: MyTicketsStatus.unauthenticated,
         selectedFilter: selectedFilter,
         languageCode: languageCode,
       );

  final MyTicketsStatus status;
  final MyTicketsFilter selectedFilter;
  final String languageCode;
  final List<MyTicketSummaryEntity> tickets;
  final int totalOwnedCount;
  final FailureType? failureType;
  final String? failureCode;

  bool get isLoading => status == MyTicketsStatus.loading;
  bool get canRetry => status == MyTicketsStatus.failure;
  bool get hasTickets => status == MyTicketsStatus.loaded && tickets.isNotEmpty;

  MyTicketsState copyWith({
    MyTicketsStatus? status,
    MyTicketsFilter? selectedFilter,
    String? languageCode,
    List<MyTicketSummaryEntity>? tickets,
    int? totalOwnedCount,
    FailureType? Function()? failureType,
    String? Function()? failureCode,
  }) {
    return MyTicketsState(
      status: status ?? this.status,
      selectedFilter: selectedFilter ?? this.selectedFilter,
      languageCode: languageCode ?? this.languageCode,
      tickets: tickets ?? this.tickets,
      totalOwnedCount: totalOwnedCount ?? this.totalOwnedCount,
      failureType: failureType != null ? failureType() : this.failureType,
      failureCode: failureCode != null ? failureCode() : this.failureCode,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    status,
    selectedFilter,
    languageCode,
    tickets,
    totalOwnedCount,
    failureType,
    failureCode,
  ];
}
