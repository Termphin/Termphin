import 'package:flutter/services.dart';

import '../../utils/platform_info.dart';
import '../realtime/presence_device.dart';

const _channel = MethodChannel('dev.termphin.termphin/system');

/// The shortest side, in logical pixels, a tablet starts at.
const double _kTabletShortestSide = 600;

/// What kind of device this is, for the user's other devices to show.
///
/// A foldable is a phone however it is held: its screen measures as a tablet
/// opened and as a phone shut, and the answer is announced once, at start.
/// Android says whether there is a hinge, iOS whether this is an iPad.
Future<PresenceDeviceKind> readDeviceKind(double shortestSide) async {
  if (isDesktopPlatform) return PresenceDeviceKind.desktop;
  final large = shortestSide >= _kTabletShortestSide;
  final tablet = isIOSPlatform
      ? await _ask('isTablet') ?? large
      : large && !(await _ask('isFoldable') ?? false);
  return tablet ? PresenceDeviceKind.tablet : PresenceDeviceKind.phone;
}

Future<bool?> _ask(String method) async {
  try {
    return await _channel.invokeMethod<bool>(method);
  } on PlatformException {
    return null;
  } on MissingPluginException {
    return null;
  }
}
