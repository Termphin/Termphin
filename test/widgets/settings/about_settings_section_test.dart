import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:termphin/i18n/strings.g.dart';
import 'package:termphin/providers/profiles_provider.dart';
import 'package:termphin/widgets/settings/about_settings_section.dart';

import '../../support/test_app.dart';

void main() {
  final t = AppLocale.en.buildSync();

  Future<void> pump(WidgetTester tester, String? agentVersion) async {
    await pumpTestApp(
      tester,
      const Scaffold(
        body: SingleChildScrollView(
          child: AboutSettingsSection(version: '1.4.2 (57)', header: false),
        ),
      ),
      container: ProviderContainer.test(
        overrides: [
          bundledAgentVersionProvider.overrideWith((ref) async => agentVersion),
        ],
      ),
    );
    await tester.pump();
  }

  testWidgets('tells the version of the app and of the agent it carries', (
    tester,
  ) async {
    await pump(tester, '0.25.0');

    expect(find.text('Version 1.4.2 (57)'), findsOneWidget);
    expect(find.text(t.settings.agentSheetTitle), findsOneWidget);
    expect(find.text('Version 0.25.0'), findsOneWidget);
  });

  testWidgets('says nothing of an agent it cannot read', (tester) async {
    await pump(tester, null);

    expect(find.text('Version 1.4.2 (57)'), findsOneWidget);
    expect(find.text(t.settings.agentSheetTitle), findsNothing);
  });
}
