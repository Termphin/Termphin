import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../screens/settings/known_hosts_screen.dart';
import '../../services/security/file_fallback_master_key_store.dart';
import '../../services/security/lock_service.dart';
import '../../services/settings/lock_settings.dart';
import '../../theme/theme.dart';
import '../../utils/platform_info.dart';
import '../ui/app_card.dart';
import '../ui/app_divider.dart';
import '../ui/app_notifications.dart';
import '../ui/confirm_dialog.dart';
import '../ui/settings_controls.dart';
import '../ui/settings_tile.dart';
import 'pin_check_dialog.dart';
import 'pin_setup_dialog.dart';
import 'settings_group.dart';
import 'settings_rows_reveal.dart';

/// The app's own lock - the PIN, biometric unlock and when it asks again -
/// then how saved passwords are guarded and which host keys are trusted.
///
/// Without a system keyring the saved passwords and keys are only as private
/// as a file in the user's home folder, so that is said here, where the user
/// decides how safe their machines are.
class SecuritySettingsSection extends StatefulWidget {
  const SecuritySettingsSection({super.key});

  @override
  State<SecuritySettingsSection> createState() =>
      _SecuritySettingsSectionState();
}

class _SecuritySettingsSectionState extends State<SecuritySettingsSection> {
  bool _lockEnabled = false;
  bool _biometricEnabled = false;
  bool _biometricAvailable = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final lockEnabled = await LockService.instance.isLockEnabled;
    final biometricEnabled = await LockService.instance.isBiometricEnabled;
    final biometricAvailable = await LockService.instance.isBiometricAvailable;
    if (!mounted) return;
    setState(() {
      _lockEnabled = lockEnabled;
      _biometricEnabled = biometricEnabled;
      _biometricAvailable = biometricAvailable;
    });
  }

  Future<void> _onLockToggle(bool enabled) async {
    if (enabled) {
      final pin = await _showPinSetupDialog();
      if (pin == null) return;
      await LockService.instance.setPin(pin);
      setState(() => _lockEnabled = true);
    } else {
      final confirmed = await _showDisableLockDialog();
      if (!confirmed || !mounted) return;
      if (!await confirmLockChange(context)) return;
      await LockService.instance.disableLock();
      if (!mounted) return;
      setState(() {
        _lockEnabled = false;
        _biometricEnabled = false;
      });
    }
  }

  Future<void> _onPasswordConfirmToggle(bool ask) async {
    if (!ask && !await confirmLockChange(context)) return;
    await passwordConfirmSetting.set(ask);
  }

  Future<String?> _showPinSetupDialog() async {
    return showDialog<String>(
      context: context,
      animationStyle: AppTheme.popUpAnimation,
      barrierDismissible: false,
      builder: (ctx) => const PinSetupDialog(),
    );
  }

  Future<bool> _showDisableLockDialog() async {
    final t = Translations.of(context);
    return showConfirmDialog(
      context,
      title: t.settings.disableLockTitle,
      message: t.settings.disableLockContent,
      confirmLabel: t.common.disable,
      destructive: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ValueListenableBuilder<bool>(
          valueListenable: FileFallbackMasterKeyStore.usingFile,
          builder: (context, usingFile, _) => !usingFile
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(bottom: AppTheme.space20),
                  child: AppCard(
                    key: const ValueKey('noKeyringWarning'),
                    child: SettingsTile(
                      icon: PhosphorIconsRegular.warning,
                      iconColor: context.colors.warning,
                      title: t.settings.noKeyringTitle,
                      subtitle: t.settings.noKeyringSubtitle,
                      trailing: SettingsTileTrailing.none,
                    ),
                  ),
                ),
        ),
        SettingsGroup(
          title: t.settings.appLock,
          children: [
            SettingsSwitchTile(
              title: t.settings.pinLock,
              subtitle: isDesktopPlatform
                  ? t.settings.pinLockSubtitleDesktop
                  : t.settings.pinLockSubtitle,
              value: _lockEnabled,
              onChanged: _onLockToggle,
            ),
            if (platformHas(PlatformFeature.biometrics) &&
                (_biometricAvailable || !isDesktopPlatform))
              SettingsSwitchTile(
                title: t.settings.biometricUnlock,
                subtitle: !_lockEnabled
                    ? t.settings.enablePinFirst
                    : _biometricAvailable
                    ? (isDesktopPlatform
                          ? t.settings.biometricSubtitleDesktop
                          : t.settings.biometricSubtitle)
                    : t.settings.biometricUnavailable,
                value: _biometricEnabled,
                onChanged: (_lockEnabled && _biometricAvailable)
                    ? (v) async {
                        await LockService.instance.setBiometricEnabled(v);
                        setState(() => _biometricEnabled = v);
                      }
                    : !_lockEnabled
                    ? (_) {
                        AppNotifications.info(
                          context,
                          t.settings.enablePinFirst,
                        );
                      }
                    : null,
              ),
            SettingsRowsReveal(
              visible: _lockEnabled,
              children: [
                const AppDivider(),
                Padding(
                  padding: const EdgeInsets.all(AppTheme.space14),
                  child: ValueListenableBuilder<LockTimeout>(
                    valueListenable: lockTimeoutSetting,
                    builder: (context, timeout, _) =>
                        SettingsDropdownRow<LockTimeout>(
                          key: const ValueKey('lockTimeoutRow'),
                          label: t.settings.lockAfter,
                          value: timeout,
                          labels: {
                            LockTimeout.immediately:
                                t.settings.lockAfterImmediately,
                            LockTimeout.seconds30: t.settings.lockAfter30s,
                            LockTimeout.minute1: t.settings.lockAfter1m,
                            LockTimeout.minutes5: t.settings.lockAfter5m,
                          },
                          onChanged: (timeout) =>
                              unawaited(lockTimeoutSetting.set(timeout)),
                        ),
                  ),
                ),
                const AppDivider(),
                SettingsTile(
                  title: t.settings.changePin,
                  onTap: () async {
                    if (!await confirmLockChange(context)) return;
                    if (!mounted) return;
                    final pin = await _showPinSetupDialog();
                    if (pin != null) {
                      await LockService.instance.setPin(pin);
                    }
                  },
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: AppTheme.space20),
        SettingsGroup(
          title: t.settings.passwordsAndServers,
          children: [
            ValueListenableBuilder<bool>(
              valueListenable: passwordConfirmSetting,
              builder: (context, ask, _) => SettingsSwitchTile(
                key: const ValueKey('passwordConfirmSwitch'),
                title: t.settings.passwordConfirm,
                subtitle: t.settings.passwordConfirmSubtitle,
                value: ask,
                onChanged: _onPasswordConfirmToggle,
              ),
            ),
            SettingsTile(
              title: t.settings.knownHosts,
              subtitle: t.settings.knownHostsSubtitle,
              destination: () => const KnownHostsScreen(),
            ),
          ],
        ),
      ],
    );
  }
}
