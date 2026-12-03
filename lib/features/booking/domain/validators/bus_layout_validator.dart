import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';

/// Pure domain validator enforcing structural integrity of [BusLayout]
/// definitions and 1-to-1 seat-to-trip mapping against [TripSeatEntity] rows.
abstract final class BusLayoutValidator {
  static const double _eps = 1e-6;

  static Either<Failure, BusLayout> validateLayout(BusLayout layout) {
    if (layout.id.trim().isEmpty ||
        layout.version.trim().isEmpty ||
        layout.coachTypeKey.trim().isEmpty ||
        layout.decks.isEmpty) {
      return const Left<Failure, BusLayout>(
        Failure(type: FailureType.validation, code: 'invalid_layout_header'),
      );
    }

    if (layout.rendererKind == LayoutRendererKind.multiDeck &&
        layout.decks.length < 2) {
      return const Left<Failure, BusLayout>(
        Failure(type: FailureType.validation, code: 'invalid_deck_count'),
      );
    }
    if (layout.rendererKind != LayoutRendererKind.multiDeck &&
        layout.decks.length != 1) {
      return const Left<Failure, BusLayout>(
        Failure(type: FailureType.validation, code: 'invalid_deck_count'),
      );
    }

    final deckIds = <String>{};
    final deckOrders = <int>{};
    final elementIds = <String>{};
    final seatCodes = <String>{};
    var bookableCount = 0;

    for (final deck in layout.decks) {
      final trimmedDeckId = deck.id.trim();
      if (trimmedDeckId.isEmpty ||
          !deckIds.add(trimmedDeckId) ||
          deck.deckOrder < 0 ||
          !deckOrders.add(deck.deckOrder) ||
          deck.rendererKind == LayoutRendererKind.multiDeck) {
        return const Left<Failure, BusLayout>(
          Failure(
            type: FailureType.validation,
            code: 'invalid_deck_definition',
          ),
        );
      }

      if (layout.rendererKind != LayoutRendererKind.multiDeck &&
          deck.rendererKind != layout.rendererKind) {
        return const Left<Failure, BusLayout>(
          Failure(type: FailureType.validation, code: 'deck_renderer_mismatch'),
        );
      }

      final gridOccupied = <String>{};
      final positionedBoxes =
          <({double x1, double y1, double x2, double y2})>[];

      if (deck.rendererKind == LayoutRendererKind.grid) {
        final rows = deck.rows;
        final cols = deck.columns;
        if (rows == null || rows <= 0 || cols == null || cols <= 0) {
          return const Left<Failure, BusLayout>(
            Failure(
              type: FailureType.validation,
              code: 'invalid_grid_dimensions',
            ),
          );
        }
      } else {
        final w = deck.canvasWidth;
        final h = deck.canvasHeight;
        if (w == null ||
            h == null ||
            !w.isFinite ||
            !h.isFinite ||
            w <= 0 ||
            h <= 0) {
          return const Left<Failure, BusLayout>(
            Failure(
              type: FailureType.validation,
              code: 'invalid_canvas_dimensions',
            ),
          );
        }
      }

      for (final element in deck.elements) {
        final trimmedElId = element.id.trim();
        if (trimmedElId.isEmpty || !elementIds.add(trimmedElId)) {
          return const Left<Failure, BusLayout>(
            Failure(
              type: FailureType.validation,
              code: 'duplicate_layout_element_id',
            ),
          );
        }

        if (element.isBookable) {
          final code = element.seatCode?.trim();
          if (code == null || code.isEmpty) {
            return const Left<Failure, BusLayout>(
              Failure(type: FailureType.validation, code: 'missing_seat_code'),
            );
          }
          if (!seatCodes.add(code)) {
            return const Left<Failure, BusLayout>(
              Failure(type: FailureType.validation, code: 'duplicate_seat_id'),
            );
          }
          bookableCount++;
        } else if (element.seatCode != null &&
            element.seatCode!.trim().isNotEmpty) {
          return const Left<Failure, BusLayout>(
            Failure(
              type: FailureType.validation,
              code: 'non_seat_has_seat_code',
            ),
          );
        }

        if (deck.rendererKind == LayoutRendererKind.grid) {
          final r = element.row;
          final c = element.column;
          if (r == null ||
              c == null ||
              r < 0 ||
              c < 0 ||
              r >= deck.rows! ||
              c >= deck.columns!) {
            return const Left<Failure, BusLayout>(
              Failure(
                type: FailureType.validation,
                code: 'invalid_grid_coordinates',
              ),
            );
          }
          if (element.type != LayoutElementType.empty) {
            final cellKey = '$r:$c';
            if (!gridOccupied.add(cellKey)) {
              return const Left<Failure, BusLayout>(
                Failure(
                  type: FailureType.validation,
                  code: 'overlapping_layout_elements',
                ),
              );
            }
          }
        } else {
          final x = element.x;
          final y = element.y;
          final w = element.width;
          final h = element.height;
          if (x == null ||
              y == null ||
              w == null ||
              h == null ||
              !x.isFinite ||
              !y.isFinite ||
              !w.isFinite ||
              !h.isFinite ||
              !element.rotationDeg.isFinite ||
              w <= 0 ||
              h <= 0 ||
              x < -_eps ||
              y < -_eps ||
              x + w > deck.canvasWidth! + _eps ||
              y + h > deck.canvasHeight! + _eps) {
            return const Left<Failure, BusLayout>(
              Failure(
                type: FailureType.validation,
                code: 'invalid_position_coordinates',
              ),
            );
          }

          if (element.type != LayoutElementType.empty) {
            final box = (x1: x, y1: y, x2: x + w, y2: y + h);
            for (final existing in positionedBoxes) {
              final overlapsX =
                  box.x1 < existing.x2 - _eps && box.x2 > existing.x1 + _eps;
              final overlapsY =
                  box.y1 < existing.y2 - _eps && box.y2 > existing.y1 + _eps;
              if (overlapsX && overlapsY) {
                return const Left<Failure, BusLayout>(
                  Failure(
                    type: FailureType.validation,
                    code: 'overlapping_layout_elements',
                  ),
                );
              }
            }
            positionedBoxes.add(box);
          }
        }
      }
    }

    if (bookableCount == 0) {
      return const Left<Failure, BusLayout>(
        Failure(type: FailureType.validation, code: 'no_bookable_seats'),
      );
    }

    return Right<Failure, BusLayout>(layout);
  }

