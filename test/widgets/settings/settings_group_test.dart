import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/i18n/strings.g.dart';
import 'package:termphin/services/settings/app_settings.dart';
import 'package:termphin/services/settings/theme_settings.dart';
import 'package:termphin/widgets/settings/settings_group.dart';
import 'package:termphin/widgets/settings/settings_rows_reveal.dart';
import 'package:termphin/widgets/settings/theme_settings_tile.dart';
import 'package:termphin/widgets/ui/app_divider.dart';
import 'package:termphin/widgets/ui/settings_tile.dart';

import '../../support/test_app.dart';

void main() {
  final t = AppLocale.en.buildSync();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SharedPreferences.resetStatic();
    await loadAppSettings();
  });

  testWidgets('puts a hairline between rows, and none by a closed reveal', (
    tester,
  ) async {
    Widget group({required bool open}) => Scaffold(
      body: SettingsGroup(
        title: 'Group',
        children: [
          const SettingsTile(title: 'One'),
          SettingsRowsReveal(
            visible: open,
            children: const [
              AppDivider(),
              SettingsTile(title: 'Two'),
            ],
          ),
          const SettingsTile(title: 'Three'),
        ],
      ),
    );

    await pumpTestApp(tester, group(open: false));
    expect(find.text('GROUP'), findsOneWidget);
    expect(find.byType(AppDivider), findsOneWidget);

    await pumpTestApp(tester, group(open: true));
    await tester.pumpAndSettle();
    expect(find.byType(AppDivider), findsNWidgets(2));
  });

  testWidgets('the theme is picked in its row', (tester) async {
    await pumpTestApp(tester, const Scaffold(body: ThemeSettingsTile()));

    await tester.tap(find.text(t.settings.themeModeDark));
    await tester.pumpAndSettle();

    expect(themeModeSetting.value, AppThemeMode.dark);
  });

  testWidgets('the theme choices go under the title in larger text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    double below() =>
        tester.getCenter(find.text(t.settings.themeModeDark)).dy -
        tester.getCenter(find.text(t.settings.themeMode)).dy;

    await pumpTestApp(tester, const Scaffold(body: ThemeSettingsTile()));
    expect(below().abs(), lessThan(4));

    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpTestApp(tester, const Scaffold(body: ThemeSettingsTile()));
    await tester.pumpAndSettle();
    expect(below(), greaterThan(20));
    expect(tester.takeException(), isNull);
  });
}
