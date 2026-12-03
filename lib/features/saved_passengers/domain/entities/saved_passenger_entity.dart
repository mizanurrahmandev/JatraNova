import 'package:equatable/equatable.dart';

/// Domain entity representing a saved Friend or Family passenger profile owned
/// by an authenticated user. Never represents a login account.
class SavedPassengerEntity extends Equatable {
  const SavedPassengerEntity({
    required this.id,
    required this.userId,
    required this.fullName,
    required this.displayName,
    required this.mobile,
    this.email,
    this.relationshipLabel,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String userId;
  final String fullName;
  final String displayName;
  final String mobile;
  final String? email;
  final String? relationshipLabel;
  final DateTime createdAt;
  final DateTime updatedAt;

  @override
  List<Object?> get props => <Object?>[
    id,
    userId,
    fullName,
    displayName,
    mobile,
    email,
    relationshipLabel,
    createdAt,
    updatedAt,
  ];
}
