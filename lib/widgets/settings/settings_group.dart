import 'package:material_ui/material_ui.dart';

import '../../theme/theme.dart';
import '../ui/app_card.dart';
import '../ui/app_divider.dart';
import '../ui/section_header.dart';
import 'settings_rows_reveal.dart';

/// Settings that belong together: a caption naming them, and their rows in
/// one card with a hairline between them.
///
/// Three or four rows to a group: a longer card reads as a wall, whatever
/// is in it. A [SettingsRowsReveal] brings the hairlines of its own rows, so
/// none is left behind while it is closed.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, this.title, required this.children});

  /// `null` for a group its screen's title already names.
  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final title = this.title;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null) ...[
          SectionHeader(title),
          const SizedBox(height: AppTheme.space10),
        ],
        AppCard.fields(
          children: [
            for (final (index, child) in children.indexed) ...[
              if (index > 0 && child is! SettingsRowsReveal) const AppDivider(),
              child,
            ],
          ],
        ),
      ],
    );
  }
}
