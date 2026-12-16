/// Installs, updates and finds app packages on Windows 10 Mobile, through
/// the flutter-winphone runner's `lumia/install` channel.
///
/// [WinPhoneInstaller.install], [WinPhoneInstaller.selfUpdate],
/// [WinPhoneInstaller.find] and [WinPhoneInstaller.listSideloaded] need the
/// restricted `packageManagement` capability, which an app asks for in its
/// `pubspec.yaml`:
///
/// ```yaml
/// flutter_winphone:
///   capabilities: [packageManagement]
/// ```
///
/// Without it they throw a [WinPhoneInstallException] with the code
/// [WinPhoneInstallException.noCapability]. The other methods work in every
/// app.
library;

import 'dart:async';

import 'package:flutter/services.dart';

/// How an install ended.
enum WinPhoneInstallStatus {
  /// The package is installed or updated.
  installed,

  /// The phone refused the package; see [WinPhoneInstallResult.errorCode].
  failed,

  /// No result came within the timeout, and the install was asked to stop.
  /// On Windows 10 Mobile 10586 a downgrade ends this way, since it neither
  /// fails nor finishes.
  timeout,
}

/// The answer to [WinPhoneInstaller.install] and
/// [WinPhoneInstaller.selfUpdate].
class WinPhoneInstallResult {
  /// Creates a result.
  const WinPhoneInstallResult({required this.status, this.errorCode, this.extendedErrorCode, this.errorText});

  /// Reads the runner's reply.
  factory WinPhoneInstallResult.fromJson(Map<Object?, Object?> json) {
    final String status = json['status']! as String;
    return WinPhoneInstallResult(
      status: WinPhoneInstallStatus.values.firstWhere(
        (WinPhoneInstallStatus s) => s.name == status,
        orElse: () => WinPhoneInstallStatus.failed,
      ),
      errorCode: json['errorCode'] as String?,
      extendedErrorCode: json['extendedErrorCode'] as String?,
      errorText: json['errorText'] as String?,
    );
  }

  /// How the install ended.
  final WinPhoneInstallStatus status;

  /// The operation's HRESULT as hex, such as `0x80073CFB`, or null.
  final String? errorCode;

  /// The deployment's extended HRESULT as hex, or null.
  final String? extendedErrorCode;

  /// The phone's explanation, or null.
  final String? errorText;

  /// Whether the package is installed.
  bool get isInstalled => status == WinPhoneInstallStatus.installed;

  @override
  String toString() =>
      'WinPhoneInstallResult(${status.name}, errorCode: $errorCode, extendedErrorCode: $extendedErrorCode, '
      'errorText: $errorText)';
}

/// A package version: four numbers, each 0 to 65535.
class WinPhonePackageVersion implements Comparable<WinPhonePackageVersion> {
  /// Creates a version.
  const WinPhonePackageVersion(this.major, this.minor, this.build, this.revision);

  /// Parses `a.b.c.d`. Throws a [FormatException] for anything else.
  factory WinPhonePackageVersion.parse(String text) {
    final List<String> parts = text.split('.');
    final List<int?> numbers = parts.map(int.tryParse).toList();
    if (parts.length != 4 || numbers.any((int? n) => n == null || n < 0 || n > 65535)) {
      throw FormatException('Not a package version (a.b.c.d)', text);
    }
    return WinPhonePackageVersion(numbers[0]!, numbers[1]!, numbers[2]!, numbers[3]!);
  }

  /// The first number. flutter-winphone builds put the pubspec's major here.
  final int major;

  /// The second number, the pubspec's minor.
  final int minor;

  /// The third number, the pubspec's patch.
  final int build;

  /// The fourth number, 0 in flutter-winphone release builds.
  final int revision;

  @override
  int compareTo(WinPhonePackageVersion other) {
    for (final (int a, int b) in <(int, int)>[
      (major, other.major),
      (minor, other.minor),
      (build, other.build),
      (revision, other.revision),
    ]) {
      if (a != b) {
        return a.compareTo(b);
      }
    }
    return 0;
  }

  /// Whether this version is older than [other].
  bool operator <(WinPhonePackageVersion other) => compareTo(other) < 0;

  /// Whether this version is newer than [other].
  bool operator >(WinPhonePackageVersion other) => compareTo(other) > 0;

  @override
  bool operator ==(Object other) => other is WinPhonePackageVersion && compareTo(other) == 0;

  @override
  int get hashCode => Object.hash(major, minor, build, revision);

  @override
  String toString() => '$major.$minor.$build.$revision';
}

