import 'dart:convert';
import 'dart:typed_data';

import 'package:equatable/equatable.dart';

/// Immutable QR Code module grid produced strictly in-memory for rendering
/// and PDF vector drawing without exposing raw QR token strings to UI state.
class QrCodeMatrix extends Equatable {
  QrCodeMatrix({
    required this.version,
    required this.dimension,
    required List<bool> modules,
  }) : assert(modules.length == dimension * dimension),
       _modules = List<bool>.unmodifiable(modules);

  final int version;
  final int dimension;
  final List<bool> _modules;

  bool isDark(int row, int col) {
    if (row < 0 || col < 0 || row >= dimension || col >= dimension) {
      return false;
    }
    return _modules[row * dimension + col];
  }

  @override
  List<Object?> get props => <Object?>[version, dimension, _modules];

  @override
  String toString() =>
      'QrCodeMatrix(version: $version, dimension: $dimension)';
}

class _QrVersionSpec {
  const _QrVersionSpec({
    required this.version,
    required this.dimension,
    required this.dataCodewords,
    required this.ecCodewords,
    required this.alignmentCenter,
  });

  final int version;
  final int dimension;
  final int dataCodewords;
  final int ecCodewords;
  final int? alignmentCenter;
}

/// Dependency-free ISO/IEC 18004 Byte-mode QR Code encoder (EC Level L,
/// Versions 1–5, single Reed-Solomon block) supporting up to 106 UTF-8 bytes
/// (including JatraNova's 43-byte opaque raw QR tokens in Version 3 29x29).
abstract final class QrMatrixEncoder {
  static const List<_QrVersionSpec> _specs = <_QrVersionSpec>[
    _QrVersionSpec(
      version: 1,
      dimension: 21,
      dataCodewords: 19,
      ecCodewords: 7,
      alignmentCenter: null,
    ),
    _QrVersionSpec(
      version: 2,
      dimension: 25,
      dataCodewords: 34,
      ecCodewords: 10,
      alignmentCenter: 18,
    ),
    _QrVersionSpec(
      version: 3,
      dimension: 29,
      dataCodewords: 55,
      ecCodewords: 15,
      alignmentCenter: 22,
    ),
    _QrVersionSpec(
      version: 4,
      dimension: 33,
      dataCodewords: 80,
      ecCodewords: 20,
      alignmentCenter: 26,
    ),
    _QrVersionSpec(
      version: 5,
      dimension: 37,
      dataCodewords: 108,
      ecCodewords: 26,
      alignmentCenter: 30,
    ),
  ];

  static final _Gf256Tables _gf = _Gf256Tables();

  /// Encodes [payload] into a standard scannable [QrCodeMatrix].
  ///
  /// Throws [ArgumentError] if [payload] is empty or exceeds 106 UTF-8 bytes.
  static QrCodeMatrix encode(String payload) {
    final bytes = utf8.encode(payload);
    if (bytes.isEmpty) {
      throw ArgumentError.value(payload, 'payload', 'QR payload is empty');
    }

    // Byte mode overhead: 4-bit mode (`0100`) + 8-bit length (`v1..v9`) = 2 bytes.
    final neededBytes = bytes.length + 2;
    _QrVersionSpec? chosen;
    for (final spec in _specs) {
      if (spec.dataCodewords >= neededBytes) {
        chosen = spec;
        break;
      }
    }
    if (chosen == null) {
      throw ArgumentError.value(
        bytes.length,
        'payload',
        'QR payload exceeds supported single-block capacity (106 bytes)',
      );
    }

    final dataCodewords = _buildDataCodewords(bytes, chosen.dataCodewords);
    final ecCodewords = _computeReedSolomonEc(
      dataCodewords,
      chosen.ecCodewords,
    );
    final allCodewords = Uint8List(
      dataCodewords.length + ecCodewords.length,
    );
    allCodewords.setAll(0, dataCodewords);
    allCodewords.setAll(dataCodewords.length, ecCodewords);

    final dim = chosen.dimension;
    final fixed = List<bool>.filled(dim * dim, false);
    final dark = List<bool>.filled(dim * dim, false);

    _placeFunctionPatterns(
      dim: dim,
      version: chosen.version,
      alignmentCenter: chosen.alignmentCenter,
      fixed: fixed,
      dark: dark,
    );
    _placeDataBits(dim: dim, codewords: allCodewords, fixed: fixed, dark: dark);

    var bestScore = 1 << 30;
    List<bool>? bestModules;
    for (var mask = 0; mask < 8; mask++) {
      final candidate = List<bool>.from(dark);
      _applyMask(dim: dim, mask: mask, fixed: fixed, modules: candidate);
      _placeFormatInfo(dim: dim, mask: mask, modules: candidate);
      final penalty = _computePenalty(dim: dim, modules: candidate);
      if (penalty < bestScore) {
        bestScore = penalty;
        bestModules = candidate;
      }
    }

    return QrCodeMatrix(
      version: chosen.version,
      dimension: dim,
      modules: bestModules!,
    );
  }

