import 'package:flutter/services.dart';
import 'package:injectable/injectable.dart';

/// Abstraction for exiting the application on system back at root destinations
/// such as the Welcome screen, enabling deterministic widget testing.
abstract class IAppExitHandler {
  Future<void> exitApp();
}

@LazySingleton(as: IAppExitHandler)
class AppExitHandlerImpl implements IAppExitHandler {
  @override
  Future<void> exitApp() => SystemNavigator.pop();
}
