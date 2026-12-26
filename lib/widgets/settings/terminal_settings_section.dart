import 'package:material_ui/material_ui.dart';

import '../../i18n/strings.g.dart';
import '../../screens/settings/terminal_appearance_screen.dart';
import '../ui/settings_tile.dart';
import 'settings_group.dart';

/// The way to the terminal's appearance editor, above the switches of
/// `TerminalControlsSettingsSection`.
class TerminalSettingsSection extends StatelessWidget {
  const TerminalSettingsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    return SettingsGroup(
      children: [
        SettingsTile(
          title: t.settings.terminalAppearance,
          subtitle: t.settings.terminalNavSubtitle,
          destination: () => const TerminalAppearanceScreen(),
        ),
      ],
    );
  }
}
