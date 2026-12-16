import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winphone_install/winphone_install.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final TestDefaultBinaryMessenger messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const MethodChannel channel = WinPhoneInstaller.defaultChannel;
  const WinPhoneInstaller installer = WinPhoneInstaller();
  final List<MethodCall> calls = <MethodCall>[];

  void answer(Object? Function(MethodCall call) handler) {
    messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
      calls.add(call);
      return handler(call);
    });
  }

  setUp(calls.clear);
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('the channels use the JSON method codec and the runner names', () {
    expect(channel.name, 'lumia/install');
    expect(channel.codec, isA<JSONMethodCodec>());
    expect(WinPhoneInstaller.defaultProgressChannel.name, 'lumia/install/progress');
    expect(WinPhoneInstaller.defaultProgressChannel.codec, isA<JSONMethodCodec>());
  });

  group('install', () {
    test('sends the path and the timeout in seconds, and reads an install', () async {
      answer(
        (_) => <String, Object?>{
          'status': 'installed',
          'errorCode': null,
          'extendedErrorCode': null,
          'errorText': null,
        },
      );
      final WinPhoneInstallResult result = await installer.install(
        r'C:\Data\Users\DefApps\AppData\Local\Packages\x\LocalState\a.appx',
        timeout: const Duration(seconds: 90),
      );
      expect(calls.single.method, 'install');
      expect(calls.single.arguments, <String, Object?>{
        'path': r'C:\Data\Users\DefApps\AppData\Local\Packages\x\LocalState\a.appx',
        'timeoutSeconds': 90,
      });
      expect(result.status, WinPhoneInstallStatus.installed);
      expect(result.isInstalled, isTrue);
      expect(result.errorCode, isNull);
    });

    test('reads a failure with its codes', () async {
      answer(
        (_) => <String, Object?>{
          'status': 'failed',
          'errorCode': '0x80073CF3',
          'extendedErrorCode': '0x80073CFB',
          'errorText': 'Package failed updates, dependency or conflict validation.',
        },
      );
      final WinPhoneInstallResult result = await installer.install('a.appx');
      expect(result.status, WinPhoneInstallStatus.failed);
      expect(result.isInstalled, isFalse);
      expect(result.errorCode, '0x80073CF3');
      expect(result.extendedErrorCode, '0x80073CFB');
      expect(result.errorText, contains('validation'));
    });

    test('reads a timeout, and the default timeout is five minutes', () async {
      answer((_) => <String, Object?>{'status': 'timeout', 'errorText': 'did not finish'});
      final WinPhoneInstallResult result = await installer.install('a.appx');
      expect(result.status, WinPhoneInstallStatus.timeout);
      expect((calls.single.arguments as Map<Object?, Object?>)['timeoutSeconds'], 300);
    });

    test('a timeout under a second is sent as one second', () async {
      answer((_) => <String, Object?>{'status': 'timeout'});
      await installer.install('a.appx', timeout: Duration.zero);
      expect((calls.single.arguments as Map<Object?, Object?>)['timeoutSeconds'], 1);
    });

    test('selfUpdate is its own method with the same arguments', () async {
      answer((_) => <String, Object?>{'status': 'installed'});
      await installer.selfUpdate('b.appx', timeout: const Duration(minutes: 2));
      expect(calls.single.method, 'selfUpdate');
      expect(calls.single.arguments, <String, Object?>{'path': 'b.appx', 'timeoutSeconds': 120});
    });

    test('an app without the capability gets NO_CAPABILITY', () async {
      answer((_) => throw PlatformException(code: 'NO_CAPABILITY', message: 'no packageManagement'));
      await expectLater(
        installer.install('a.appx'),
        throwsA(
          isA<WinPhoneInstallException>()
              .having((WinPhoneInstallException e) => e.code, 'code', WinPhoneInstallException.noCapability)
              .having((WinPhoneInstallException e) => e.message, 'message', 'no packageManagement'),
        ),
      );
    });

    test('a path outside the app folders gets BAD_PATH', () async {
      answer((_) => throw PlatformException(code: 'BAD_PATH'));
      await expectLater(
        installer.install(r'C:\Windows\x.appx'),
        throwsA(
          isA<WinPhoneInstallException>().having(
            (WinPhoneInstallException e) => e.code,
            'code',
            WinPhoneInstallException.badPath,
          ),
        ),
      );
    });

    test('no runner gives UNAVAILABLE', () async {
      await expectLater(
        installer.install('a.appx'),
        throwsA(
          isA<WinPhoneInstallException>().having(
            (WinPhoneInstallException e) => e.code,
            'code',
            WinPhoneInstallException.unavailable,
          ),
        ),
      );
    });
  });

  group('find and listSideloaded', () {
    final Map<String, Object?> package = <String, Object?>{
      'name': 'FlutterLumia.appdist-tester',
      'fullName': 'FlutterLumia.appdist-tester_0.4.1.0_arm__38dy4kfhnzn22',
      'version': '0.4.1.0',
      'publisher': 'CN=flutter-winphone developer',
      'installedLocation': r'C:\Data\Programs\WindowsApps\FlutterLumia.appdist-tester_0.4.1.0_arm__38dy4kfhnzn22',
    };

    test('find sends the names and reads each package', () async {
      answer((_) => <Object?>[package]);
      final List<WinPhonePackage> found = await installer.find(<String>{'FlutterLumia.appdist-tester', 'Other'});
      expect(calls.single.method, 'find');
      expect(calls.single.arguments, <String, Object?>{
        'names': <String>['FlutterLumia.appdist-tester', 'Other'],
      });
      expect(found.single.name, 'FlutterLumia.appdist-tester');
      expect(found.single.version, const WinPhonePackageVersion(0, 4, 1, 0));
      expect(found.single.publisher, 'CN=flutter-winphone developer');
      expect(found.single.installedLocation, endsWith('38dy4kfhnzn22'));
      expect(found.single.origin, isNull);
    });

    test('find returns an empty list when nothing matches', () async {
      answer((_) => <Object?>[]);
      expect(await installer.find(<String>['Nope']), isEmpty);
    });

    test('a package being installed has no location', () async {
      answer((_) => <Object?>[Map<String, Object?>.of(package)..remove('installedLocation')]);
      expect((await installer.find(<String>['FlutterLumia.appdist-tester'])).single.installedLocation, isNull);
    });

    test('listSideloaded reads the count and the packages with their origin', () async {
      answer(
        (_) => <String, Object?>{
          'count': 1,
          'packages': <Object?>[
            <String, Object?>{...package, 'origin': 5},
          ],
        },
      );
      final WinPhoneSideloaded sideloaded = await installer.listSideloaded();
      expect(calls.single.method, 'listSideloaded');
      expect(calls.single.arguments, isNull);
      expect(sideloaded.count, 1);
      expect(sideloaded.packages.single.origin, 5);
      expect(sideloaded.reason, isNull);
    });

    test('listSideloaded may not know the count', () async {
      answer(
        (_) => <String, Object?>{
          'count': null,
          'packages': <Object?>[],
          'reason': 'GetStagedPackageOrigin is missing.',
        },
      );
      final WinPhoneSideloaded sideloaded = await installer.listSideloaded();
      expect(sideloaded.count, isNull);
      expect(sideloaded.packages, isEmpty);
      expect(sideloaded.reason, contains('missing'));
    });
  });

  group('files', () {
    test('launchFile sends the path and returns the runner\'s answer', () async {
      answer((_) => true);
      expect(await installer.launchFile('a.appx'), isTrue);
      expect(calls.single.method, 'launchFile');
      expect(calls.single.arguments, <String, Object?>{'path': 'a.appx'});
      answer((_) => false);
      expect(await installer.launchFile('a.appx'), isFalse);
    });

    test('toDownloads sends the path and the name and returns the saved path', () async {
      answer((_) => <String, Object?>{'savedPath': r'C:\Data\Users\Public\Downloads\app\a (2).appx'});
      expect(await installer.toDownloads('a.appx', 'a.appx'), r'C:\Data\Users\Public\Downloads\app\a (2).appx');
      expect(calls.single.method, 'toDownloads');
      expect(calls.single.arguments, <String, Object?>{'path': 'a.appx', 'fileName': 'a.appx'});
    });

    test('openFiles takes no arguments', () async {
      answer((_) => true);
      expect(await installer.openFiles(), isTrue);
      expect(calls.single.method, 'openFiles');
      expect(calls.single.arguments, isNull);
    });
  });

  test('progress reads the runner\'s events while listened to', () async {
    const EventChannel events = WinPhoneInstaller.defaultProgressChannel;
    bool listened = false;
    messenger.setMockStreamHandler(
      events,
      MockStreamHandler.inline(
        onListen: (Object? arguments, MockStreamHandlerEventSink sink) {
          listened = true;
          sink.success(<String, Object?>{'path': 'a.appx', 'percent': 0, 'state': 'queued'});
          sink.success(<String, Object?>{'path': 'a.appx', 'percent': 40, 'state': 'processing'});
          sink.endOfStream();
        },
      ),
    );
    final List<WinPhoneInstallProgress> seen = await installer.progress.toList();
    expect(seen.map((WinPhoneInstallProgress p) => p.percent), <int>[0, 40]);
    expect(seen.first.state, WinPhoneInstallProgressState.queued);
    expect(seen.last.state, WinPhoneInstallProgressState.processing);
    expect(seen.last.path, 'a.appx');
    expect(listened, isTrue);
    messenger.setMockStreamHandler(events, null);
  });

  group('WinPhonePackageVersion', () {
    test('parses and prints four parts', () {
      expect(WinPhonePackageVersion.parse('0.1.2.0').toString(), '0.1.2.0');
      expect(WinPhonePackageVersion.parse('1.345.18000.0').revision, 0);
    });

    test('refuses other shapes', () {
      for (final String text in <String>['0.1.2', '0.1.2.3.4', 'a.b.c.d', '0.1.70000.0', '-1.0.0.0']) {
        expect(() => WinPhonePackageVersion.parse(text), throwsFormatException, reason: text);
      }
    });

    test('orders part by part, not as text', () {
      final WinPhonePackageVersion a = WinPhonePackageVersion.parse('0.10.0.0');
      final WinPhonePackageVersion b = WinPhonePackageVersion.parse('0.9.0.0');
      expect(a > b, isTrue);
      expect(b < a, isTrue);
      expect(WinPhonePackageVersion.parse('0.1.0.0') < WinPhonePackageVersion.parse('1.345.18000.0'), isTrue);
      expect(WinPhonePackageVersion.parse('0.1.0.0'), WinPhonePackageVersion.parse('0.1.0.0'));
      expect(a.compareTo(a), 0);
    });
  });
}
