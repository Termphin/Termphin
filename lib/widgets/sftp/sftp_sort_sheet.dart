import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../services/settings/sftp_settings.dart';
import '../../theme/theme.dart';
import '../ui/app_card.dart';
import '../ui/app_choice_row.dart';
import '../ui/app_divider.dart';
import '../ui/app_sheet.dart';
import '../ui/sheet_title.dart';

/// The field and direction the listing is sorted by, or `null` if the sheet
/// was dismissed without a choice.
Future<(SftpSortField, bool)?> showSftpSortSheet(
  BuildContext context, {
  required SftpSortField field,
  required bool descending,
}) {
  final colors = context.colors;
  return showAppSheet<(SftpSortField, bool)>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetTitle(
            t.sftp.sortBy,
            trailing: TextButton.icon(
              onPressed: () => Navigator.pop(ctx, (field, !descending)),
              icon: Icon(
                descending
                    ? PhosphorIconsRegular.sortDescending
                    : PhosphorIconsRegular.sortAscending,
                size: AppTheme.icon18,
                color: colors.primary,
              ),
              label: Text(t.sftp.sortDirection),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.space16,
              0,
              AppTheme.space16,
              AppTheme.space16,
            ),
            child: AppCard.fields(
              elevated: true,
              children: [
                for (final option in SftpSortField.values) ...[
                  if (option != SftpSortField.values.first) const AppDivider(),
                  AppChoiceRow(
                    label: switch (option) {
                      SftpSortField.name => t.sftp.sortName,
                      SftpSortField.size => t.sftp.sortSize,
                      SftpSortField.modified => t.sftp.sortModified,
                    },
                    selected: option == field,
                    onTap: () => Navigator.pop(ctx, (option, descending)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
