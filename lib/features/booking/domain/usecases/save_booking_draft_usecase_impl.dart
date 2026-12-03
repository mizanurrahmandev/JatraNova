import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';
import 'package:jatra_nova/features/booking/domain/repositories/i_booking_draft_repository.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_save_booking_draft_usecase.dart';

@Injectable(as: ISaveBookingDraftUsecase)
class SaveBookingDraftUsecaseImpl implements ISaveBookingDraftUsecase {
  SaveBookingDraftUsecaseImpl(this._repository);

  final IBookingDraftRepository _repository;

  @override
  Future<Either<Failure, BookingDraftEntity>> call(BookingDraftEntity draft) =>
      _repository.saveDraft(draft);
}
