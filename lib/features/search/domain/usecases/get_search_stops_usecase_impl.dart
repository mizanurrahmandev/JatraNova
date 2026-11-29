import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';
import 'package:jatra_nova/features/search/domain/repositories/i_search_repository.dart';
import 'package:jatra_nova/features/search/domain/usecases/i_get_search_stops_usecase.dart';

@Injectable(as: IGetSearchStopsUsecase)
class GetSearchStopsUsecaseImpl implements IGetSearchStopsUsecase {
  GetSearchStopsUsecaseImpl(this._repository);

  final ISearchRepository _repository;

  @override
  Future<Either<Failure, List<StopEntity>>> call({
    required String languageCode,
  }) {
    return _repository.getStops(languageCode: languageCode);
  }
}