  static Uint8List _buildDataCodewords(List<int> bytes, int totalDataBytes) {
    final bitBuffer = <int>[];
    void appendBits(int value, int bitCount) {
      for (var i = bitCount - 1; i >= 0; i--) {
        bitBuffer.add((value >> i) & 1);
      }
    }

    appendBits(0x04, 4); // Byte mode indicator
    appendBits(bytes.length, 8);
    for (final b in bytes) {
      appendBits(b, 8);
    }

    final capacityBits = totalDataBytes * 8;
    final terminatorLen = (capacityBits - bitBuffer.length).clamp(0, 4);
    appendBits(0, terminatorLen);

    while (bitBuffer.length % 8 != 0) {
      bitBuffer.add(0);
    }

    final result = Uint8List(totalDataBytes);
    var byteIdx = 0;
    for (var i = 0; i < bitBuffer.length; i += 8) {
      var v = 0;
      for (var b = 0; b < 8; b++) {
        v = (v << 1) | bitBuffer[i + b];
      }
      result[byteIdx++] = v;
    }

    const padBytes = <int>[0xEC, 0x11];
    var padIdx = 0;
    while (byteIdx < totalDataBytes) {
      result[byteIdx++] = padBytes[padIdx % 2];
      padIdx++;
    }
    return result;
  }

  static Uint8List _computeReedSolomonEc(Uint8List data, int ecCount) {
    final generator = _buildGeneratorPolynomial(ecCount);
    final remainder = Uint8List(ecCount);
    for (final b in data) {
      final factor = b ^ remainder[0];
      for (var i = 0; i < ecCount - 1; i++) {
        remainder[i] = remainder[i + 1];
      }
      remainder[ecCount - 1] = 0;
      if (factor != 0) {
        for (var i = 0; i < ecCount; i++) {
          remainder[i] ^= _gf.multiply(generator[i], factor);
        }
      }
    }
    return remainder;
  }

  static Uint8List _buildGeneratorPolynomial(int degree) {
    var coeffs = Uint8List(degree);
    coeffs[degree - 1] = 1;
    var root = 1;
    for (var i = 0; i < degree; i++) {
      for (var j = 0; j < coeffs.length; j++) {
        coeffs[j] = _gf.multiply(coeffs[j], root);
        if (j + 1 < coeffs.length) {
          coeffs[j] ^= coeffs[j + 1];
        }
      }
      root = _gf.multiply(root, 0x02);
    }
    return coeffs;
  }

