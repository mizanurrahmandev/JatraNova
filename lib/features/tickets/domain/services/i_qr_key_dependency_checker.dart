import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';

/// Read-only check verifying whether persisted SQLite `ticket_qr_tokens` rows
/// already depend on a given encryption `key_version`.
abstract class IQrKeyDependencyChecker {
  Future<Either<Failure, bool>> hasDependentEncryptedTokens(int keyVersion);
}
