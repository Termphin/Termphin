import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The two platforms the app ships on, read off [defaultTargetPlatform] so a
/// test can override them. Named getters rather than a comparison spelled out
/// at every call site: most of what branches on the platform is a system-owned
/// feature one of them does not have, and those reads outnumber the places
/// that care which platform it actually is.
///
/// Screens and widgets do not read these. They ask [platformHas] whether the
/// system can do something, or [isDesktopPlatform] whether the user is on a
/// mouse and a keyboard - `test/architecture/platform_branching_test.dart`
/// keeps the rest of `lib/` from spelling the platform out.
bool get isAndroidPlatform =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

bool get isIOSPlatform =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

bool get isMacOSPlatform =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;

bool get isWindowsPlatform =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

bool get isLinuxPlatform =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.linux;

/// True on a windowed desktop OS (Linux/macOS/Windows): a resizable window
/// driven by a mouse and a physical keyboard rather than a single full-screen
/// touch surface. That, not the window's shape, is what decides dialogs over
/// bottom sheets, pages opened beside the sidebar instead of over it, keyboard
/// shortcuts and right-click menus, and no on-screen key toolbar.
bool get isDesktopPlatform =>
    isLinuxPlatform || isMacOSPlatform || isWindowsPlatform;

/// Short name of the current [defaultTargetPlatform], for diagnostics such as
/// exported error reports.
String get platformName => defaultTargetPlatform.name;

/// Something the system either can or cannot do. One table, [platformHas],
/// answers for every platform - a new platform is one pass down this list,
/// and a new feature is a compile error until every platform has an answer.
enum PlatformFeature {
  /// A service that keeps sessions alive with the app in the background.
  foregroundService,

  /// The system's per-app battery restriction, which can kill that service.
  batteryOptimization,

  /// The OS suspends the app shortly after it leaves the screen.
  backgroundSuspension,

  /// Local notifications that need the user's permission.
  notificationPermission,

  /// The system asks before the app reaches the local network.
  localNetworkPermission,

  /// Fingerprint or face unlock through `local_auth`.
  biometrics,

  /// Home-screen shortcuts on the app icon.
  quickActions,

  /// The store's in-app review prompt.
  inAppReview,

  /// `webview_flutter` has an implementation here.
  embeddedWebView,

  /// The system share sheet.
  systemShare,

  /// The user can choose the folder downloads are saved to.
  downloadFolderPicker,

  /// Photos live in a library of their own, which the file picker does not
  /// show.
  photoLibraryPicker,

  /// The system draws the pages of a PDF, and its web view does not.
  nativePdfPages,

  /// A saved file can be shown in the system's file manager.
  revealInFileManager,

  /// Vibration feedback.
  haptics,

  /// The on-screen key toolbar, the floating action dock and every setting
  /// that only matters to a thumb: they stand in for a keyboard and a pointer
  /// the desktop already has.
  touchControls,

  /// The app draws its own title bar in place of the system's.
  customWindowChrome,

  /// The menu bar along the top of the screen that the system owns.
  nativeMenuBar,

  /// The user keeps their own SSH keys in a `.ssh` folder the app can look
  /// in. A phone has no such folder to look in.
  localSshFolder,

  /// Links out to the account on the web, whose plan page sells Pro. A
  /// store's rules keep an app installed from it from pointing anywhere one
  /// could pay other than the store; a desktop app is not under a store.
  webAccountLinks,

  /// Push notifications reach this device itself. A computer has none of its
  /// own; turning notifications on there sends its servers' to the phone.
  receivesPush,

  /// The app updates itself outside any store (Sparkle on macOS; on Linux an
  /// AppImage replacing itself, or a build the install script put in place
  /// switching to a new version beside it).
  selfUpdates,

  /// Local persistent sessions backed by the bundled agent without SSH.
  /// Unavailable inside a Linux Snap sandbox, where `$SHELL` would run in the
  /// core24 container instead of the host OS.
  localSessions,
}

/// Test override for the `APPIMAGE` environment variable so widget tests can
/// exercise Linux AppImage behaviour without spawning a real AppImage.
String? debugAppImagePathOverride;

/// Path to the running AppImage bundle on Linux, or `null` when Termphin is
/// running outside an AppImage.
String? get currentAppImagePath {
  final override = debugAppImagePathOverride;
  if (override != null) return override.isEmpty ? null : override;
  if (kIsWeb) return null;
  final env = Platform.environment['APPIMAGE']?.trim();
  return env == null || env.isEmpty ? null : env;
}

/// The file the install script writes into the folder it installs Termphin
/// in, telling an installed build from a bundle run wherever it was unpacked.
const kLinuxInstallMarker = 'install.json';

/// Test override for [currentInstallRoot]: an empty string means not
/// installed.
String? debugInstallRootOverride;

