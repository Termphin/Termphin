import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:pinenacl/ed25519.dart' as nacl;

import 'appcast_fetcher.dart';
import 'appcast_parser.dart';

export 'appcast_fetcher.dart'
    show
        LinuxUpdateCancelToken,
        LinuxUpdateCancelledException,
        LinuxUpdateException;

/// Ed25519 public key matching `SUPublicEDKey` in `macos/Runner/Info.plist`,
/// used to verify signed Linux releases (AppImage and `.tar.gz`) before
/// putting them in place.
const kTermphinUpdatePublicKeyBase64 =
    'TN6z5N9lFs3hMVH5g1pXsjz+mV+13+bsv4hMnfovQvs=';

/// Where Linux AppImage builds look for new releases. Overridden at build time
/// via `--dart-define=LINUX_APPCAST_URL=...` when testing updates.
const kLinuxAppcastUrl = String.fromEnvironment(
  'LINUX_APPCAST_URL',
  defaultValue:
      'https://github.com/Termphin/Termphin/releases/latest/download/appcast-linux.xml',
);

/// Where builds the install script put in place look for new releases: the
/// same releases packed as `.tar.gz`. Overridden at build time via
/// `--dart-define=LINUX_TARBALL_APPCAST_URL=...` when testing updates.
const kLinuxTarballAppcastUrl = String.fromEnvironment(
  'LINUX_TARBALL_APPCAST_URL',
  defaultValue:
      'https://github.com/Termphin/Termphin/releases/latest/download/appcast-linux-tar.xml',
);

/// What a version folder may be called: a release's version and build, so a
/// feed naming one `../..` cannot reach outside the install folder.
final _versionName = RegExp(r'^[0-9A-Za-z][0-9A-Za-z.+_-]*$');

/// Current phase of a Linux update.
enum LinuxUpdateStage { downloading, verifying }

/// Progress snapshot emitted while downloading and verifying an update.
class LinuxUpdateProgress {
  const LinuxUpdateProgress({
    required this.stage,
    required this.received,
    this.total,
  });

  final LinuxUpdateStage stage;
  final int received;
  final int? total;

  /// Download progress in `0.0..1.0`, or `null` when the total size is unknown.
  double? get fraction {
    if (stage == LinuxUpdateStage.verifying) return 1.0;
    final t = total;
    if (t == null || t <= 0) return null;
    return (received / t).clamp(0.0, 1.0);
  }
}

/// Checks a Sparkle-signed appcast, verifies the download with Ed25519,
/// puts the new version in place and relaunches it.
///
/// An AppImage ([appImagePath]) is replaced file for file. A build the install
/// script put in [installRoot] gets the release's `.tar.gz` unpacked into a
/// version folder beside the running one, and the `current` link switched to
/// it in one rename - the running version is never touched, and the one
/// before it is kept, so a failed or interrupted update leaves a working app.
class LinuxSelfUpdater {
  LinuxSelfUpdater({
    this.appImagePath,
    this.installRoot,
    Uri? feedUri,
    String? publicKeyBase64,
    Future<({String version, String buildNumber})> Function()? readPackageInfo,
    HttpClient Function()? httpClientFactory,
    Future<void> Function(String path)? makeExecutable,
    Future<void> Function(String path)? relaunch,
  }) : assert(
         (appImagePath == null) != (installRoot == null),
         'Exactly one of appImagePath and installRoot',
       ),
       feedUri =
           feedUri ??
           Uri.parse(
             installRoot == null ? kLinuxAppcastUrl : kLinuxTarballAppcastUrl,
           ),
       _publicKeyBytes = Uint8List.fromList(
         base64Decode(publicKeyBase64 ?? kTermphinUpdatePublicKeyBase64),
       ),
       _readPackageInfo = readPackageInfo,
       _httpClientFactory = httpClientFactory,
       _makeExecutable = makeExecutable ?? _defaultMakeExecutable,
       _relaunch = relaunch ?? _defaultRelaunch;

  /// The running AppImage, replaced in place.
  final String? appImagePath;

  /// The folder the install script put Termphin in.
  final String? installRoot;

