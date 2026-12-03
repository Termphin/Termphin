import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// The build-time values that point the app at its Firebase project, each
/// one a `--dart-define` unless a test passes its own.
@immutable
class FirebaseDefines {
  const FirebaseDefines({
    this.projectId = const String.fromEnvironment('FIREBASE_PROJECT_ID'),
    this.senderId = const String.fromEnvironment('FIREBASE_SENDER_ID'),
    this.storageBucket = const String.fromEnvironment(
      'FIREBASE_STORAGE_BUCKET',
    ),
    this.androidApiKey = const String.fromEnvironment(
      'FIREBASE_ANDROID_API_KEY',
    ),
    this.androidAppId = const String.fromEnvironment('FIREBASE_ANDROID_APP_ID'),
    this.androidDebugAppId = const String.fromEnvironment(
      'FIREBASE_ANDROID_DEBUG_APP_ID',
    ),
    this.iosApiKey = const String.fromEnvironment('FIREBASE_IOS_API_KEY'),
    this.iosAppId = const String.fromEnvironment('FIREBASE_IOS_APP_ID'),
    this.iosBundleId = const String.fromEnvironment('FIREBASE_IOS_BUNDLE_ID'),
    this.iosClientId = const String.fromEnvironment('FIREBASE_IOS_CLIENT_ID'),
  });

  final String projectId;
  final String senderId;
  final String storageBucket;
  final String androidApiKey;
  final String androidAppId;
  final String androidDebugAppId;
  final String iosApiKey;
  final String iosAppId;
  final String iosBundleId;

  /// The iOS OAuth client. Firebase Auth returns from a browser sign-in
  /// (GitHub) through its reversed form, the URL scheme `Info.plist`
  /// registers; without it Auth falls back to a scheme built from the app
  /// id, which is not registered, and the SDK stops the app.
  final String iosClientId;
}

/// Where the app's Firebase project is, read at build time.
///
/// The values come in as `--dart-define`s (`--dart-define-from-file` with the
/// project's `firebase.json`, which `scripts/build_release.sh` passes when it
/// finds one) rather than written here, so a build from source - a fork, a
/// contributor's debug run - talks to no Firebase project at all. Without
/// them [options] is null and the app runs without Firebase: no crash
/// reports, no analytics, no account, no push.
class FirebaseConfig {
  const FirebaseConfig._();

  /// The project's own domain for the pages a browser sign-in passes
  /// through, `auth.termphin.dev` rather than `<project>.firebaseapp.com`.
  /// Empty keeps Firebase's default, as a fork's project would need.
  static const authDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');

  /// Stands in for the build-time values in tests.
  @visibleForTesting
  static FirebaseOptions? Function()? optionsOverride;

  /// The options for this platform and build, or null where there are none:
  /// no config was built in, or the platform has no app in the project
  /// (Firebase has no Linux or Windows SDK). A debug build on Android is an
  /// app of its own, `dev.termphin.termphin.debug`.
  static FirebaseOptions? get options {
    final override = optionsOverride;
    if (override != null) return override();
    return optionsFor(defaultTargetPlatform, debug: kDebugMode);
  }

  @visibleForTesting
  static FirebaseOptions? optionsFor(
    TargetPlatform platform, {
    required bool debug,
    FirebaseDefines defines = const FirebaseDefines(),
  }) {
    final d = defines;
    if (kIsWeb || d.projectId.isEmpty || d.senderId.isEmpty) return null;
    return switch (platform) {
      TargetPlatform.android when d.androidApiKey.isNotEmpty => FirebaseOptions(
        apiKey: d.androidApiKey,
        appId: debug && d.androidDebugAppId.isNotEmpty
            ? d.androidDebugAppId
            : d.androidAppId,
        messagingSenderId: d.senderId,
        projectId: d.projectId,
        storageBucket: d.storageBucket,
      ),
      TargetPlatform.iOS when d.iosApiKey.isNotEmpty => FirebaseOptions(
        apiKey: d.iosApiKey,
        appId: d.iosAppId,
        messagingSenderId: d.senderId,
        projectId: d.projectId,
        storageBucket: d.storageBucket,
        iosBundleId: d.iosBundleId,
        iosClientId: d.iosClientId.isEmpty ? null : d.iosClientId,
      ),
      _ => null,
    };
  }
}
