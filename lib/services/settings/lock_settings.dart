import 'setting.dart';

const kLockTimeoutPrefsKey = 'lock_timeout';
const kPasswordConfirmPrefsKey = 'password_confirm';

/// How long the app may be out of sight before the PIN is asked for again.
///
/// Not "immediately" by default: the system file and folder pickers, a share
/// sheet and the biometric prompt on some phones all take the app off screen
/// for a moment, and asking again after each of them would teach people to
/// turn the lock off.
enum LockTimeout {
  immediately(Duration.zero),
  seconds30(Duration(seconds: 30)),
  minute1(Duration(minutes: 1)),
  minutes5(Duration(minutes: 5));

  const LockTimeout(this.after);

  final Duration after;
}

final Setting<LockTimeout> lockTimeoutSetting = Setting.option(
  kLockTimeoutPrefsKey,
  fallback: LockTimeout.seconds30,
  values: LockTimeout.values,
);

/// How long one confirmation covers the saved passwords used after it, while
/// [passwordConfirmSetting] is on.
const kPasswordUnlockGrace = Duration(minutes: 5);

/// Whether a saved password asks who is at the device before it is typed or
/// shown: the device's own lock, or Termphin's PIN where the device has none
/// to ask. One answer covers the next [kPasswordUnlockGrace], so a `sudo`
/// after every other command does not ask each time. On by default; off, the
/// passwords are as open as the unlocked app.
final Setting<bool> passwordConfirmSetting = Setting.boolean(
  kPasswordConfirmPrefsKey,
  fallback: true,
);
