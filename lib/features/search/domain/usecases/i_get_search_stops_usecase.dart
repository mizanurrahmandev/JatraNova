import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';

abstract class IGetSearchStopsUsecase {
  Future<Either<Failure, List<StopEntity>>> call({
    required String languageCode,
  });
}