  final Uri feedUri;
  final Uint8List _publicKeyBytes;
  final Future<({String version, String buildNumber})> Function()?
  _readPackageInfo;
  final HttpClient Function()? _httpClientFactory;
  final Future<void> Function(String path) _makeExecutable;
  final Future<void> Function(String path) _relaunch;

  /// Only `https://` is trusted in production; loopback `http://` stays open
  /// for local test servers.
  @visibleForTesting
  static bool isAllowedUri(Uri uri) => isAllowedUpdateUri(uri);

  /// Fetches the feed and returns the newer release if one exists.
  Future<AppcastEntry?> checkForUpdate() => fetchNewerAppcastEntry(
    feedUri: feedUri,
    os: 'linux',
    readPackageInfo: _readPackageInfo,
    httpClientFactory: _httpClientFactory,
  );

  /// Downloads [entry], verifies its byte length and Ed25519 signature, and
  /// puts it in place. Leaves the running version untouched if any check
  /// fails or [cancelToken] cancels.
  Future<void> downloadAndInstall(
    AppcastEntry entry, {
    void Function(LinuxUpdateProgress progress)? onProgress,
    LinuxUpdateCancelToken? cancelToken,
  }) async {
    final sigBytes = _decodeSignature(entry.edSignature);
    final root = installRoot;
    final name = '${entry.version}+${entry.buildNumber}';
    if (root != null && !_versionName.hasMatch(name)) {
      throw LinuxUpdateException('Unusable version name: $name');
    }
    final parent = Directory(root ?? File(appImagePath!).parent.path);
    if (!parent.existsSync()) {
      throw LinuxUpdateException(
        'Target directory does not exist: ${parent.path}',
      );
    }

    onProgress?.call(
      LinuxUpdateProgress(
        stage: LinuxUpdateStage.downloading,
        received: 0,
        total: entry.length,
      ),
    );
    final bytes = await downloadAppcastBytes(
      entry.downloadUrl,
      expectedTotal: entry.length,
      cancelToken: cancelToken,
      httpClientFactory: _httpClientFactory,
      onProgress: (received, total) => onProgress?.call(
        LinuxUpdateProgress(
          stage: LinuxUpdateStage.downloading,
          received: received,
          total: total,
        ),
      ),
    );
    if (cancelToken?.isCancelled ?? false) {
      throw const LinuxUpdateCancelledException();
    }
    if (entry.length != null && bytes.length != entry.length) {
      throw LinuxUpdateException(
        'Downloaded size ${bytes.length} did not match appcast ${entry.length}',
      );
    }

    onProgress?.call(
      LinuxUpdateProgress(
        stage: LinuxUpdateStage.verifying,
        received: bytes.length,
        total: bytes.length,
      ),
    );
    _verifySignature(bytes, sigBytes);
    if (root != null) {
      await installLinuxRelease(bytes, root: root, name: name);
    } else {
      await _replaceAppImage(bytes, appImagePath!);
    }
  }

  Future<void> _replaceAppImage(Uint8List bytes, String path) async {
    final target = File(path);
    final fileName = target.uri.pathSegments.lastWhere(
      (s) => s.isNotEmpty,
      orElse: () => 'Termphin.AppImage',
    );
    final tempFile = File(
      '${target.parent.path}${Platform.pathSeparator}.$fileName.update.$pid',
    );
    try {
      await tempFile.writeAsBytes(bytes, flush: true);
      await _makeExecutable(tempFile.path);
      tempFile.renameSync(target.path);
    } finally {
      if (tempFile.existsSync()) {
        try {
          tempFile.deleteSync();
        } catch (_) {}
      }
    }
  }

  /// Launches the new version and exits the current process.
  Future<void> restartApp() => _relaunch(
    installRoot == null ? appImagePath! : '$installRoot/current/termphin',
  );

  Uint8List _decodeSignature(String encoded) {
    try {
      final raw = Uint8List.fromList(base64Decode(encoded.trim()));
      if (raw.length != nacl.Signature.signatureLength) {
        throw const LinuxUpdateException('Invalid Ed25519 signature length');
      }
      return raw;
    } on FormatException {
      throw const LinuxUpdateException('Malformed Ed25519 signature');
    }
  }

