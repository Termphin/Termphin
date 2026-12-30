import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../services/security/lock_service.dart';
import '../../services/settings/lock_settings.dart';
import '../../theme/theme.dart';
import '../ui/app_card.dart';
import '../ui/settings_tile.dart';
import 'pin_setup_dialog.dart';

/// Says that nothing guards the saved passwords on this device - Termphin
/// has no PIN - and sets one on a tap.
/// Shown where passwords are listed and saved, never on its own: it is
/// nothing until there is a password to protect.
///
/// Draws nothing while [passwordConfirmSetting] is off, since the user chose
/// to be asked nothing.
class SavedPasswordsLockBanner extends StatefulWidget {
  const SavedPasswordsLockBanner({super.key, this.padding = EdgeInsets.zero});

  final EdgeInsetsGeometry padding;

  @override
  State<SavedPasswordsLockBanner> createState() =>
      _SavedPasswordsLockBannerState();
}

class _SavedPasswordsLockBannerState extends State<SavedPasswordsLockBanner> {
  bool _protected = true;

  @override
  void initState() {
    super.initState();
    LockService.instance.addListener(_check);
    unawaited(_check());
  }

  @override
  void dispose() {
    LockService.instance.removeListener(_check);
    super.dispose();
  }

  Future<void> _check() async {
    final protected = await LockService.instance.canConfirmOwner;
    if (mounted) setState(() => _protected = protected);
  }

  Future<void> _setPin() async {
    if (await LockService.instance.canConfirmOwner) return _check();
    if (!mounted) return;
    final pin = await showDialog<String>(
      context: context,
      animationStyle: AppTheme.popUpAnimation,
      barrierDismissible: false,
      builder: (_) => const PinSetupDialog(),
    );
    if (pin == null) return;
    await LockService.instance.setPin(pin);
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    return ValueListenableBuilder<bool>(
      valueListenable: passwordConfirmSetting,
      builder: (context, ask, _) => !ask || _protected
          ? const SizedBox.shrink()
          : Padding(
              padding: widget.padding,
              child: AppCard(
                key: const ValueKey('savedPasswordsLockBanner'),
                child: SettingsTile(
                  icon: PhosphorIconsRegular.warning,
                  iconColor: context.colors.warning,
                  title: t.passwords.unprotectedTitle,
                  subtitle: t.passwords.unprotectedBody,
                  onTap: _setPin,
                ),
              ),
            ),
    );
  }
}
