import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/constants/preference_keys.dart';
import 'package:jatra_nova/features/booking/data/models/booking_draft_model.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local `SharedPreferences` storage seam for serialized JSON booking drafts
/// (`Phase 2.4C Decision 1`). Never creates or reads SQLite tables.
abstract class IBookingDraftLocalDataSource {
  Future<BookingDraftEntity?> readDraft();

  Future<BookingDraftEntity> writeDraft(BookingDraftEntity draft);

  Future<void> clearDraft();
}

@LazySingleton(as: IBookingDraftLocalDataSource)
class BookingDraftLocalDataSourceImpl implements IBookingDraftLocalDataSource {
  BookingDraftLocalDataSourceImpl(this._preferences);

  final SharedPreferences _preferences;

  @override
  Future<BookingDraftEntity?> readDraft() async {
    final raw = _preferences.getString(PreferenceKeys.bookingDraftJson);
    if (raw == null) {
      return null;
    }
    if (raw.trim().isEmpty) {
      throw const BookingDraftFormatException('Draft JSON must not be empty.');
    }
    return BookingDraftModel.fromJsonString(raw);
  }

  @override
  Future<BookingDraftEntity> writeDraft(BookingDraftEntity draft) async {
    final normalized = _normalize(draft);
    final jsonString = BookingDraftModel.toJsonString(normalized);
    final saved = await _preferences.setString(
      PreferenceKeys.bookingDraftJson,
      jsonString,
    );
    if (!saved) {
      throw StateError('Failed to persist booking draft in SharedPreferences.');
    }
    return normalized;
  }

  @override
  Future<void> clearDraft() async {
    await _preferences.remove(PreferenceKeys.bookingDraftJson);
  }

  BookingDraftEntity _normalize(BookingDraftEntity draft) {
    final trimmedLeg1Trip = draft.leg1TripId.trim();
    final trimmedLeg2Trip = draft.isConnecting
        ? draft.leg2TripId?.trim()
        : null;
    final leg1Seats = List<String>.unmodifiable(
      draft.leg1SelectedSeatIds.map((String s) => s.trim()).toSet(),
    );
    final leg2Seats = draft.isConnecting
        ? List<String>.unmodifiable(
            draft.leg2SelectedSeatIds.map((String s) => s.trim()).toSet(),
          )
        : const <String>[];
    final sortedPassengers =
        List<BookingDraftPassengerEntity>.of(
          draft.passengers.map(
            (BookingDraftPassengerEntity p) => BookingDraftPassengerEntity(
              passengerGroupIndex: p.passengerGroupIndex,
              fullName: p.fullName.trim(),
              mobile: p.mobile.trim(),
              email: p.email?.trim().isEmpty ?? true ? null : p.email!.trim(),
              savedPassengerId: p.savedPassengerId?.trim().isEmpty ?? true
                  ? null
                  : p.savedPassengerId!.trim(),
            ),
          ),
        )..sort(
          (BookingDraftPassengerEntity a, BookingDraftPassengerEntity b) =>
              a.passengerGroupIndex.compareTo(b.passengerGroupIndex),
        );

    return BookingDraftEntity(
      schemaVersion: BookingDraftEntity.currentSchemaVersion,
      journeyType: draft.journeyType,
      leg1TripId: trimmedLeg1Trip,
      leg2TripId: trimmedLeg2Trip,
      passengerBreakdown: draft.passengerBreakdown,
      leg1SelectedSeatIds: leg1Seats,
      leg2SelectedSeatIds: leg2Seats,
      passengers: List<BookingDraftPassengerEntity>.unmodifiable(
        sortedPassengers,
      ),
      cachedHoldExpiry: draft.cachedHoldExpiry?.toUtc(),
      ownerContext: draft.ownerContext,
      updatedAt: draft.updatedAt.toUtc(),
    );
  }
}