/// A package installed on the phone.
class WinPhonePackage {
  /// Creates a package description.
  const WinPhonePackage({
    required this.name,
    required this.fullName,
    required this.version,
    required this.publisher,
    this.installedLocation,
    this.origin,
  });

  /// Reads one entry of the runner's reply.
  factory WinPhonePackage.fromJson(Map<Object?, Object?> json) {
    return WinPhonePackage(
      name: json['name']! as String,
      fullName: json['fullName']! as String,
      version: WinPhonePackageVersion.parse(json['version']! as String),
      publisher: json['publisher']! as String,
      installedLocation: json['installedLocation'] as String?,
      origin: (json['origin'] as num?)?.toInt(),
    );
  }

  /// The identity name, such as `FlutterLumia.my-app`.
  final String name;

  /// The full name: name, version, architecture and publisher hash.
  final String fullName;

  /// The installed version.
  final WinPhonePackageVersion version;

  /// The publisher, the signing certificate's subject.
  final String publisher;

  /// The install folder, or null while the package is being installed or
  /// removed.
  final String? installedLocation;

  /// The package's origin as Device Portal shows it (4 and 5 are
  /// sideloaded). Only [WinPhoneInstaller.listSideloaded] fills it in.
  final int? origin;

  @override
  String toString() => 'WinPhonePackage($name $version)';
}

/// The sideloaded apps on the phone, which count toward its limit of 20.
class WinPhoneSideloaded {
  /// Creates the answer.
  const WinPhoneSideloaded({required this.count, required this.packages, this.reason});

  /// Reads the runner's reply.
  factory WinPhoneSideloaded.fromJson(Map<Object?, Object?> json) {
    return WinPhoneSideloaded(
      count: (json['count'] as num?)?.toInt(),
      packages: <WinPhonePackage>[
        for (final Object? item in json['packages']! as List<Object?>)
          WinPhonePackage.fromJson(item! as Map<Object?, Object?>),
      ],
      reason: json['reason'] as String?,
    );
  }

  /// How many apps are sideloaded, or null when the phone did not say.
  final int? count;

  /// The sideloaded apps; empty when [count] is null.
  final List<WinPhonePackage> packages;

  /// Why [count] is null.
  final String? reason;
}

/// Whether an install is waiting its turn or running.
enum WinPhoneInstallProgressState {
  /// Waiting behind another deployment.
  queued,

  /// Running.
  processing,
}

/// One progress event of an install.
class WinPhoneInstallProgress {
  /// Creates an event.
  const WinPhoneInstallProgress({required this.path, required this.percent, required this.state});

  /// Reads one event from the runner.
  factory WinPhoneInstallProgress.fromJson(Map<Object?, Object?> json) {
    return WinPhoneInstallProgress(
      path: json['path']! as String,
      percent: (json['percent']! as num).toInt(),
      state: json['state'] == 'queued' ? WinPhoneInstallProgressState.queued : WinPhoneInstallProgressState.processing,
    );
  }

  /// The package file being installed, as passed to the install call.
  final String path;

  /// 0 to 100.
  final int percent;

  /// Queued or processing.
  final WinPhoneInstallProgressState state;

  @override
  String toString() => 'WinPhoneInstallProgress($path, $percent%, ${state.name})';
}

/// An error from the runner, or no runner at all.
class WinPhoneInstallException implements Exception {
  /// Creates an exception.
  const WinPhoneInstallException(this.code, [this.message]);

  /// The app's manifest lacks `packageManagement`.
  static const String noCapability = 'NO_CAPABILITY';

  /// A path is not inside the app's local or temporary folder, or not a
  /// package file where one is needed.
  static const String badPath = 'BAD_PATH';

  /// An argument is missing or malformed.
  static const String badArgs = 'BAD_ARGS';

  /// The phone refused a call; the message has the HRESULT.
  static const String failed = 'FAILED';

  /// No runner answers the channel: not on the phone, or a runner older than
  /// flutter-winphone 0.2.
  static const String unavailable = 'UNAVAILABLE';

  /// One of the codes above.
  final String code;

  /// What went wrong, in words.
  final String? message;

  @override
  String toString() => 'WinPhoneInstallException($code${message == null ? '' : ', $message'})';
}

/// The calls of the runner's `lumia/install` channel.
///
/// Paths must name files inside the app's local or temporary folder, the
/// folders `path_provider` returns on the phone.
class WinPhoneInstaller {
  /// Creates an installer on the runner's channels, or on others in tests.
  const WinPhoneInstaller({MethodChannel? channel, EventChannel? progressChannel})
    : _channel = channel ?? defaultChannel,
      _progressChannel = progressChannel ?? defaultProgressChannel;

