import 'package:material_ui/material_ui.dart';

import 'app_card.dart';
import 'app_divider.dart';

/// Form fields stacked in one card, a hairline between them, instead of a
/// box around each.
///
/// The fields inside - `AppFormField`, `GroupPickerField` - notice the card
/// through [isInside] and leave out their own box.
class AppFieldCard extends StatelessWidget {
  const AppFieldCard({super.key, required this.children});

  final List<Widget> children;

  /// Whether [context] is in a card that already draws the box.
  static bool isInside(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_FieldCardScope>() != null;

  @override
  Widget build(BuildContext context) {
    return _FieldCardScope(
      child: AppCard.fields(
        children: [
          for (final (index, child) in children.indexed) ...[
            if (index > 0) const AppDivider(),
            child,
          ],
        ],
      ),
    );
  }
}

class _FieldCardScope extends InheritedWidget {
  const _FieldCardScope({required super.child});

  @override
  bool updateShouldNotify(_FieldCardScope oldWidget) => false;
}
