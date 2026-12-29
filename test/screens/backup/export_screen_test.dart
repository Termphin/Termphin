import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/i18n/strings.g.dart';
import 'package:termphin/models/pro_source.dart';
import 'package:termphin/providers/sync_provider.dart';
import 'package:termphin/screens/backup/backup_export_screen.dart';
import 'package:termphin/screens/backup/backup_import_screen.dart';
import 'package:termphin/screens/backup/export_screen.dart';
import 'package:termphin/screens/pro/pro_paywall_screen.dart';
import 'package:termphin/screens/settings/account_screen.dart';
import 'package:termphin/services/account/account_service.dart';
import 'package:termphin/services/pro/pro_service.dart';

import '../../support/fake_account_backend.dart';
import '../../support/test_app.dart';

void main() {
  final t = AppLocale.en.buildSync();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SharedPreferences.resetStatic();
  });

  testWidgets('is a fork, not both halves at once', (tester) async {
    await pumpTestApp(tester, const ExportScreen());
    await tester.pumpAndSettle();

    expect(find.text(t.exportScreen.exportSection), findsOneWidget);
    expect(find.text(t.exportScreen.importSection), findsOneWidget);
    expect(find.text(t.exportScreen.includeSshProfiles), findsNothing);
    expect(find.text(t.exportScreen.selectFile), findsNothing);
  });

  testWidgets('each row opens its own screen', (tester) async {
    await pumpTestApp(tester, const ExportScreen());
    await tester.pumpAndSettle();

    await tester.tap(find.text(t.exportScreen.exportSection));
    await tester.pumpAndSettle();
    expect(find.byType(BackupExportScreen), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text(t.exportScreen.importSection));
    await tester.pumpAndSettle();
    expect(find.byType(BackupImportScreen), findsOneWidget);
  });

  group('the sync row', () {
    setUp(() {
      AccountService.backendOverride = FakeAccountBackend.new;
      AccountService.instance.resetForTest();
    });
    tearDown(() {
      ProService.instance.active.value = false;
      AccountService.backendOverride = null;
      AccountService.instance.resetForTest();
    });

    testWidgets('says it is Pro and opens the paywall', (tester) async {
      await pumpTestApp(tester, const ExportScreen());
      await tester.pumpAndSettle();
      expect(find.text(t.account.pro.badge), findsOneWidget);

      await tester.tap(find.text(t.exportScreen.syncTitle));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      final paywall = tester.widget<ProPaywallScreen>(
        find.byType(ProPaywallScreen),
      );
      expect(paywall.source, ProSource.backup);
    });

    testWidgets('leads someone with Pro to the account', (tester) async {
      ProService.instance.active.value = true;
      await pumpTestApp(tester, const ExportScreen());
      await tester.pumpAndSettle();
      expect(find.text(t.account.pro.badge), findsNothing);

      await tester.tap(find.text(t.exportScreen.syncTitle));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(AccountScreen), findsOneWidget);
      expect(find.byType(ProPaywallScreen), findsNothing);
    });
  });

  testWidgets('sync is not offered where it runs', (tester) async {
    await pumpTestApp(
      tester,
      const ExportScreen(),
      container: ProviderContainer.test(
        overrides: [syncRunningProvider.overrideWith(_SyncRunning.new)],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(t.exportScreen.importSection), findsOneWidget);
    expect(find.text(t.exportScreen.syncTitle), findsNothing);
  });
}

class _SyncRunning extends SyncRunningNotifier {
  @override
  bool build() => true;
}