  /// The runner's method channel.
  static const MethodChannel defaultChannel = MethodChannel('lumia/install', JSONMethodCodec());

  /// The runner's progress events.
  static const EventChannel defaultProgressChannel = EventChannel('lumia/install/progress', JSONMethodCodec());

  final MethodChannel _channel;
  final EventChannel _progressChannel;

  /// How long [install] and [selfUpdate] wait unless told otherwise.
  static const Duration defaultTimeout = Duration(minutes: 5);

  Future<T?> _call<T>(String method, [Object? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on MissingPluginException {
      throw const WinPhoneInstallException(
        WinPhoneInstallException.unavailable,
        'No runner answers lumia/install: not on the phone, or a runner without the channel.',
      );
    } on PlatformException catch (e) {
      throw WinPhoneInstallException(e.code, e.message);
    }
  }

  Future<WinPhoneInstallResult> _install(String method, String path, Duration timeout) async {
    final Map<Object?, Object?>? reply = await _call<Map<Object?, Object?>>(method, <String, Object>{
      'path': path,
      'timeoutSeconds': timeout.inSeconds < 1 ? 1 : timeout.inSeconds,
    });
    return WinPhoneInstallResult.fromJson(reply!);
  }

  /// Installs or updates the package at [path] (an `.appx` or `.appxbundle`)
  /// with no prompt, and waits at most [timeout] for the phone to finish.
  ///
  /// The package must be signed by a certificate the phone trusts. A version
  /// older than the installed one fails with `0x80073D06`; the same version
  /// installs again. The path must lie in the app's local or temporary
  /// folder. On a timeout the install is canceled. With the screen off the app
  /// is frozen and hears nothing, though the phone may finish the install;
  /// check with [find] afterwards.
  Future<WinPhoneInstallResult> install(String path, {Duration timeout = defaultTimeout}) =>
      _install('install', path, timeout);

  /// Installs a newer version of this app itself. The phone closes the app to
  /// replace it and does not start it again, so after a successful update
  /// this future never completes. The app's local data stays. On the next
  /// start, [find] tells which version is installed.
  Future<WinPhoneInstallResult> selfUpdate(String path, {Duration timeout = defaultTimeout}) =>
      _install('selfUpdate', path, timeout);

  /// The installed packages with these identity names; names the phone does
  /// not have are left out.
  Future<List<WinPhonePackage>> find(Iterable<String> names) async {
    final List<Object?>? reply = await _call<List<Object?>>('find', <String, Object>{'names': names.toList()});
    return <WinPhonePackage>[
      for (final Object? item in reply ?? const <Object?>[]) WinPhonePackage.fromJson(item! as Map<Object?, Object?>),
    ];
  }

  /// The sideloaded apps, which count toward the phone's limit of 20.
  Future<WinPhoneSideloaded> listSideloaded() async {
    final Map<Object?, Object?>? reply = await _call<Map<Object?, Object?>>('listSideloaded');
    return WinPhoneSideloaded.fromJson(reply!);
  }

  /// Opens the file at [path], which must lie in the app's local or temporary
  /// folder, with the phone's default app for its type. Completes with
  /// whether it opened.
  Future<bool> launchFile(String path) async =>
      await _call<bool>('launchFile', <String, Object>{'path': path}) ?? false;

  /// Copies the file at [path] into a folder named for this app under the
  /// phone's Downloads, as [fileName] (or a numbered variant when that name
  /// is taken), where File Explorer shows it. Completes with the saved file's
  /// path.
  Future<String> toDownloads(String path, String fileName) async {
    final Map<Object?, Object?>? reply = await _call<Map<Object?, Object?>>('toDownloads', <String, Object>{
      'path': path,
      'fileName': fileName,
    });
    return reply!['savedPath']! as String;
  }

  /// Opens the phone's File Explorer at the folder [toDownloads] saves to.
  /// Before anything was saved it opens File Explorer's start page, which
  /// needs `packageManagement`. Completes with whether it opened.
  Future<bool> openFiles() async => await _call<bool>('openFiles') ?? false;

  /// Progress of every running install, while listened to.
  Stream<WinPhoneInstallProgress> get progress => _progressChannel.receiveBroadcastStream().map(
    (Object? event) => WinPhoneInstallProgress.fromJson(event! as Map<Object?, Object?>),
  );
}