  static void _placeFunctionPatterns({
    required int dim,
    required int version,
    required int? alignmentCenter,
    required List<bool> fixed,
    required List<bool> dark,
  }) {
    void setFixed(int r, int c, bool isDark) {
      if (r < 0 || c < 0 || r >= dim || c >= dim) return;
      final idx = r * dim + c;
      fixed[idx] = true;
      dark[idx] = isDark;
    }

    void placeFinderWithSeparator(int top, int left) {
      for (var dr = -1; dr <= 7; dr++) {
        for (var dc = -1; dc <= 7; dc++) {
          final r = top + dr;
          final c = left + dc;
          if (r < 0 || c < 0 || r >= dim || c >= dim) continue;
          final inFinder = dr >= 0 && dr <= 6 && dc >= 0 && dc <= 6;
          if (!inFinder) {
            setFixed(r, c, false);
            continue;
          }
          final border = dr == 0 || dr == 6 || dc == 0 || dc == 6;
          final center = dr >= 2 && dr <= 4 && dc >= 2 && dc <= 4;
          setFixed(r, c, border || center);
        }
      }
    }

    placeFinderWithSeparator(0, 0);
    placeFinderWithSeparator(0, dim - 7);
    placeFinderWithSeparator(dim - 7, 0);

    // Alignment pattern for versions >= 2 (single non-overlapping center).
    if (alignmentCenter != null) {
      for (var dr = -2; dr <= 2; dr++) {
        for (var dc = -2; dc <= 2; dc++) {
          final border = dr.abs() == 2 || dc.abs() == 2;
          final center = dr == 0 && dc == 0;
          setFixed(alignmentCenter + dr, alignmentCenter + dc, border || center);
        }
      }
    }

    // Timing patterns (row 6 and col 6).
    for (var i = 8; i < dim - 8; i++) {
      final isDark = i % 2 == 0;
      if (!fixed[6 * dim + i]) setFixed(6, i, isDark);
      if (!fixed[i * dim + 6]) setFixed(i, 6, isDark);
    }

    // Dark module.
    setFixed(4 * version + 9, 8, true);

    // Reserve format information strips as fixed so data placement skips them.
    for (var i = 0; i <= 8; i++) {
      if (!fixed[8 * dim + i]) fixed[8 * dim + i] = true;
      if (!fixed[i * dim + 8]) fixed[i * dim + 8] = true;
    }
    for (var i = 0; i < 8; i++) {
      fixed[8 * dim + (dim - 1 - i)] = true;
      if (i < 7) {
        fixed[(dim - 1 - i) * dim + 8] = true;
      }
    }
  }

  static void _placeDataBits({
    required int dim,
    required Uint8List codewords,
    required List<bool> fixed,
    required List<bool> dark,
  }) {
    var bitIndex = 0;
    final totalBits = codewords.length * 8;
    var upward = true;

    for (var rightCol = dim - 1; rightCol >= 1; rightCol -= 2) {
      if (rightCol == 6) {
        rightCol = 5;
      }
      for (var step = 0; step < dim; step++) {
        final r = upward ? (dim - 1 - step) : step;
        for (var dx = 0; dx < 2; dx++) {
          final c = rightCol - dx;
          final idx = r * dim + c;
          if (fixed[idx]) continue;
          var bit = false;
          if (bitIndex < totalBits) {
            final byteVal = codewords[bitIndex >> 3];
            bit = ((byteVal >> (7 - (bitIndex & 7))) & 1) == 1;
            bitIndex++;
          }
          dark[idx] = bit;
        }
      }
      upward = !upward;
    }
  }

  static void _applyMask({
    required int dim,
    required int mask,
    required List<bool> fixed,
    required List<bool> modules,
  }) {
    for (var r = 0; r < dim; r++) {
      for (var c = 0; c < dim; c++) {
        final idx = r * dim + c;
        if (fixed[idx]) continue;
        final invert = switch (mask) {
          0 => (r + c) % 2 == 0,
          1 => r % 2 == 0,
          2 => c % 3 == 0,
          3 => (r + c) % 3 == 0,
          4 => ((r ~/ 2) + (c ~/ 3)) % 2 == 0,
          5 => ((r * c) % 2) + ((r * c) % 3) == 0,
          6 => (((r * c) % 2) + ((r * c) % 3)) % 2 == 0,
          7 => (((r + c) % 2) + ((r * c) % 3)) % 2 == 0,
          _ => false,
        };
        if (invert) {
          modules[idx] = !modules[idx];
        }
      }
    }
  }

  static void _placeFormatInfo({
    required int dim,
    required int mask,
    required List<bool> modules,
  }) {
    // EC Level L indicator = 01 (binary).
    final data5 = (0x01 << 3) | (mask & 0x07);
    var rem = data5 << 10;
    for (var i = 14; i >= 10; i--) {
      if (((rem >> i) & 1) == 1) {
        rem ^= 0x537 << (i - 10);
      }
    }
    final formatBits = ((data5 << 10) | rem) ^ 0x5412;

    for (var i = 0; i <= 14; i++) {
      final b = ((formatBits >> (14 - i)) & 1) == 1;
      if (i < 6) {
        modules[8 * dim + i] = b;
      } else if (i == 6) {
        modules[8 * dim + 7] = b;
      } else if (i == 7) {
        modules[8 * dim + 8] = b;
      } else if (i == 8) {
        modules[7 * dim + 8] = b;
      } else {
        modules[(14 - i) * dim + 8] = b;
      }

      if (i < 7) {
        modules[(dim - 1 - i) * dim + 8] = b;
      } else {
        modules[8 * dim + (dim - 15 + i)] = b;
      }
    }
  }

