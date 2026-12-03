import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/repositories/i_booking_draft_repository.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_clear_booking_draft_usecase.dart';

@Injectable(as: IClearBookingDraftUsecase)
class ClearBookingDraftUsecaseImpl implements IClearBookingDraftUsecase {
  ClearBookingDraftUsecaseImpl(this._repository);

  final IBookingDraftRepository _repository;

  @override
  Future<Either<Failure, Unit>> call() => _repository.clearDraft();
}
