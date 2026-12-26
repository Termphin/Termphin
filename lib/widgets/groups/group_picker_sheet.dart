import 'package:material_ui/material_ui.dart';

import '../../i18n/strings.g.dart';
import '../../models/profile_group.dart';
import '../../services/storage/group_storage.dart';
import '../../theme/theme.dart';
import '../ui/app_card.dart';
import '../ui/app_choice_row.dart';
import '../ui/app_divider.dart';
import '../ui/app_sheet.dart';
import '../ui/selection_action_bar.dart';
import '../ui/sheet_title.dart';
import 'group_dot.dart';

/// Asks which group to move the selected records into.
///
/// A sheet rather than the form's dropdown: this is picked once for a batch
/// and then gone, so it has nothing to keep showing afterwards. Returns the
/// group's name, or null when dismissed.
///
/// The group everything already sits in is still listed, checked and not
/// tappable: a gap where it should be would read as a group having gone
/// missing.
Future<String?> showGroupPickerSheet(
  BuildContext context, {
  required List<ProfileGroup> groups,
  String? current,
}) {
  final t = Translations.of(context);
  return showAppSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SheetTitle(t.selection.moveToGroup),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.space16,
                0,
                AppTheme.space16,
                AppTheme.space16,
              ),
              child: AppCard.fields(
                elevated: true,
                children: [
                  for (final (index, group) in groups.indexed) ...[
                    if (index > 0) const AppDivider(),
                    AppChoiceRow(
                      leading: GroupDot(colorHex: group.colorHex, size: 10),
                      label: group.name == GroupStorage.defaultGroup
                          ? t.groups.general
                          : group.name,
                      trailing: group.name == current
                          ? const SelectionCheck(
                              selected: true,
                              size: AppTheme.icon20,
                            )
                          : null,
                      onTap: group.name == current
                          ? null
                          : () => Navigator.of(ctx).pop(group.name),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