  static int _computePenalty({
    required int dim,
    required List<bool> modules,
  }) {
    var penalty = 0;

    // Rule 1: Adjacent modules in row/col in same color (5+ => 3 + extra).
    for (var r = 0; r < dim; r++) {
      var runColor = modules[r * dim];
      var runLen = 1;
      for (var c = 1; c < dim; c++) {
        final cur = modules[r * dim + c];
        if (cur == runColor) {
          runLen++;
        } else {
          if (runLen >= 5) penalty += 3 + (runLen - 5);
          runColor = cur;
          runLen = 1;
        }
      }
      if (runLen >= 5) penalty += 3 + (runLen - 5);
    }
    for (var c = 0; c < dim; c++) {
      var runColor = modules[c];
      var runLen = 1;
      for (var r = 1; r < dim; r++) {
        final cur = modules[r * dim + c];
        if (cur == runColor) {
          runLen++;
        } else {
          if (runLen >= 5) penalty += 3 + (runLen - 5);
          runColor = cur;
          runLen = 1;
        }
      }
      if (runLen >= 5) penalty += 3 + (runLen - 5);
    }

    // Rule 2: 2x2 blocks of same color.
    for (var r = 0; r < dim - 1; r++) {
      for (var c = 0; c < dim - 1; c++) {
        final v = modules[r * dim + c];
        if (modules[r * dim + c + 1] == v &&
            modules[(r + 1) * dim + c] == v &&
            modules[(r + 1) * dim + c + 1] == v) {
          penalty += 3;
        }
      }
    }

    // Rule 3: 1:1:3:1:1 finder-like ratios with 4 light modules.
    for (var r = 0; r < dim; r++) {
      for (var c = 0; c <= dim - 11; c++) {
        if (_matchesFinderPatternRow(dim, modules, r, c, true) ||
            _matchesFinderPatternRow(dim, modules, c, r, false)) {
          penalty += 40;
        }
      }
    }

    // Rule 4: Dark proportion deviation from 50%.
    var darkCount = 0;
    for (final m in modules) {
      if (m) darkCount++;
    }
    final total = dim * dim;
    final percent = (darkCount * 100) ~/ total;
    final k = ((percent - 50).abs()) ~/ 5;
    penalty += k * 10;

    return penalty;
  }

  static bool _matchesFinderPatternRow(
    int dim,
    List<bool> m,
    int a,
    int b,
    bool horizontal,
  ) {
    bool at(int offset) =>
        horizontal ? m[a * dim + b + offset] : m[(a + offset) * dim + b];

    // Pattern `10111010000` or `00001011101`
    final p1 =
        at(0) &&
        !at(1) &&
        at(2) &&
        at(3) &&
        at(4) &&
        !at(5) &&
        at(6) &&
        !at(7) &&
        !at(8) &&
        !at(9) &&
        !at(10);
    final p2 =
        !at(0) &&
        !at(1) &&
        !at(2) &&
        !at(3) &&
        at(4) &&
        !at(5) &&
        at(6) &&
        at(7) &&
        at(8) &&
        !at(9) &&
        at(10);
    return p1 || p2;
  }
}

class _Gf256Tables {
  _Gf256Tables() {
    var x = 1;
    for (var i = 0; i < 255; i++) {
      exp[i] = x;
      log[x] = i;
      x <<= 1;
      if ((x & 0x100) != 0) {
        x ^= 0x11D;
      }
    }
  }

  final Uint8List exp = Uint8List(255);
  final Uint8List log = Uint8List(256);

  int multiply(int a, int b) {
    if (a == 0 || b == 0) return 0;
    return exp[(log[a] + log[b]) % 255];
  }
}
