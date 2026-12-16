import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/domain/validators/hybrid_deck_geometry.dart';
import 'package:jatra_nova/features/booking/domain/validators/layout_rotation_geometry.dart';

/// Deterministic coordinate placement classification for elements inside a
/// `DeckRenderMode.hybrid` deck (`Grid Base + Freeform Decorative Overlay`).
enum HybridElementPlacement { grid, freeformDecor }

/// Pure domain validator enforcing structural integrity of [BusLayout]
/// definitions and 1-to-1 seat-to-trip mapping against [TripSeatEntity] rows.
abstract final class BusLayoutValidator {
  static const double _eps = 1e-6;

  /// Classifies a [LayoutElement] inside a `DeckRenderMode.hybrid` deck strictly
  /// from its declared coordinate fields and bookability without inferring from
  /// `elementTypeKey`:
  /// - Rejects ambiguous elements declaring both grid and freeform fields.
  /// - Rejects elements missing required coordinates.
  /// - Rejects bookable freeform elements (`bookable_element_must_be_grid`).
  static Either<Failure, HybridElementPlacement> classifyHybridElement(
    LayoutElement element,
  ) {
    final hasAnyGrid =
        element.row != null ||
        element.column != null ||
        element.rowSpan != 1 ||
        element.colSpan != 1;
    final hasAllGridCoords = element.row != null && element.column != null;
    final hasAnyFreeform =
        element.x != null ||
        element.y != null ||
        element.width != null ||
        element.height != null;
    final hasAllFreeformCoords =
        element.x != null &&
        element.y != null &&
        element.width != null &&
        element.height != null;

    if (hasAnyGrid && hasAnyFreeform) {
      return Left<Failure, HybridElementPlacement>(
        Failure(
          type: FailureType.validation,
          code: 'ambiguous_element_coordinates',
          debugMessage:
              'Element "${element.id}" defines both grid and freeform coordinates.',
        ),
      );
    }

    if (!hasAnyGrid && !hasAnyFreeform) {
      return Left<Failure, HybridElementPlacement>(
        Failure(
          type: FailureType.validation,
          code: 'missing_element_coordinates',
          debugMessage:
              'Element "${element.id}" defines neither grid nor freeform coordinates.',
        ),
      );
    }

    if (hasAnyGrid) {
      if (!hasAllGridCoords) {
        return Left<Failure, HybridElementPlacement>(
          Failure(
            type: FailureType.validation,
            code: 'invalid_grid_coordinates',
            debugMessage:
                'Element "${element.id}" must declare both row and column.',
          ),
        );
      }
      return const Right<Failure, HybridElementPlacement>(
        HybridElementPlacement.grid,
      );
    }

    if (!hasAllFreeformCoords) {
      return Left<Failure, HybridElementPlacement>(
        Failure(
          type: FailureType.validation,
          code: 'invalid_position_coordinates',
          debugMessage:
              'Element "${element.id}" must declare x, y, width, and height.',
        ),
      );
    }

    if (element.isBookable) {
      return Left<Failure, HybridElementPlacement>(
        Failure(
          type: FailureType.validation,
          code: 'bookable_element_must_be_grid',
          debugMessage:
              'Bookable element "${element.id}" in a hybrid deck must use grid coordinates.',
        ),
      );
    }

    return const Right<Failure, HybridElementPlacement>(
      HybridElementPlacement.freeformDecor,
    );
  }

