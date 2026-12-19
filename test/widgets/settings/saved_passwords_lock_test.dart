import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/services/security/lock_service.dart';
import 'package:termphin/services/settings/lock_settings.dart';
import 'package:termphin/widgets/settings/pin_check_dialog.dart';
import 'package:termphin/widgets/settings/pin_setup_dialog.dart';
import 'package:termphin/widgets/settings/saved_passwords_lock_banner.dart';

import '../../support/test_app.dart';

final _banner = find.byKey(const ValueKey('savedPasswordsLockBanner'));

/// Hands real time to the PIN check, which derives on another isolate the
/// fake clock never advances for, until [until] holds.
Future<void> _settleCheck(
  WidgetTester tester, {
  required bool Function() until,
}) async {
  for (var attempt = 0; attempt < 100 && !until(); attempt++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await passwordConfirmSetting.load();
    LockService.instance.forgetPasswordConfirmation();
  });

  group('the banner', () {
    testWidgets('asks for a PIN where nothing guards the passwords', (
      tester,
    ) async {
      await pumpTestApp(tester, const SavedPasswordsLockBanner());
      await tester.pumpAndSettle();

      expect(_banner, findsOneWidget);
      await tester.tap(_banner);
      await tester.pumpAndSettle();
      expect(find.byType(PinSetupDialog), findsOneWidget);
    });

    testWidgets('is gone once Termphin has a PIN', (tester) async {
      await tester.runAsync(() => LockService.instance.setPin('1234'));
      await pumpTestApp(tester, const SavedPasswordsLockBanner());
      await tester.pumpAndSettle();

      expect(_banner, findsNothing);
    });

    testWidgets('says nothing when asking is turned off', (tester) async {
      await passwordConfirmSetting.set(false);
      addTearDown(() => passwordConfirmSetting.set(true));
      await pumpTestApp(tester, const SavedPasswordsLockBanner());
      await tester.pumpAndSettle();

      expect(_banner, findsNothing);
    });
  });

  group('a saved password', () {
    late bool? answer;

    Future<void> pumpAsker(WidgetTester tester) async {
      answer = null;
      await pumpTestApp(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                answer = await confirmSavedPasswordUse(context),
            child: const Text('use'),
          ),
        ),
      );
      await tester.tap(find.text('use'));
      await tester.pumpAndSettle();
    }

    testWidgets("asks Termphin's PIN and takes the right one", (tester) async {
      await tester.runAsync(() => LockService.instance.setPin('1234'));
      await pumpAsker(tester);

      expect(find.byType(PinCheckDialog), findsOneWidget);
      for (final digit in '1234'.split('')) {
        await tester.tap(find.text(digit));
        await tester.pump();
      }
      await _settleCheck(tester, until: () => answer != null);
      await tester.pumpAndSettle();

      expect(answer, isTrue);
      expect(find.byType(PinCheckDialog), findsNothing);
    });

    testWidgets('refuses a wrong PIN and stays open for another', (
      tester,
    ) async {
      await tester.runAsync(() => LockService.instance.setPin('1234'));
      await pumpAsker(tester);

      for (final digit in '9999'.split('')) {
        await tester.tap(find.text(digit));
        await tester.pump();
      }
      await _settleCheck(
        tester,
        until: () => find.textContaining('Incorrect PIN').evaluate().isNotEmpty,
      );

      expect(find.textContaining('Incorrect PIN'), findsOneWidget);
      expect(answer, isNull);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(answer, isFalse);
    });

    testWidgets('goes through with nothing set to ask', (tester) async {
      await pumpAsker(tester);

      expect(find.byType(PinCheckDialog), findsNothing);
      expect(answer, isTrue);
    });
  });
}
