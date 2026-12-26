import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/strings.g.dart';
import '../../providers/profiles_provider.dart';
import '../../screens/settings/action_dock_settings_screen.dart';
import '../../screens/settings/toolbar_profiles_screen.dart';
import '../../services/app/app_commands.dart';
import '../../services/completion/command_completion.dart';
import '../../services/platform/desktop_tray.dart';
import '../../services/settings/desktop_settings.dart';
import '../../services/settings/floating_dock_settings.dart';
import '../../services/settings/tab_bar_settings.dart';
import '../../services/settings/terminal_settings.dart';
import '../../services/settings/toolbar_layout.dart';
import '../../services/terminal/front_program.dart';
import '../../theme/theme.dart';
import '../../utils/platform_info.dart';
import '../onboarding/whats_new_modal.dart';
import '../terminal/command_suggestion_popup.dart';
import '../ui/new_badge.dart';
import '../ui/settings_tile.dart';
import '../window/shortcuts_dialog.dart';
import 'settings_group.dart';

/// The terminal's switches in two groups: what is on screen around it - the
/// key toolbar, the action dock, the tabs - and what typing does.
///
/// Each feature is its own switch, and the row into its editor only appears
/// under a switch that is on - there is nothing to arrange for something
/// that is not shown.
///
/// On a desktop the first group is gone - it stands in for a keyboard and a
/// thumb - and the shortcuts join typing, with the tray and This computer in
/// a group about the window.
class TerminalControlsSettingsSection extends ConsumerWidget {
  const TerminalControlsSettingsSection({super.key, required this.appVersion});

  /// Bare "1.9.0", for [NewBadge].
  final String? appVersion;

  /// The version the "New" badge below stops showing in.
  static const _newUntil = '1.11.0';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Translations.of(context);
    final touch = platformHas(PlatformFeature.touchControls);
    final localSupported =
        ref.watch(localSessionsSupportedProvider).value ?? false;
    return ListenableBuilder(
      listenable: Listenable.merge([
        toolbarSettings.enabled,
        floatingDockSettings.enabled,
        tabBarPositionSetting,
        commandSuggestionsSetting,
        terminalSettings.mouseKeyboardGuard,
        agentKeyboardSetting,
        closeToTraySetting,
        showThisComputerSetting,
      ]),
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (touch) ...[
            SettingsGroup(
              title: t.settings.terminalControls,
              children: _onScreen(t),
            ),
            const SizedBox(height: AppTheme.space20),
          ],
          SettingsGroup(
            title: t.settings.terminalTyping,
            children: _typing(context, t, touch: touch),
          ),
          if (isDesktopPlatform) ...[
            const SizedBox(height: AppTheme.space20),
            SettingsGroup(
              title: t.settings.terminalWindow,
              children: _window(t, localSupported: localSupported),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _onScreen(Translations t) => [
    SettingsSwitchTile(
      key: const ValueKey('toolbarEnabledSwitch'),
      title: t.settings.keyToolbar,
      subtitle: t.settings.keyToolbarSubtitle,
      value: toolbarSettings.enabled.value,
      onChanged: toolbarSettings.enabled.set,
    ),
    if (toolbarSettings.enabled.value)
      SettingsTile(
        title: t.settings.toolbarLayout,
        destination: () => const ToolbarProfilesScreen(),
      ),
    SettingsSwitchTile(
      key: const ValueKey('actionDockEnabledSwitch'),
      title: t.settings.actionDock,
      subtitle: t.settings.actionDockSwitchSubtitle,
      value: floatingDockSettings.enabled.value,
      onChanged: floatingDockSettings.enabled.set,
    ),
    if (floatingDockSettings.enabled.value)
      SettingsTile(
        title: t.settings.actionDockLayout,
        destination: () => const ActionDockSettingsScreen(),
      ),
    SettingsSwitchTile(
      key: const ValueKey('tabsAtBottomSwitch'),
      title: t.settings.tabsAtBottom,
      titleTrailing: NewBadge(appVersion: appVersion, until: _newUntil),
      subtitle: t.settings.tabsAtBottomSubtitle,
      value: tabBarPositionSetting.value == TabBarPosition.bottom,
      onChanged: (value) => tabBarPositionSetting.set(
        value ? TabBarPosition.bottom : TabBarPosition.top,
      ),
    ),
  ];

  List<Widget> _typing(
    BuildContext context,
    Translations t, {
    required bool touch,
  }) => [
    SettingsSwitchTile(
      key: const ValueKey('commandSuggestionsSwitch'),
      title: t.settings.commandSuggestions,
      titleTrailing: const FeatureInfoButton(
        key: ValueKey('commandSuggestionsInfo'),
        explainerId: kAutocompleteExplainerId,
      ),
      subtitle: t.settings.commandSuggestionsSubtitle,
      below: isDesktopPlatform
          ? const SuggestionKeys(key: ValueKey('commandSuggestionsKeys'))
          : null,
      value: commandSuggestionsSetting.value,
      onChanged: commandSuggestionsSetting.set,
    ),
    if (touch) ...[
      SettingsSwitchTile(
        key: const ValueKey('agentKeyboardSwitch'),
        title: t.settings.agentKeyboard,
        subtitle: t.settings.agentKeyboardSubtitle,
        value: agentKeyboardSetting.value,
        onChanged: agentKeyboardSetting.set,
      ),
      SettingsSwitchTile(
        key: const ValueKey('mouseKeyboardGuardSwitch'),
        title: t.settings.mouseKeyboardGuard,
        subtitle: t.settings.mouseKeyboardGuardSubtitle,
        value: terminalSettings.mouseKeyboardGuard.value,
        onChanged: terminalSettings.mouseKeyboardGuard.set,
      ),
    ],
    if (isDesktopPlatform)
      SettingsTile(
        key: const ValueKey('keyboardShortcutsRow'),
        title: t.commands.showShortcuts,
        value: AppCommands.shortcutLabel(AppCommand.showShortcuts),
        onTap: () => showShortcutsDialog(context),
      ),
  ];

  List<Widget> _window(Translations t, {required bool localSupported}) => [
    FutureBuilder<bool>(
      future: DesktopTray.instance.available,
      builder: (context, available) {
        final hasTray = available.data ?? true;
        return SettingsSwitchTile(
          key: const ValueKey('closeToTraySwitch'),
          title: t.settings.closeToTray,
          subtitle: hasTray
              ? t.settings.closeToTraySubtitle
              : t.settings.closeToTrayUnavailable,
          value: hasTray && closeToTraySetting.value,
          onChanged: hasTray ? closeToTraySetting.set : null,
        );
      },
    ),
    if (platformHas(PlatformFeature.localSessions) && localSupported)
      SettingsSwitchTile(
        key: const ValueKey('showThisComputerSwitch'),
        title: t.settings.showThisComputer,
        subtitle: t.settings.showThisComputerSubtitle,
        value: showThisComputerSetting.value,
        onChanged: showThisComputerSetting.set,
      ),
  ];
}