  static Either<Failure, BusLayout> validateLayout(BusLayout layout) {
    if (layout.id.trim().isEmpty ||
        layout.schemaVersion != 1 ||
        layout.revision <= 0 ||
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
          !_deckModeMatchesLayoutKind(deck.renderMode, layout.rendererKind)) {
        return const Left<Failure, BusLayout>(
          Failure(type: FailureType.validation, code: 'deck_renderer_mismatch'),
        );
      }

      final gridOccupied = <String>{};
      final positionedBoxes =
          <({double x, double y, double w, double h, double rot})>[];
      final hybridBookableSeats =
          <({LayoutElement element, LogicalRect rect})>[];
      final hybridOverlayElements = <LayoutElement>[];

      HybridDeckLogicalGeometry? hybridGeometry;
      final Failure? deckConfigFailure = switch (deck.renderMode) {
        DeckRenderMode.grid => _validateGridConfig(deck),
        DeckRenderMode.position => _validateCanvasDimensions(deck),
        DeckRenderMode.hybrid =>
          (_validateGridConfig(deck) ?? _validateCanvasDimensions(deck)) ??
              HybridDeckGeometry.compute(deck).fold((Failure f) => f, (
                HybridDeckLogicalGeometry g,
              ) {
                hybridGeometry = g;
                return null;
              }),
      };
      if (deckConfigFailure != null) {
        return Left<Failure, BusLayout>(deckConfigFailure);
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

        if (element.elementTypeKey.trim().isEmpty) {
          return const Left<Failure, BusLayout>(
            Failure(type: FailureType.validation, code: 'invalid_element_type'),
          );
        }

        if (element.isBookable) {
          if (!element.isKnownType) {
            return const Left<Failure, BusLayout>(
              Failure(
                type: FailureType.validation,
                code: 'unsupported_bookable_element',
              ),
            );
          }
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

        switch (deck.renderMode) {
          case DeckRenderMode.grid:
            final err = _validateGridElement(deck, element, gridOccupied);
            if (err != null) {
              return Left<Failure, BusLayout>(err);
            }
          case DeckRenderMode.position:
            final err = _validatePositionElement(
              deck,
              element,
              positionedBoxes,
            );
            if (err != null) {
              return Left<Failure, BusLayout>(err);
            }
          case DeckRenderMode.hybrid:
            final placementRes = classifyHybridElement(element);
            final Failure? hybridErr = placementRes.fold((Failure f) => f, (
              HybridElementPlacement placement,
            ) {
              switch (placement) {
                case HybridElementPlacement.grid:
                  final err = _validateGridElement(deck, element, gridOccupied);
                  if (err != null) {
                    return err;
                  }
                  if (element.isBookable) {
                    hybridBookableSeats.add((
                      element: element,
                      rect: hybridGeometry!.rectForElement(element),
                    ));
                  }
                  return null;
                case HybridElementPlacement.freeformDecor:
                  final err = _validatePositionElement(
                    deck,
                    element,
                    positionedBoxes,
                  );
                  if (err != null) {
                    return err;
                  }
                  if (element.isBookable ||
                      element.knownType != LayoutElementType.empty) {
                    hybridOverlayElements.add(element);
                  }
                  return null;
              }
            });
            if (hybridErr != null) {
              return Left<Failure, BusLayout>(hybridErr);
            }
        }
      }

      if (deck.renderMode == DeckRenderMode.hybrid) {
        for (final seat in hybridBookableSeats) {
          for (final decor in hybridOverlayElements) {
            if (LayoutRotationGeometry.overlapsRotatedRects(
              ax: seat.rect.x,
              ay: seat.rect.y,
              aw: seat.rect.width,
              ah: seat.rect.height,
              aRotationDeg: 0.0,
              bx: decor.x!,
              by: decor.y!,
              bw: decor.width!,
              bh: decor.height!,
              bRotationDeg: decor.rotationDeg,
              eps: _eps,
            )) {
              return Left<Failure, BusLayout>(
                Failure(
                  type: FailureType.validation,
                  code: 'overlapping_layout_elements',
                  debugMessage:
                      'Freeform overlay element "${decor.id}" overlaps bookable grid seat "${seat.element.id}" in deck "${deck.id}".',
                ),
              );
            }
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

  static bool _deckModeMatchesLayoutKind(
    DeckRenderMode mode,
    LayoutRendererKind layoutKind,
  ) {
    return switch (mode) {
      DeckRenderMode.grid => layoutKind == LayoutRendererKind.grid,
      DeckRenderMode.position => layoutKind == LayoutRendererKind.position,
      DeckRenderMode.hybrid =>
        layoutKind == LayoutRendererKind.grid ||
            layoutKind == LayoutRendererKind.position,
    };
  }

  static Failure? _validateGridConfig(DeckLayout deck) {
    final rows = deck.rows;
    final cols = deck.columns;
    if (rows == null || rows <= 0 || cols == null || cols <= 0) {
      return const Failure(
        type: FailureType.validation,
        code: 'invalid_grid_dimensions',
      );
    }
    final gridConfig = deck.gridConfig;
    if (gridConfig != null) {
      if (gridConfig.columnWeights.isNotEmpty) {
        if (gridConfig.columnWeights.length != cols) {
          return Failure(
            type: FailureType.validation,
            code: 'invalid_grid_column_weights',
            debugMessage:
                'Deck "${deck.id}" columnWeights length (${gridConfig.columnWeights.length}) must equal columns ($cols).',
          );
        }
        for (final w in gridConfig.columnWeights) {
          if (!w.isFinite || w <= 0) {
            return Failure(
              type: FailureType.validation,
              code: 'invalid_grid_column_weights',
              debugMessage:
                  'Deck "${deck.id}" columnWeights must contain only finite positive values.',
            );
          }
        }
      }

      if (!gridConfig.rowGap.isFinite ||
          gridConfig.rowGap < 0 ||
          !gridConfig.columnGap.isFinite ||
          gridConfig.columnGap < 0) {
        return Failure(
          type: FailureType.validation,
          code: 'invalid_grid_gaps',
          debugMessage:
              'Deck "${deck.id}" rowGap and columnGap must be finite and non-negative.',
        );
      }

      final aspect = gridConfig.cellAspectRatio;
      if (aspect != null && (!aspect.isFinite || aspect <= 0)) {
        return Failure(
          type: FailureType.validation,
          code: 'invalid_cell_aspect_ratio',
          debugMessage:
              'Deck "${deck.id}" cellAspectRatio must be finite and positive.',
        );
      }
    }
    return null;
  }

  static Failure? _validateCanvasDimensions(DeckLayout deck) {
    final w = deck.canvasWidth;
    final h = deck.canvasHeight;
    if (w == null ||
        h == null ||
        !w.isFinite ||
        !h.isFinite ||
        w <= 0 ||
        h <= 0) {
      return const Failure(
        type: FailureType.validation,
        code: 'invalid_canvas_dimensions',
      );
    }
    return null;
  }

  static Failure? _validateGridElement(
    DeckLayout deck,
    LayoutElement element,
    Set<String> gridOccupied,
  ) {
    if (!element.rotationDeg.isFinite) {
      return Failure(
        type: FailureType.validation,
        code: 'invalid_grid_coordinates',
        debugMessage: 'Element "${element.id}" rotationDeg must be finite.',
      );
    }
    final r = element.row;
    final c = element.column;
    final rSpan = element.rowSpan;
    final cSpan = element.colSpan;
    if (rSpan <= 0 || cSpan <= 0) {
      return Failure(
        type: FailureType.validation,
        code: 'invalid_grid_span',
        debugMessage:
            'Element "${element.id}" rowSpan ($rSpan) and colSpan ($cSpan) must be positive.',
      );
    }
    if (r == null ||
        c == null ||
        r < 0 ||
        c < 0 ||
        r + rSpan > deck.rows! ||
        c + cSpan > deck.columns!) {
      return const Failure(
        type: FailureType.validation,
        code: 'invalid_grid_coordinates',
      );
    }
    if (element.isBookable || element.knownType != LayoutElementType.empty) {
      for (var rr = r; rr < r + rSpan; rr++) {
        for (var cc = c; cc < c + cSpan; cc++) {
          final cellKey = '$rr:$cc';
          if (!gridOccupied.add(cellKey)) {
            return const Failure(
              type: FailureType.validation,
              code: 'overlapping_layout_elements',
            );
          }
        }
      }
    }
    return null;
  }

  static Failure? _validatePositionElement(
    DeckLayout deck,
    LayoutElement element,
    List<({double x, double y, double w, double h, double rot})>
    positionedBoxes,
  ) {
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
        h <= 0) {
      return const Failure(
        type: FailureType.validation,
        code: 'invalid_position_coordinates',
      );
    }

    final rotatedBounds = LayoutRotationGeometry.computeRotatedBounds(
      x: x,
      y: y,
      width: w,
      height: h,
      rotationDeg: element.rotationDeg,
    );
    if (rotatedBounds.minX < -_eps ||
        rotatedBounds.minY < -_eps ||
        rotatedBounds.maxX > deck.canvasWidth! + _eps ||
        rotatedBounds.maxY > deck.canvasHeight! + _eps) {
      return Failure(
        type: FailureType.validation,
        code: 'invalid_position_coordinates',
        debugMessage:
            'Element "${element.id}" rotated bounds exceed deck "${deck.id}" canvas.',
      );
    }

    if (element.isBookable || element.knownType != LayoutElementType.empty) {
      for (final existing in positionedBoxes) {
        if (LayoutRotationGeometry.overlapsRotatedRects(
          ax: x,
          ay: y,
          aw: w,
          ah: h,
          aRotationDeg: element.rotationDeg,
          bx: existing.x,
          by: existing.y,
          bw: existing.w,
          bh: existing.h,
          bRotationDeg: existing.rot,
          eps: _eps,
        )) {
          return const Failure(
            type: FailureType.validation,
            code: 'overlapping_layout_elements',
          );
        }
      }
      positionedBoxes.add((x: x, y: y, w: w, h: h, rot: element.rotationDeg));
    }
    return null;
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
