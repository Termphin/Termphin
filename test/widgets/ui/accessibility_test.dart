import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:termphin/i18n/strings.g.dart';
import 'package:termphin/widgets/profiles/avatar_picker.dart';
import 'package:termphin/widgets/profiles/profile_avatar.dart';
import 'package:termphin/widgets/ui/app_card.dart';
import 'package:termphin/widgets/ui/app_dropdown.dart';
import 'package:termphin/widgets/ui/outcome_line.dart';
import 'package:termphin/widgets/ui/segmented_switch.dart';
import 'package:termphin/widgets/ui/stepper_row.dart';

import '../../support/test_app.dart';

/// What the shared kit tells a screen reader. Every screen is built from
/// these, so a name missing here is missing everywhere.
void main() {
  final t = AppLocale.en.buildSync();

  Future<void> pump(WidgetTester tester, Widget child) =>
      pumpTestApp(tester, Scaffold(body: Center(child: child)));

  testWidgets('a menu button has a name without being given one', (
    tester,
  ) async {
    await pump(
      tester,
      AppActionDropdown<int>(
        items: const [DropdownItem(value: 1, child: Text('one'))],
        onSelected: (_) {},
      ),
    );

    expect(find.byTooltip(t.common.moreActions), findsOneWidget);
  });

  testWidgets('the stepper says what its buttons change', (tester) async {
    await pump(
      tester,
      StepperRow(
        label: 'Tab width',
        value: 2,
        min: 1,
        max: 8,
        onChanged: (_) {},
      ),
    );

    for (final label in [
      t.common.decrease(name: 'Tab width'),
      t.common.increase(name: 'Tab width'),
    ]) {
      expect(
        tester.getSemantics(find.bySemanticsLabel(label)),
        isSemantics(isButton: true, hasTapAction: true),
      );
    }
  });

  testWidgets('the segmented control says which side is picked', (
    tester,
  ) async {
    await pump(
      tester,
      SegmentedSwitch<int>(
        segments: const [
          SwitchSegment(value: 1, label: 'One'),
          SwitchSegment(value: 2, label: 'Two'),
        ],
        selected: 2,
        onChanged: (_) {},
      ),
    );

    expect(
      tester.getSemantics(find.text('One')),
      isSemantics(isSelected: false, isButton: true),
    );
    expect(
      tester.getSemantics(find.text('Two')),
      isSemantics(isSelected: true, isButton: true),
    );
  });

  testWidgets('a picked card says so', (tester) async {
    await pump(
      tester,
      AppCard(selected: true, onTap: () {}, child: const Text('devbox')),
    );

    expect(
      tester.getSemantics(find.text('devbox')),
      isSemantics(isSelected: true),
    );
  });

  testWidgets('an outcome is read out when it appears', (tester) async {
    await pump(
      tester,
      const OutcomeLine('Key copied.', tone: OutcomeTone.success),
    );

    expect(
      tester.getSemantics(find.text('Key copied.')),
      isSemantics(isLiveRegion: true),
    );
  });

  testWidgets('a machine\'s icon and color are picked by name', (tester) async {
    await pump(
      tester,
      AvatarPicker(
        iconName: 'cloud',
        colorHex: ProfileAvatarColor.colors.last.hex,
        onIconChanged: (_) {},
        onColorChanged: (_) {},
      ),
    );

    for (final (name, picked) in [
      ('Cloud', true),
      ('Robot', false),
      ('Pink', true),
      ('Blue', false),
    ]) {
      expect(
        tester.getSemantics(find.bySemanticsLabel(name)),
        isSemantics(isButton: true, hasTapAction: true, isSelected: picked),
      );
    }
  });

  test('every icon and color of a machine has a name', () {
    expect(
      t.avatar.icons.keys,
      unorderedEquals([for (final icon in ProfileAvatarData.icons) icon.id]),
    );
    expect(
      t.avatar.colors.keys,
      unorderedEquals([for (final c in ProfileAvatarColor.colors) c.hex]),
    );
  });
}
