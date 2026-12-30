import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/i18n/strings.g.dart';
import 'package:termphin/services/pro/pro_service.dart';
import 'package:termphin/services/settings/terminal_settings.dart';
import 'package:termphin/widgets/account/pro_feature_sheet.dart';
import 'package:termphin/widgets/pro/feature_demos.dart';
import 'package:termphin/widgets/pro/water_film.dart';

import '../../support/test_app.dart';

void main() {
  final t = AppLocale.en.buildSync();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await terminalSettings.load();
    ProService.instance.active.value = false;
  });

  tearDown(() => ProService.instance.active.value = false);

  testWidgets('without Pro the sheet explains the feature and leads to Pro', (
    tester,
  ) async {
    late BuildContext screen;
    await pumpTestApp(
      tester,
      Builder(
        builder: (context) {
          screen = context;
          return const SizedBox.expand();
        },
      ),
    );

    unawaited(showProFeatureSheet(screen, ProFeature.notifications));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text(t.proFeature.notificationsTitle), findsOneWidget);
    expect(find.text(t.proFeature.notificationsBody), findsOneWidget);
    expect(find.text(t.proFeature.seePro), findsOneWidget);
    expect(find.byType(FeatureDemo), findsOneWidget);
  });

  testWidgets('with Pro the sheet only explains, with no way to the paywall', (
    tester,
  ) async {
    ProService.instance.active.value = true;
    late BuildContext screen;
    await pumpTestApp(
      tester,
      Builder(
        builder: (context) {
          screen = context;
          return const SizedBox.expand();
        },
      ),
    );

    unawaited(showProFeatureSheet(screen, ProFeature.liveStatus));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text(t.proFeature.liveTitle), findsOneWidget);
    expect(
      tester.widget<FeatureDemo>(find.byType(FeatureDemo)).kind,
      FeatureDemoKind.live,
    );
    expect(find.text(t.proFeature.seePro), findsNothing);
  });

  testWidgets('finished commands are one card with nothing to step to', (
    tester,
  ) async {
    await pumpTestApp(tester, const SizedBox.expand());
    final screen = tester.element(find.byType(SizedBox));

    unawaited(showProFeatureSheet(screen, ProFeature.commands));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text(t.proFeature.commandsTitle), findsOneWidget);
    expect(find.text(t.proFeature.commandsBody), findsOneWidget);
    expect(
      tester.widget<FeatureDemo>(find.byType(FeatureDemo)).kind,
      FeatureDemoKind.commands,
    );
    expect(find.byKey(const ValueKey('proFeatureNext')), findsNothing);
    expect(find.text(t.proFeature.seePro), findsOneWidget);

    await tester.fling(find.byType(FeatureDemo), const Offset(-300, 0), 1000);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(t.proFeature.commandsTitle), findsOneWidget);
  });

  for (final feature in [ProFeature.notifications, ProFeature.liveStatus]) {
    testWidgets('${feature.name} sheet steps to the AI agents second card', (
      tester,
    ) async {
      await pumpTestApp(tester, const SizedBox.expand());
      final screen = tester.element(find.byType(SizedBox));

      unawaited(showProFeatureSheet(screen, feature));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.text(t.proFeature.aiAgentsTitle), findsNothing);

      await tester.tap(find.byKey(const ValueKey('proFeatureNext')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text(t.proFeature.aiAgentsTitle), findsOneWidget);
      expect(find.text(t.proFeature.aiAgentsBody), findsOneWidget);
      expect(find.byType(WaterFilm), findsOneWidget);
      expect(find.byType(FeatureDemo), findsNothing);

      await tester.tap(find.byKey(const ValueKey('proFeaturePrev')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(FeatureDemo), findsOneWidget);
      expect(find.text(t.proFeature.aiAgentsTitle), findsNothing);
    });
  }
}