/// The folder the install script put the running build in, or `null` when
/// Termphin runs as an AppImage or from a bundle unpacked by hand.
///
/// The script keeps each version in `versions/<version>` under that folder,
/// beside an `install.json` marker and a `current` link to the version in
/// use, so the running binary sits two levels below it.
String? get currentInstallRoot {
  final override = debugInstallRootOverride;
  if (override != null) return override.isEmpty ? null : override;
  if (kIsWeb || !Platform.isLinux || currentAppImagePath != null) return null;
  return installRootFor(Platform.resolvedExecutable);
}

/// The install folder [executable] belongs to, or `null` when it is not one
/// the install script laid out.
String? installRootFor(String executable) {
  final versionDir = File(executable).parent;
  final versions = versionDir.parent;
  if (versions.uri.pathSegments.where((s) => s.isNotEmpty).lastOrNull !=
      'versions') {
    return null;
  }
  final root = versions.parent.path;
  return File('$root/$kLinuxInstallMarker').existsSync() ? root : null;
}

/// Test override for the `SNAP` environment variable so widget tests can
/// exercise Linux Snap behaviour without running inside a Snap container.
bool? debugSnapPackageOverride;

/// True when Termphin is running inside a Linux Snap package.
bool get isSnapPackage {
  final override = debugSnapPackageOverride;
  if (override != null) return override;
  if (kIsWeb) return false;
  final env = Platform.environment['SNAP']?.trim();
  return env != null && env.isNotEmpty;
}

bool platformHas(PlatformFeature feature) => switch (feature) {
  PlatformFeature.foregroundService => isAndroidPlatform,
  PlatformFeature.batteryOptimization => isAndroidPlatform,
  PlatformFeature.backgroundSuspension => isIOSPlatform,
  PlatformFeature.notificationPermission => isAndroidPlatform || isIOSPlatform,
  PlatformFeature.localNetworkPermission => isAndroidPlatform || isIOSPlatform,
  PlatformFeature.biometrics =>
    isAndroidPlatform || isIOSPlatform || isMacOSPlatform || isWindowsPlatform,
  PlatformFeature.quickActions => isAndroidPlatform || isIOSPlatform,
  PlatformFeature.inAppReview => isAndroidPlatform || isIOSPlatform,
  PlatformFeature.embeddedWebView =>
    isAndroidPlatform || isIOSPlatform || isMacOSPlatform,
  PlatformFeature.systemShare =>
    isAndroidPlatform || isIOSPlatform || isMacOSPlatform,
  PlatformFeature.downloadFolderPicker =>
    isAndroidPlatform || isDesktopPlatform,
  PlatformFeature.photoLibraryPicker => isIOSPlatform,
  PlatformFeature.nativePdfPages => isAndroidPlatform,
  PlatformFeature.revealInFileManager => isDesktopPlatform,
  PlatformFeature.haptics => isAndroidPlatform || isIOSPlatform,
  PlatformFeature.touchControls => !isDesktopPlatform,
  PlatformFeature.customWindowChrome => isDesktopPlatform,
  PlatformFeature.nativeMenuBar => isMacOSPlatform,
  PlatformFeature.localSshFolder => isDesktopPlatform,
  PlatformFeature.webAccountLinks => isDesktopPlatform,
  PlatformFeature.receivesPush => isAndroidPlatform || isIOSPlatform,
  PlatformFeature.selfUpdates =>
    isMacOSPlatform ||
        (isLinuxPlatform &&
            (currentAppImagePath != null || currentInstallRoot != null)),
  PlatformFeature.localSessions =>
    isDesktopPlatform && !(isLinuxPlatform && isSnapPackage),
};

/// The narrowest window that gets the sidebar layout. Below it - a phone held
/// upright, one half of a split screen, a pop-up window - the sidebar's width
/// cannot be spared: beside it the screen would be squeezed to a sliver too
/// narrow for its own rows.
const double kWideLayoutMinWidth = 600;

/// The width from which a window has room for a full sidebar beside a
/// terminal. Under it, and with neither side short, is a [isBookLayout].
const double kRoomyLayoutMinWidth = 960;

/// True when there's enough room for the desktop sidebar layout: a desktop
/// window, or any other at least [kWideLayoutMinWidth] across. Which way up
/// the device is does not matter: an opened foldable is about as tall as it
/// is wide, and as a stretched phone it wastes what it was opened for.
bool isWideLayout(BuildContext context) {
  if (isDesktopPlatform) return true;
  return MediaQuery.sizeOf(context).width >= kWideLayoutMinWidth;
}

/// True on an opened foldable and a tablet held upright: wide enough for the
/// sidebar layout, but not for a terminal to give up a full sidebar's width.
/// A phone on its side is not one - its short side is a phone's.
bool isBookLayout(BuildContext context) {
  if (isDesktopPlatform) return false;
  final size = MediaQuery.sizeOf(context);
  return size.shortestSide >= kWideLayoutMinWidth &&
      size.width < kRoomyLayoutMinWidth;
}
