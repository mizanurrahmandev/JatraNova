import 'package:equatable/equatable.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';

/// Severity level for layout schema and geometry validation diagnostics.
enum LayoutValidationSeverity { error, warning }

/// Single structural, semantic, or visual diagnostic produced during layout
/// validation.
class LayoutValidationIssue extends Equatable {
  const LayoutValidationIssue({
    required this.severity,
    required this.code,
    this.deckId,
    this.elementId,
    this.debugMessage,
  });

  final LayoutValidationSeverity severity;
  final String code;
  final String? deckId;
  final String? elementId;
  final String? debugMessage;

  bool get isError => severity == LayoutValidationSeverity.error;

  bool get isWarning => severity == LayoutValidationSeverity.warning;

  @override
  List<Object?> get props => <Object?>[
    severity,
    code,
    deckId,
    elementId,
    debugMessage,
  ];
}

/// Aggregate result separating blocking fatal validation errors from non-fatal
/// visual/usability warnings for a [BusLayout].
class LayoutValidationReport extends Equatable {
  const LayoutValidationReport({
    this.layout,
    this.issues = const <LayoutValidationIssue>[],
  });

  final BusLayout? layout;
  final List<LayoutValidationIssue> issues;

  List<LayoutValidationIssue> get errors => issues
      .where((LayoutValidationIssue i) => i.isError)
      .toList(growable: false);

  List<LayoutValidationIssue> get warnings => issues
      .where((LayoutValidationIssue i) => i.isWarning)
      .toList(growable: false);

  bool get isValid => errors.isEmpty;

  bool get hasWarnings => warnings.isNotEmpty;

  @override
  List<Object?> get props => <Object?>[layout, issues];
}
