import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_args.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_entities.dart';

abstract class DemoPaymentEvent extends Equatable {
  const DemoPaymentEvent();

  @override
  List<Object?> get props => const <Object?>[];
}

class DemoPaymentStarted extends DemoPaymentEvent {
  const DemoPaymentStarted(
    this.args, {
    this.languageCode = AppConstants.defaultLanguageCode,
  });

  final DemoPaymentArgs args;
  final String languageCode;

  @override
  List<Object?> get props => <Object?>[args, languageCode];
}

class DemoPaymentMethodSelected extends DemoPaymentEvent {
  const DemoPaymentMethodSelected(this.method);

  final DemoPaymentMethod method;

  @override
  List<Object?> get props => <Object?>[method];
}

class DemoPaymentOutcomeSelected extends DemoPaymentEvent {
  const DemoPaymentOutcomeSelected(this.outcome);

  final DemoPaymentOutcome outcome;

  @override
  List<Object?> get props => <Object?>[outcome];
}

class DemoPaymentConfirmed extends DemoPaymentEvent {
  const DemoPaymentConfirmed();
}

class DemoPaymentCancelled extends DemoPaymentEvent {
  const DemoPaymentCancelled();
}

class DemoPaymentRetryRequested extends DemoPaymentEvent {
  const DemoPaymentRetryRequested();
}

class DemoPaymentHoldTicked extends DemoPaymentEvent {
  const DemoPaymentHoldTicked();
}

class DemoPaymentHoldRefreshRequested extends DemoPaymentEvent {
  const DemoPaymentHoldRefreshRequested();
}

class DemoPaymentHoldExpired extends DemoPaymentEvent {
  const DemoPaymentHoldExpired();
}

class DemoPaymentSessionChanged extends DemoPaymentEvent {
  const DemoPaymentSessionChanged(this.session);

  final SessionState session;

  @override
  List<Object?> get props => <Object?>[session];
}
