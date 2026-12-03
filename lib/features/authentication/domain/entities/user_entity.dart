import 'package:equatable/equatable.dart';

/// Domain representation of a local passenger account.
///
/// Intentionally excludes raw passwords, password confirmation, and stored
/// credential hashes so sensitive values never leave the data/security
/// boundary.
class UserEntity extends Equatable {
  const UserEntity({
    required this.id,
    required this.fullName,
    required this.mobile,
    this.email,
    this.avatarKey = 'initials',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String fullName;
  final String mobile;
  final String? email;
  final String avatarKey;
  final DateTime createdAt;
  final DateTime updatedAt;

  @override
  List<Object?> get props => <Object?>[
    id,
    fullName,
    mobile,
    email,
    avatarKey,
    createdAt,
    updatedAt,
  ];
}