  /// Validates [layout] and maps every bookable [seatCode] 1-to-1 against the
  /// SQLite-backed [tripSeats]. Fails cleanly on unmapped layout seats or
  /// orphaned trip seats so structural mismatches are never silently hidden.
  static Either<Failure, Map<String, TripSeatEntity>> mapSeatsToTrip({
    required BusLayout layout,
    required List<TripSeatEntity> tripSeats,
  }) {
    final layoutCheck = validateLayout(layout);
    if (layoutCheck.isLeft()) {
      return Left<Failure, Map<String, TripSeatEntity>>(
        layoutCheck.fold(
          (Failure f) => f,
          (_) => throw StateError('Unreachable'),
        ),
      );
    }

    final tripByNumber = <String, TripSeatEntity>{};
    for (final seat in tripSeats) {
      final code = seat.seatNumber.trim();
      if (code.isEmpty || tripByNumber.containsKey(code)) {
        return const Left<Failure, Map<String, TripSeatEntity>>(
          Failure(type: FailureType.validation, code: 'duplicate_trip_seat'),
        );
      }
      tripByNumber[code] = seat;
    }

    final mapped = <String, TripSeatEntity>{};
    for (final element in layout.bookableElements) {
      final code = element.seatCode!.trim();
      final tripSeat = tripByNumber[code];
      if (tripSeat == null) {
        return const Left<Failure, Map<String, TripSeatEntity>>(
          Failure(type: FailureType.validation, code: 'seat_mapping_mismatch'),
        );
      }
      mapped[code] = tripSeat;
    }

    if (mapped.length != tripByNumber.length) {
      return const Left<Failure, Map<String, TripSeatEntity>>(
        Failure(type: FailureType.validation, code: 'seat_mapping_mismatch'),
      );
    }

    return Right<Failure, Map<String, TripSeatEntity>>(
      Map<String, TripSeatEntity>.unmodifiable(mapped),
    );
  }
}
