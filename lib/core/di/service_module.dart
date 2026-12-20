import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

/// Registers external singletons and platform plugins for `get_it`.
@module
abstract class ServiceModule {
  @preResolve
  Future<SharedPreferences> get sharedPreferences =>
      SharedPreferences.getInstance();

  @preResolve
  Future<Database> get database => AppDatabase.instance.database;

  @singleton
  AppDatabase get appDatabase => AppDatabase.instance;

  @lazySingleton
  AssetBundle get assetBundle => rootBundle;

  @lazySingleton
  RouteObserver<PageRoute<dynamic>> get pageRouteObserver =>
      RouteObserver<PageRoute<dynamic>>();

  /// Lazily constructs [FlutterSecureStorage] without triggering platform-channel
  /// I/O during app startup. Android sets `resetOnError: false` so Keystore read
  /// failures fail closed rather than silently wiping master encryption keys.
  @lazySingleton
  FlutterSecureStorage get flutterSecureStorage => const FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: false, migrateWithBackup: false),
  );
}
