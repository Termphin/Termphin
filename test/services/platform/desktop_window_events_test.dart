import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/platform/desktop_window.dart';
import 'package:window_manager/window_manager.dart';

void main() {
  final window = DesktopWindow.instance;

  setUp(() {
    window.handleEvent(const WindowRestoredEvent(windowId: 1));
    window.handleEvent(const WindowFocusedEvent(windowId: 1));
  });

  test('a restore after maximizing is leaving the maximized state', () {
    window.handleEvent(const WindowMaximizedEvent(windowId: 1));
    expect(window.maximized.value, isTrue);

    window.handleEvent(const WindowRestoredEvent(windowId: 1));
    expect(window.maximized.value, isFalse);
  });

  test('a maximized window brought back from the taskbar stays maximized', () {
    window.handleEvent(const WindowMaximizedEvent(windowId: 1));
    window.handleEvent(const WindowMinimizedEvent(windowId: 1));
    window.handleEvent(const WindowRestoredEvent(windowId: 1));

    expect(window.maximized.value, isTrue);
  });

  test('the title bar follows the focus', () {
    window.handleEvent(const WindowBlurredEvent(windowId: 1));
    expect(window.focused.value, isFalse);

    window.handleEvent(const WindowFocusedEvent(windowId: 1));
    expect(window.focused.value, isTrue);
  });
}
