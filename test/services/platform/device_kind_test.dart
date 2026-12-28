import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/platform/device_kind.dart';
import 'package:termphin/services/realtime/presence_device.dart';

void main() {
  const channel = MethodChannel('dev.termphin.termphin/system');
  final android = TargetPlatformVariant.only(TargetPlatform.android);
  final iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

  void answer(WidgetTester tester, bool? value) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async => value ?? (throw MissingPluginException()),
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
  }

  testWidgets('a foldable is a phone, opened or shut', (tester) async {
    answer(tester, true);
    expect(await readDeviceKind(852), PresenceDeviceKind.phone);
    expect(await readDeviceKind(443), PresenceDeviceKind.phone);
  }, variant: android);

  testWidgets('a tablet is a tablet, also where nothing answers', (
    tester,
  ) async {
    answer(tester, false);
    expect(await readDeviceKind(800), PresenceDeviceKind.tablet);
    answer(tester, null);
    expect(await readDeviceKind(800), PresenceDeviceKind.tablet);
  }, variant: android);

  testWidgets('an opened iPhone Duo is a phone and an iPad a tablet', (
    tester,
  ) async {
    answer(tester, false);
    expect(await readDeviceKind(669), PresenceDeviceKind.phone);
    answer(tester, true);
    expect(await readDeviceKind(744), PresenceDeviceKind.tablet);
  }, variant: iOS);

  testWidgets('iOS goes by the size when nothing answers', (tester) async {
    answer(tester, null);
    expect(await readDeviceKind(402), PresenceDeviceKind.phone);
    expect(await readDeviceKind(820), PresenceDeviceKind.tablet);
  }, variant: iOS);
}
