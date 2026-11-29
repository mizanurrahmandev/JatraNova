import 'package:equatable/equatable.dart';

abstract class HomeEvent extends Equatable {
  const HomeEvent();

  @override
  List<Object?> get props => <Object?>[];
}

class HomeStarted extends HomeEvent {
  const HomeStarted({required this.languageCode, this.userId});

  final String languageCode;
  final String? userId;

  @override
  List<Object?> get props => <Object?>[languageCode, userId];
}
