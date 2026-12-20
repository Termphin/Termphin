import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:termphin/widgets/terminal/password_prompt_chip.dart';
import 'package:termphin/widgets/ui/key_caps.dart';

import '../../support/test_app.dart';

void main() {
  Future<void> pumpChip(WidgetTester tester) => pumpTestApp(
    tester,
    Scaffold(
      body: Stack(
        children: [
          PasswordPromptChip(
            cursor: const Rect.fromLTWH(20, 20, 8, 16),
            onFill: () {},
            onDismiss: () {},
          ),
        ],
      ),
    ),
  );

  testWidgets('names its shortcut on a desktop', (tester) async {
    await pumpChip(tester);
    expect(find.byType(KeyCaps), findsOneWidget);
    expect(find.text('Ctrl+Shift+P'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('has no key to show on a phone', (tester) async {
    await pumpChip(tester);
    expect(find.byType(KeyCaps), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
