import 'dart:async';

import 'package:flutter/services.dart';

import '../../utils/platform_info.dart';
import 'lock_service.dart';

const _channel = MethodChannel('dev.termphin.termphin/system');

/// Keeps the terminal out of Android's recent apps while Termphin has a PIN:
/// the picture there shows the app's last screen to anyone, lock or no lock.
/// Android 13 and later; the older ones could only do it by refusing
/// screenshots as well.
void startRecentsCover() {
  if (!isAndroidPlatform) return;
  LockService.instance.addListener(_apply);
  unawaited(_apply());
}

Future<void> _apply() async {
  final hide = await LockService.instance.isLockEnabled;
  try {
    await _channel.invokeMethod<void>('hideInRecents', hide);
  } on PlatformException catch (_) {
  } on MissingPluginException catch (_) {}
}
