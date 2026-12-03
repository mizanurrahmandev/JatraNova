import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_qr_key_dependency_checker.dart';
import 'package:sqflite/sqflite.dart';

/// Read-only SQLite checker verifying whether any `ticket_qr_tokens` rows
/// already store ciphertext encrypted under a specific `key_version`.
@LazySingleton(as: IQrKeyDependencyChecker)
class QrKeyDependencyCheckerImpl implements IQrKeyDependencyChecker {
  QrKeyDependencyCheckerImpl(this._database);

  final Database _database;

  @override
  Future<Either<Failure, bool>> hasDependentEncryptedTokens(
    int keyVersion,
  ) async {
    if (keyVersion < 1) {
      return const Left<Failure, bool>(
        Failure(
          type: FailureType.validation,
          code: 'unsupported_qr_key_version',
        ),
      );
    }

    try {
      final rows = await _database.query(
        DbTables.ticketQrTokens,
        columns: const <String>[TicketQrTokensCols.id],
        where:
            '${TicketQrTokensCols.encryptedToken} IS NOT NULL '
            'AND ${TicketQrTokensCols.keyVersion} = ?',
        whereArgs: <Object?>[keyVersion],
        limit: 1,
      );
      return Right<Failure, bool>(rows.isNotEmpty);
    } on DatabaseException {
      return const Left<Failure, bool>(
        Failure(type: FailureType.database, code: 'qr_dependency_check_failed'),
      );
    } catch (_) {
      return const Left<Failure, bool>(
        Failure(type: FailureType.unknown, code: 'qr_dependency_check_failed'),
      );
    }
  }
}
