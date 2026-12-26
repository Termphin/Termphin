import 'package:material_ui/material_ui.dart';

import '../../theme/theme.dart';

/// The heading of a bottom sheet: the same size as a dialog's title, with an
/// optional line under it and an optional button at the end.
///
/// [SheetTitle.bare] leaves the side padding to a sheet whose content already
/// has its own.
class SheetTitle extends StatelessWidget {
  const SheetTitle(
    this.text, {
    super.key,
    this.subtitle,
    this.subtitleColor,
    this.trailing,
  }) : _side = AppTheme.space20;

  const SheetTitle.bare(
    this.text, {
    super.key,
    this.subtitle,
    this.subtitleColor,
    this.trailing,
  }) : _side = 0;

  final String text;
  final String? subtitle;

  /// The secondary grey when null.
  final Color? subtitleColor;
  final Widget? trailing;
  final double _side;

  @override
  Widget build(BuildContext context) {
    final subtitle = this.subtitle;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        _side,
        AppTheme.space16,
        _side,
        AppTheme.space14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: AppTheme.space6),
            Text(
              subtitle,
              style: context.colors.uiStyle.copyWith(color: subtitleColor),
            ),
          ],
        ],
      ),
    );
  }
}
