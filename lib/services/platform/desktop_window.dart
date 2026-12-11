import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:nativeapi/nativeapi.dart' show Application, DisplayManager;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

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
///
/// Drives the native [Window] window_manager hands out. It is looked up once,
/// at [init], while the app has no other window: the platform's "current"
/// window is the focused one later, which a dialog of the app's own could be.
/// On Windows the lookup finds the runner's window though it is still hidden
/// until the first frame.
class DesktopWindow {
  DesktopWindow._();

  static final instance = DesktopWindow._();

  /// Maximized or not, for the title bar's maximize button and the resize
  /// edges, which a maximized window has none of.
  final maximized = ValueNotifier<bool>(false);

  /// Whether the window has the focus - the title bar dims when it does not,
  /// as the system's own did.
  final focused = ValueNotifier<bool>(true);

  /// The app's window, null before [init] and wherever the app has no
  /// window chrome of its own. The drag and resize areas address it rather
  /// than whichever window the platform calls current when they are used.
  Window? get window => _window;
  Window? _window;

  Timer? _saveTimer;
  bool _ready = false;

  /// Set by [quit], so the close request it raises is let through.
  bool _quitting = false;

  /// The platform reports leaving both minimized and maximized as one
  /// "restored" event; what the window was before tells them apart.
  bool _wasMinimized = false;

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
    final window = WindowManager.instance.getCurrent();
    if (window == null) return;
    _window = window;
    window.addListener(handleEvent);

    final prefs = await SharedPreferences.getInstance();
    final saved = _decode(prefs.getString(kWindowBoundsPrefsKey));
    final bounds = saved == null
        ? null
        : restorableWindowBounds(saved, _displayAreas());
    final wasMaximized = prefs.getBool(kWindowMaximizedPrefsKey) ?? false;

    window.titleBarStyle = TitleBarStyle.hidden;
    window.isWindowControlButtonsVisible = isMacOSPlatform;
    if (window.isFullScreen) window.isFullScreen = false;
    if (window.isMaximized) window.unmaximize();
    if (window.isMinimized) window.restore();
    window.minimumSize = kMinimumWindowSize.toNative();
    if (bounds != null) {
      window.bounds = bounds.toNative();
    } else {
      final size = initialWindowSize(
        saved?.size ?? kDefaultWindowSize,
        _primaryWorkArea(),
      );
      window.setSize(size.toNative(), false);
      window.center();
    }
    window.title = 'Termphin';
    if (wasMaximized) window.maximize();
    window.show();
    window.focus();
    maximized.value = window.isMaximized;
    _ready = true;
  }

  /// The usable area of every connected display, in the window's own
  /// coordinates. None when the system will not say, which leaves the
  /// saved bounds alone.
  static List<Rect> _displayAreas() {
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

  /// The usable area of the main display, or null when the system will not
  /// say.
  static Rect? _primaryWorkArea() {
    try {
      final display = DisplayManager.instance.getPrimary();
      if (display == null) return null;
      final area = display.workArea.toRect();
      display.dispose();
      return area;
    } catch (_) {
      return null;
    }
  }

  /// What closing the window does, set by whoever owns the tray. Unset, it
  /// quits.
  Future<void> Function()? onCloseRequested;

  /// Brings the window back from the tray, from behind other windows, or
  /// from being minimized.
  Future<void> show() async {
    final window = _window;
    if (window == null) return;
    if (window.isMinimized) window.restore();
    window.show();
    window.focus();
  }

  Future<void> hide() async => _window?.hide();

  Future<bool> get isVisible async => _window?.isVisible ?? false;

  /// Ends the process, past the close the window would otherwise intercept.
  ///
  /// On Linux and Windows closing the app's last window ends it, the runners'
  /// own way out. A Mac app outlives its window (`AppDelegate` says so, for
  /// the menu bar), so there the application is asked to terminate instead,
  /// as it is anywhere the window will not close.
  Future<void> quit() async {
    _saveTimer?.cancel();
    await _save();
    final window = _window;
    _quitting = true;
    if (isMacOSPlatform ||
        window == null ||
        !Window.isCloseSupported() ||
        !window.close()) {
      Application.instance.quit(0);
    }
  }

  Future<void> setTitle(String title) async {
    if (!_ready) return;
    _window?.title = title;
  }

  Future<void> minimize() async => _window?.minimize();

  Future<void> toggleMaximize() async {
    final window = _window;
    if (window == null) return;
    if (window.isMaximized) {
      window.unmaximize();
    } else {
      window.maximize();
    }
  }

  /// Asks the window to close, which comes back as a close request and so
  /// goes where the title bar's close button goes: [onCloseRequested].
  Future<void> close() async {
    final window = _window;
    if (window == null || !Window.isCloseSupported() || !window.close()) {
      _requestClose();
    }
  }

  /// What the window reports. Public for tests, which have no native window
  /// to raise these.
  @visibleForTesting
  void handleEvent(WindowEvent event) {
    switch (event) {
      case WindowCloseRequestedEvent(:final request):
        if (_quitting) return;
        request.cancel();
        _requestClose();
      case WindowMaximizedEvent():
        _wasMinimized = false;
        maximized.value = true;
        _scheduleSave();
      case WindowMinimizedEvent():
        _wasMinimized = true;
      case WindowRestoredEvent():
        final fromMinimized = _wasMinimized;
        _wasMinimized = false;
        if (fromMinimized) {
          maximized.value = _window?.isMaximized ?? maximized.value;
        } else {
          maximized.value = false;
        }
        _scheduleSave();
      case WindowResizedEvent() || WindowMovedEvent():
        _scheduleSave();
      case WindowFocusedEvent():
        focused.value = true;
      case WindowBlurredEvent():
        focused.value = false;
      default:
        break;
    }
  }

  void _requestClose() {
    final handler = onCloseRequested;
    unawaited(handler == null ? quit() : handler());
  }

  /// A drag reports every pixel; only where it ends is worth writing.
  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 400), _save);
  }

  /// Stores whether the window is maximized, and its bounds only when it is
  /// not: a maximized window's bounds are the screen's, and the ones worth
  /// keeping are those it will go back to.
  Future<void> _save() async {
    final window = _window;
    if (window == null) return;
    final prefs = await SharedPreferences.getInstance();
    final isMaximized = window.isMaximized;
    await prefs.setBool(kWindowMaximizedPrefsKey, isMaximized);
    if (isMaximized) return;
    await prefs.setString(
      kWindowBoundsPrefsKey,
      _encode(window.bounds.toRect()),
    );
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

/// Room left around a window opened at its default size, so its edges and
/// title bar stay clear of the screen's.
const double _screenMargin = 24;

/// The size a window centred on [workArea] opens at: [preferred], cut down to
/// fit inside it with a margin, but never below [kMinimumWindowSize].
///
/// The default 1280x820 is taller than the usable height of a 1366x768
/// laptop, so centring it put the title bar above the top of the screen,
/// with nothing left to drag the window by. No work area reported leaves
/// [preferred] alone.
Size initialWindowSize(Size preferred, Rect? workArea) {
  if (workArea == null) return preferred;
  double fit(double want, double room, double least) =>
      math.max(least, math.min(want, room - 2 * _screenMargin));
  return Size(
    fit(preferred.width, workArea.width, kMinimumWindowSize.width),
    fit(preferred.height, workArea.height, kMinimumWindowSize.height),
  );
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
