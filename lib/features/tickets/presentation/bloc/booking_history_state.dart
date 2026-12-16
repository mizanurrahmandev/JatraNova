import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/entities/booking_history_entities.dart';

enum BookingHistoryStatus {
  initial,
  unauthenticated,
  loading,
  loaded,
  empty,
  failure,
}

/// Immutable presentation state for authenticated Booking History.
///
/// Intentionally holds only safe booking summaries, filter selection, counts,
/// language code, and safe [FailureType]/[failureCode] — never raw session
/// secrets, QR tokens, receiver PII, or internal database identifiers.
class BookingHistoryState extends Equatable {
  const BookingHistoryState({
    this.status = BookingHistoryStatus.initial,
    this.selectedFilter = BookingHistoryFilter.all,
    this.languageCode = AppConstants.defaultLanguageCode,
    this.entries = const <BookingHistoryEntryEntity>[],
    this.totalBookingCount = 0,
    this.failureType,
    this.failureCode,
  });

  const BookingHistoryState.initial() : this();

  const BookingHistoryState.unauthenticated({
    BookingHistoryFilter selectedFilter = BookingHistoryFilter.all,
    String languageCode = AppConstants.defaultLanguageCode,
  }) : this(
         status: BookingHistoryStatus.unauthenticated,
         selectedFilter: selectedFilter,
         languageCode: languageCode,
       );

  final BookingHistoryStatus status;
  final BookingHistoryFilter selectedFilter;
  final String languageCode;
  final List<BookingHistoryEntryEntity> entries;
  final int totalBookingCount;
  final FailureType? failureType;
  final String? failureCode;

  bool get isLoading => status == BookingHistoryStatus.loading;
  bool get canRetry => status == BookingHistoryStatus.failure;
  bool get hasEntries =>
      status == BookingHistoryStatus.loaded && entries.isNotEmpty;

  BookingHistoryState copyWith({
    BookingHistoryStatus? status,
    BookingHistoryFilter? selectedFilter,
    String? languageCode,
    List<BookingHistoryEntryEntity>? entries,
    int? totalBookingCount,
    FailureType? Function()? failureType,
    String? Function()? failureCode,
  }) {
    return BookingHistoryState(
      status: status ?? this.status,
      selectedFilter: selectedFilter ?? this.selectedFilter,
      languageCode: languageCode ?? this.languageCode,
      entries: entries ?? this.entries,
      totalBookingCount: totalBookingCount ?? this.totalBookingCount,
      failureType: failureType != null ? failureType() : this.failureType,
      failureCode: failureCode != null ? failureCode() : this.failureCode,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    status,
    selectedFilter,
    languageCode,
    entries,
    totalBookingCount,
    failureType,
    failureCode,
  ];
}
