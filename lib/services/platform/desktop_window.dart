// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/legacy.dart';

import '../../utils/platform_info.dart';

/// Where the window was and how big, so the next launch opens it there.
/// Device state - a backup restored onto another machine with another screen
/// has no use for it - so it is kept in its own keys, outside every
/// `Setting` that goes into a backup.
const kWindowBoundsPrefsKey = 'desktop_window_bounds';
const kWindowMaximizedPrefsKey = 'desktop_window_maximized';

/// Smallest window the layout is drawn for: the sidebar collapsed, a session
/// of a usable 80 columns beside it, and the title bar's controls.
const kMinimumWindowSize = Size(760, 520);
const kDefaultWindowSize = Size(1280, 820);

/// The desktop window: the system's title bar traded for the app's own,
/// a minimum size, and the size and position it had last time.
class DesktopWindow with WindowListener {
  DesktopWindow._();

  static final instance = DesktopWindow._();

  /// Maximized or not, for the title bar's maximize button and the resize
  /// edges, which a maximized window has none of.
  final maximized = ValueNotifier<bool>(false);

  /// Whether the window has the focus - the title bar dims when it does not,
  /// as the system's own did.
  final focused = ValueNotifier<bool>(true);

  Timer? _saveTimer;
  bool _ready = false;

  /// Hides the system's title bar for the app's own. The traffic lights stay
  /// on a Mac, drawn by the system over the space the title bar leaves for
  /// them.
  ///
  /// The close button is taken over first, before anything that waits on the
  /// window: set last, a close that came before the rest had run went
  /// straight to the system, which on a Mac quits the app with its last
  /// window instead of putting it in the menu bar.
  Future<void> init() async {
    if (!platformHas(PlatformFeature.customWindowChrome)) return;
    await windowManager.ensureInitialized();
    await windowManager.setPreventClose(true);
    final prefs = await SharedPreferences.getInstance();
    final saved = _decode(prefs.getString(kWindowBoundsPrefsKey));
    final bounds = saved == null
        ? null
        : restorableWindowBounds(saved, await _displayAreas());
    final wasMaximized = prefs.getBool(kWindowMaximizedPrefsKey) ?? false;

    final options = WindowOptions(
      title: 'Termphin',
      size: bounds?.size ?? saved?.size ?? kDefaultWindowSize,
      minimumSize: kMinimumWindowSize,
      center: bounds == null,
      titleBarStyle: TitleBarStyle.hidden,
      windowButtonVisibility: isMacOSPlatform,
    );
    await windowManager.waitUntilReadyToShow(options, () async {
      if (bounds != null) await windowManager.setPosition(bounds.topLeft);
      if (wasMaximized) await windowManager.maximize();
      await windowManager.show();
      await windowManager.focus();
      maximized.value = await windowManager.isMaximized();
      _ready = true;
    });
    windowManager.addListener(this);
  }

  /// The usable area of every connected display, in the window's own
  /// coordinates. None when the system will not say, which leaves the
  /// saved bounds alone.
  static Future<List<Rect>> _displayAreas() async {
    try {
      final displays = DisplayManager.instance.getAll();
      final areas = [for (final display in displays) display.workArea.toRect()];
      for (final display in displays) {
        display.dispose();
      }
      return areas;
    } catch (_) {
      return const [];
    }
  }

  /// What closing the window does, set by whoever owns the tray. Unset, it
  /// quits.
  Future<void> Function()? onCloseRequested;

  /// Brings the window back from the tray, from behind other windows, or
  /// from being minimized.
  Future<void> show() async {
    if (await windowManager.isMinimized()) await windowManager.restore();
    await windowManager.show();
    await windowManager.focus();
  }

  Future<void> hide() => windowManager.hide();

  Future<bool> get isVisible => windowManager.isVisible();

  /// Ends the process, past the close the window would otherwise intercept.
  Future<void> quit() async {
    _saveTimer?.cancel();
    await _save();
    await windowManager.setPreventClose(false);
    await windowManager.destroy();
  }

  Future<void> setTitle(String title) async {
    if (!_ready) return;
    await windowManager.setTitle(title);
  }

  Future<void> minimize() => windowManager.minimize();

  Future<void> toggleMaximize() async {
    if (await windowManager.isMaximized()) {
      await windowManager.unmaximize();
    } else {
      await windowManager.maximize();
    }
  }

  Future<void> close() => windowManager.close();

  @override
  void onWindowMaximize() {
    maximized.value = true;
    _scheduleSave();
  }

  @override
  void onWindowUnmaximize() {
    maximized.value = false;
    _scheduleSave();
  }

  @override
  void onWindowResized() => _scheduleSave();

  @override
  void onWindowMoved() => _scheduleSave();

  @override
  void onWindowClose() {
    final handler = onCloseRequested;
    unawaited(handler == null ? quit() : handler());
  }

  @override
  void onWindowFocus() => focused.value = true;

  @override
  void onWindowBlur() => focused.value = false;

  /// A drag reports every pixel; only where it ends is worth writing.
  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 400), _save);
  }

  /// Stores whether the window is maximized, and its bounds only when it is
  /// not: a maximized window's bounds are the screen's, and the ones worth
  /// keeping are those it will go back to.
  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    final isMaximized = await windowManager.isMaximized();
    await prefs.setBool(kWindowMaximizedPrefsKey, isMaximized);
    if (isMaximized) return;
    final bounds = await windowManager.getBounds();
    await prefs.setString(kWindowBoundsPrefsKey, _encode(bounds));
  }

  static String _encode(Rect r) =>
      [r.left, r.top, r.width, r.height].map((v) => v.round()).join(',');

  static Rect? _decode(String? value) {
    if (value == null) return null;
    final parts = value.split(',').map(double.tryParse).toList();
    if (parts.length != 4 || parts.any((p) => p == null)) return null;
    final rect = Rect.fromLTWH(parts[0]!, parts[1]!, parts[2]!, parts[3]!);
    if (rect.width < kMinimumWindowSize.width ||
        rect.height < kMinimumWindowSize.height) {
      return null;
    }
    return rect;
  }
}

/// How much of a window's top edge - the title bar it is dragged by - has to
/// be on a display for the window to count as reachable there.
const double _gripHeight = 40;
const double _minGripWidth = 100;

/// Where a window saved at [saved] goes back to among the [displays]
/// connected now: there when enough of its title bar is on one of them, cut
/// down to that display's size if it has outgrown it; null when none shows
/// it, and the window is centred instead.
///
/// A window saved on a monitor that has since been unplugged otherwise came
/// back where that monitor was - off every screen, with nothing to grab. No
/// displays reported means nothing to judge by, and [saved] stands.
Rect? restorableWindowBounds(Rect saved, List<Rect> displays) {
  if (displays.isEmpty) return saved;
  final grip = Rect.fromLTWH(saved.left, saved.top, saved.width, _gripHeight);
  for (final display in displays) {
    final visible = grip.intersect(display);
    if (visible.width >= _minGripWidth && visible.height >= _gripHeight / 2) {
      return Rect.fromLTWH(
        saved.left,
        saved.top,
        math.min(saved.width, display.width),
        math.min(saved.height, display.height),
      );
    }
  }
  return null;
}
