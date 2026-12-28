import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:termphin/i18n/strings.g.dart';
import 'package:termphin/theme/theme.dart';
import 'package:termphin/utils/platform_info.dart';

/// Pumps [child] in a window with the layout its platform starts with: a
/// desktop's, or a phone's held upright, just under the wide layout. [size] asks
/// for another.
Future<void> pumpTestApp(
  WidgetTester tester,
  Widget child, {
  ProviderContainer? container,
  Size? size,
}) async {
  tester.view.physicalSize = size ?? Size(isDesktopPlatform ? 800 : 590, 1000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final app = TranslationProvider(
    child: MaterialApp(
      theme: AppTheme.darkTheme,
      home: child,
      builder: (context, child) =>
          // ignore: deprecated_member_use
          MaterialUiCompatibilityBridge(child: child!),
    ),
  );
  await tester.pumpWidget(
    container == null
        ? ProviderScope(child: app)
        : UncontrolledProviderScope(container: container, child: app),
  );
}

/// Turns on reduced motion for this test, which holds endless animations -
/// the glow at the top of the what's-new popup - still, so `pumpAndSettle`
/// can settle.
void reduceMotion(WidgetTester tester) {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}