  void _verifySignature(Uint8List payload, Uint8List signature) {
    try {
      final key = nacl.VerifyKey(_publicKeyBytes);
      final ok = key.verify(
        signature: nacl.Signature(signature),
        message: payload,
      );
      if (!ok) {
        throw const LinuxUpdateException(
          'Ed25519 signature verification failed',
        );
      }
    } catch (error) {
      if (error is LinuxUpdateException) rethrow;
      throw LinuxUpdateException('Ed25519 signature rejected: $error');
    }
  }

  static Future<void> _defaultMakeExecutable(String path) async {
    final result = await Process.run('chmod', ['+x', path]);
    if (result.exitCode != 0) {
      throw LinuxUpdateException('chmod +x failed: ${result.stderr}');
    }
  }

  static Future<void> _defaultRelaunch(String path) async {
    await startAfterExit(pid, path);
    exit(0);
  }
}

/// Starts [path] once process [oldPid] has exited, from a detached shell.
///
/// The Linux runner is a unique GApplication: a new instance started while the
/// old one still holds its D-Bus name hands its launch to that one and quits,
/// and the old one then exits too - an update that restarted straight away
/// left nothing running. Waiting for the old process frees the name first.
@visibleForTesting
Future<void> startAfterExit(int oldPid, String path) => Process.start(
  '/bin/sh',
  [
    '-c',
    r'while kill -0 "$1" 2>/dev/null; do sleep 0.1; done; exec "$2"',
    'termphin-relaunch',
    '$oldPid',
    path,
  ],
  mode: ProcessStartMode.detached,
);

/// Unpacks the release [archive] into `versions/[name]` under [root] and
/// points `current` at it.
///
/// The archive unpacks into a hidden folder first and is renamed into place
/// only once it holds a `termphin` binary; `current` is switched by renaming
/// a fresh link over it, which no reader can see half done. The version that
/// was current stays as the one to fall back to; any older is removed.
@visibleForTesting
Future<void> installLinuxRelease(
  Uint8List archive, {
  required String root,
  required String name,
}) async {
  final versions = Directory('$root/versions')..createSync(recursive: true);
  final staging = Directory('${versions.path}/.$name.$pid');
  final archiveFile = File('$root/.update.$pid.tar.gz');
  final current = Link('$root/current');
  final previous = current.existsSync()
      ? current.targetSync().split('/').lastWhere((s) => s.isNotEmpty)
      : null;
  try {
    if (staging.existsSync()) staging.deleteSync(recursive: true);
    staging.createSync();
    await archiveFile.writeAsBytes(archive, flush: true);
    final unpacked = await Process.run('tar', [
      '-xzf',
      archiveFile.path,
      '-C',
      staging.path,
      '--strip-components=1',
    ]);
    if (unpacked.exitCode != 0) {
      throw LinuxUpdateException('Could not unpack: ${unpacked.stderr}');
    }
    if (!File('${staging.path}/termphin').existsSync()) {
      throw const LinuxUpdateException('The archive holds no termphin binary');
    }
    final target = Directory('${versions.path}/$name');
    if (name != previous && target.existsSync()) {
      target.deleteSync(recursive: true);
    }
    if (name != previous) staging.renameSync(target.path);
    final link = Link('$root/.current.$pid');
    if (link.existsSync()) link.deleteSync();
    link.createSync('versions/$name');
    link.renameSync(current.path);
    for (final entry in versions.listSync()) {
      final folder = entry.uri.pathSegments.where((s) => s.isNotEmpty).last;
      if (folder == name || folder == previous || folder.startsWith('.')) {
        continue;
      }
      try {
        entry.deleteSync(recursive: true);
      } catch (_) {}
    }
  } finally {
    if (archiveFile.existsSync()) {
      try {
        archiveFile.deleteSync();
      } catch (_) {}
    }
    if (staging.existsSync()) {
      try {
        staging.deleteSync(recursive: true);
      } catch (_) {}
    }
  }
}
