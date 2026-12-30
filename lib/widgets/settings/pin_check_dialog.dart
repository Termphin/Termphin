import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/strings.g.dart';
import '../../services/security/lock_service.dart';
import '../../theme/theme.dart';
import '../ui/pin_keys.dart';
import 'pin_setup_dialog.dart';

/// Asks whoever is at the device to show it is the owner before a saved
/// password is typed or shown: Termphin's fingerprint unlock, else its PIN.
Future<bool> confirmSavedPasswordUse(BuildContext context) {
  final t = Translations.of(context);
  return LockService.instance.confirmPasswordUse(
    t.passwords.confirmReason,
    askPin: () async =>
        context.mounted &&
        await showPinCheckDialog(context, reason: t.passwords.confirmReason),
  );
}

/// Asks for the owner before the lock itself is changed or taken away, every
/// time: whoever picked up an unlocked phone could otherwise put in a PIN of
/// their own and have the saved passwords open to it.
Future<bool> confirmLockChange(BuildContext context) {
  final reason = Translations.of(context).lock.confirmChange;
  return LockService.instance.confirmOwner(
    reason,
    askPin: () async =>
        context.mounted && await showPinCheckDialog(context, reason: reason),
  );
}

/// Shows [PinCheckDialog]; true once the right PIN is in, false when it is
/// closed without one.
Future<bool> showPinCheckDialog(
  BuildContext context, {
  required String reason,
}) async =>
    await showDialog<bool>(
      context: context,
      animationStyle: AppTheme.popUpAnimation,
      barrierDismissible: false,
      builder: (_) => PinCheckDialog(reason: reason),
    ) ??
    false;

/// The keypad dialog that checks Termphin's PIN before a saved password is
/// used. Wrong PINs count toward the same pause the lock screen keeps, so the
/// dialog is no way around it.
class PinCheckDialog extends StatefulWidget {
  const PinCheckDialog({super.key, required this.reason});

  /// What the PIN is asked for, under the title.
  final String reason;

  @override
  State<PinCheckDialog> createState() => _PinCheckDialogState();
}

class _PinCheckDialogState extends State<PinCheckDialog> {
  String _pin = '';
  int _length = kMinPinLength;
  bool _checking = false;
  String _message = '';
  Duration _lockout = Duration.zero;
  Timer? _countdown;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _countdown?.cancel();
    super.dispose();
  }

  /// The PIN's length is read before a digit is taken, and a pause from an
  /// earlier wrong PIN still applies here.
  Future<void> _load() async {
    final length = await LockService.instance.pinLength;
    final lockout = await LockService.instance.lockoutRemaining();
    if (!mounted) return;
    setState(() => _length = length);
    if (lockout > Duration.zero) _startLockout(lockout);
  }

  bool get _taking => !_checking && _lockout == Duration.zero;

  void _onDigit(String d) {
    if (!_taking || _pin.length >= _length) return;
    setState(() {
      _pin += d;
      _message = '';
    });
    if (_pin.length == _length) unawaited(_verify());
  }

  void _onDelete() {
    if (!_taking || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _verify() async {
    setState(() => _checking = true);
    final attempt = await LockService.instance.attemptPin(_pin);
    if (!mounted) return;
    if (attempt.unlocked) {
      Navigator.of(context).pop(true);
      return;
    }
    unawaited(HapticFeedback.heavyImpact());
    final t = Translations.of(context);
    setState(() {
      _pin = '';
      _checking = false;
      _message = attempt.triesLeft > 0
          ? t.lock.incorrectPinTriesLeft(
              n: attempt.triesLeft,
              count: attempt.triesLeft,
            )
          : t.lock.incorrectPin;
    });
    if (attempt.lockout > Duration.zero) _startLockout(attempt.lockout);
  }

  void _startLockout(Duration lockout) {
    _countdown?.cancel();
    final until = DateTime.now().add(lockout);
    setState(() => _lockout = lockout);
    _countdown = Timer.periodic(const Duration(seconds: 1), (timer) {
      final left = until.difference(DateTime.now());
      if (!mounted) return timer.cancel();
      if (left <= Duration.zero) {
        timer.cancel();
        setState(() {
          _lockout = Duration.zero;
          _message = '';
        });
        return;
      }
      setState(() => _lockout = left);
    });
  }

  String _clock(Duration d) {
    final seconds = (d.inMilliseconds / 1000).ceil();
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  /// The PIN can be typed: digits from the row or the number pad, Backspace
  /// to take one back, Esc to cancel.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final digit = pinDigitFor(event);
    if (digit != null) {
      _onDigit(digit);
      return KeyEventResult.handled;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.backspace) {
      _onDelete();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      Navigator.of(context).pop(false);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final colors = context.colors;
    final status = _lockout > Duration.zero
        ? t.lock.tooManyAttempts(time: _clock(_lockout))
        : _message;
    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: kPinDialogMaxWidth),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.space20,
              AppTheme.space24,
              AppTheme.space20,
              AppTheme.space16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  t.lock.enterPin,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: AppTheme.space4),
                Text(
                  widget.reason,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.textTertiary,
                    fontSize: AppTheme.font12,
                  ),
                ),
                const SizedBox(height: AppTheme.space20),
                PinDots(length: _length, filled: _pin.length),
                const SizedBox(height: AppTheme.space8),
                AnimatedOpacity(
                  opacity: status.isNotEmpty ? 1 : 0,
                  duration: AppTheme.interactiveDuration,
                  child: Text(
                    status,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: colors.error,
                      fontSize: AppTheme.font12,
                    ),
                  ),
                ),
                const SizedBox(height: AppTheme.space12),
                PinDialogPad(onDigit: _onDigit, onDelete: _onDelete),
                const SizedBox(height: AppTheme.space8),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(t.common.cancel),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
