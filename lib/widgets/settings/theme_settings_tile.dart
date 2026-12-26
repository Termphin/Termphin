import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../providers/theme_provider.dart';
import '../../services/settings/theme_settings.dart';
import '../../theme/theme.dart';
import '../ui/segmented_switch.dart';

/// The app's theme as a row: three short choices read at a glance, where a
/// dropdown would hide two of them behind a tap.
///
/// The choices sit at the end of the row, and under its title once larger
/// text leaves them no room there.
class ThemeSettingsTile extends ConsumerWidget {
  const ThemeSettingsTile({super.key});

  static const _switchWidth = 210.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Translations.of(context);
    final stacked = MediaQuery.textScalerOf(context).scale(1) > 1.2;
    final choices = SegmentedSwitch<AppThemeMode>(
      segments: [
        SwitchSegment(
          value: AppThemeMode.system,
          label: t.settings.themeModeSystem,
        ),
        SwitchSegment(
          value: AppThemeMode.light,
          label: t.settings.themeModeLight,
        ),
        SwitchSegment(
          value: AppThemeMode.dark,
          label: t.settings.themeModeDark,
        ),
      ],
      selected: ref.watch(themeModeProvider),
      onChanged: ref.read(themeModeProvider.notifier).setMode,
    );
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: AppTheme.space14),
      minLeadingWidth: AppTheme.icon22,
      leading: Icon(
        PhosphorIconsRegular.palette,
        size: AppTheme.icon22,
        color: context.colors.textSecondary,
      ),
      title: Text(t.settings.themeMode),
      subtitle: stacked
          ? Padding(
              padding: const EdgeInsets.only(top: AppTheme.space8),
              child: choices,
            )
          : null,
      trailing: stacked ? null : SizedBox(width: _switchWidth, child: choices),
    );
  }
}
