import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/utils/screen_protection_service.dart';
import 'package:jatra_nova/core/widgets/screen_protection_scope.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(ScreenProtectionServiceImpl.channelName);

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('ScreenProtectionServiceImpl', () {
    test(
      'enables on first acquire, keeps enabled across overlapping leases, and disables when last lease releases',
      () async {
        final recordedCalls = <MethodCall>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (MethodCall call) async {
              recordedCalls.add(call);
              return true;
            });

        final service = ScreenProtectionServiceImpl.forTesting(
          channel: channel,
          isAndroidPlatform: () => true,
        );
        final tokenA = Object();
        final tokenB = Object();

        expect(service.isProtected, isFalse);
        expect(service.activeLeaseCount, 0);

        await service.acquire(tokenA);
        expect(service.isProtected, isTrue);
        expect(service.activeLeaseCount, 1);
        expect(
          recordedCalls.map((c) => c.method).toList(),
          <String>[ScreenProtectionServiceImpl.enableMethod],
        );
        expect(recordedCalls.single.arguments, isNull);

        // Repeated acquire with same or additional token does not re-emit enable or fail.
        await service.acquire(tokenA);
        await service.acquire(tokenB);
        expect(service.isProtected, isTrue);
        expect(service.activeLeaseCount, 2);
        expect(
          recordedCalls.map((c) => c.method).toList(),
          <String>[ScreenProtectionServiceImpl.enableMethod],
        );

        // Releasing one lease keeps protection active.
        await service.release(tokenA);
        expect(service.isProtected, isTrue);
        expect(service.activeLeaseCount, 1);
        expect(
          recordedCalls.map((c) => c.method).toList(),
          <String>[ScreenProtectionServiceImpl.enableMethod],
        );

        // Releasing final lease disables protection.
        await service.release(tokenB);
        expect(service.isProtected, isFalse);
        expect(service.activeLeaseCount, 0);
        expect(
          recordedCalls.map((c) => c.method).toList(),
          <String>[
            ScreenProtectionServiceImpl.enableMethod,
            ScreenProtectionServiceImpl.disableMethod,
          ],
        );

        // Repeated release / unknown token release is a safe no-op.
        await service.release(tokenB);
        await service.release(Object());
        expect(service.isProtected, isFalse);
        expect(recordedCalls.length, 2);
      },
    );

    test('serializes rapid back-to-back acquire and release cleanly', () async {
      final methods = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
            methods.add(call.method);
            return true;
          });

      final service = ScreenProtectionServiceImpl.forTesting(
        channel: channel,
        isAndroidPlatform: () => true,
      );
      final token1 = Object();
      final token2 = Object();

      final f1 = service.acquire(token1);
      final f2 = service.release(token1);
      final f3 = service.acquire(token2);
      final f4 = service.release(token2);
      await Future.wait(<Future<void>>[f1, f2, f3, f4]);

      expect(service.isProtected, isFalse);
      expect(service.activeLeaseCount, 0);
      if (methods.isNotEmpty) {
        expect(methods.last, ScreenProtectionServiceImpl.disableMethod);
      }
    });

    test('safely no-ops on non-Android platforms', () async {
      final recordedCalls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
            recordedCalls.add(call);
            return true;
          });

      final service = ScreenProtectionServiceImpl.forTesting(
        channel: channel,
        isAndroidPlatform: () => false,
      );
      final token = Object();

      await service.acquire(token);
      expect(service.isProtected, isFalse);
      await service.release(token);
      expect(service.isProtected, isFalse);
      expect(recordedCalls, isEmpty);
    });

    test('swallows PlatformException and MissingPluginException cleanly', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
            if (call.method == ScreenProtectionServiceImpl.enableMethod) {
              throw PlatformException(code: 'NO_WINDOW', message: 'Unavailable');
            }
            throw MissingPluginException('No implementation found');
          });

      final service = ScreenProtectionServiceImpl.forTesting(
        channel: channel,
        isAndroidPlatform: () => true,
      );
      final token = Object();

      await expectLater(service.acquire(token), completes);
      await expectLater(service.release(token), completes);
      expect(service.isProtected, isFalse);
      expect(service.activeLeaseCount, 0);
    });
  });

  group('ScreenProtectionScope navigation lifecycle', () {
    testWidgets(
      'keeps protection active over dialogs, disables when covered by a PageRoute, re-enables on pop back, and disables on pop',
      (WidgetTester tester) async {
        final methods = <String>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (MethodCall call) async {
              methods.add(call.method);
              return true;
            });

        final service = ScreenProtectionServiceImpl.forTesting(
          channel: channel,
          isAndroidPlatform: () => true,
        );
        final observer = RouteObserver<PageRoute<dynamic>>();

        await tester.pumpWidget(
          MaterialApp(
            navigatorObservers: <NavigatorObserver>[observer],
            home: Builder(
              builder: (BuildContext context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    key: const Key('open_protected_btn'),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ScreenProtectionScope(
                            protectionService: service,
                            routeObserver: observer,
                            child: Builder(
                              builder: (BuildContext innerContext) => Scaffold(
                                body: Column(
                                  children: <Widget>[
                                    ElevatedButton(
                                      key: const Key('open_dialog_btn'),
                                      onPressed: () {
                                        showDialog<void>(
                                          context: innerContext,
                                          builder: (_) => const AlertDialog(
                                            content: Text('Ticket info'),
                                          ),
                                        );
                                      },
                                      child: const Text('Dialog'),
                                    ),
                                    ElevatedButton(
                                      key: const Key('push_unrelated_btn'),
                                      onPressed: () {
                                        Navigator.of(innerContext).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) => const Scaffold(
                                              body: Text('Unrelated page'),
                                            ),
                                          ),
                                        );
                                      },
                                      child: const Text('Unrelated'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );

        expect(service.isProtected, isFalse);
        expect(methods, isEmpty);

        // Push protected screen -> enabled.
        await tester.tap(find.byKey(const Key('open_protected_btn')));
        await tester.pumpAndSettle();
        expect(service.isProtected, isTrue);
        expect(methods, <String>[ScreenProtectionServiceImpl.enableMethod]);

        // Show dialog over protected screen -> stays enabled.
        await tester.tap(find.byKey(const Key('open_dialog_btn')));
        await tester.pumpAndSettle();
        expect(find.text('Ticket info'), findsOneWidget);
        expect(service.isProtected, isTrue);
        expect(methods, <String>[ScreenProtectionServiceImpl.enableMethod]);

        // Close dialog -> stays enabled.
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(service.isProtected, isTrue);

        // Push unrelated PageRoute on top -> disabled while covered.
        await tester.tap(find.byKey(const Key('push_unrelated_btn')));
        await tester.pumpAndSettle();
        expect(find.text('Unrelated page'), findsOneWidget);
        expect(service.isProtected, isFalse);
        expect(methods, <String>[
          ScreenProtectionServiceImpl.enableMethod,
          ScreenProtectionServiceImpl.disableMethod,
        ]);

        // Pop unrelated route -> re-enabled when protected route becomes active again.
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(service.isProtected, isTrue);
        expect(methods, <String>[
          ScreenProtectionServiceImpl.enableMethod,
          ScreenProtectionServiceImpl.disableMethod,
          ScreenProtectionServiceImpl.enableMethod,
        ]);

        // Pop protected route back to home -> disabled cleanly.
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(service.isProtected, isFalse);
        expect(service.activeLeaseCount, 0);
        expect(methods, <String>[
          ScreenProtectionServiceImpl.enableMethod,
          ScreenProtectionServiceImpl.disableMethod,
          ScreenProtectionServiceImpl.enableMethod,
          ScreenProtectionServiceImpl.disableMethod,
        ]);
      },
    );
  });
}
