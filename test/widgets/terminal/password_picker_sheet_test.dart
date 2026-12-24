import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/models/saved_password.dart';
import 'package:termphin/models/ssh_profile.dart';
import 'package:termphin/services/settings/app_settings.dart';
import 'package:termphin/widgets/terminal/password_picker_sheet.dart';

import '../../support/fixtures.dart';
import '../../support/test_app.dart';

SavedPassword saved(String id, {List<String> profileIds = const []}) {
  final at = DateTime.utc(2026, 12, 15);
  return SavedPassword(
    id: id,
    name: 'name-$id',
    secret: 'secret-$id',
    profileIds: profileIds,
    createdAt: at,
  );
}

void main() {
  String login(String name) => 'login of $name';

  test('puts the passwords set for the machine first, then its login '
      'password, then the rest', () {
    final choices = passwordChoices(
      profileFixture(id: 'web', name: 'web-1', password: 'pw'),
      [
        saved('a'),
        saved('b', profileIds: ['web']),
      ],
      loginLabel: login,
    );
    expect(choices.map((choice) => choice.label), [
      'name-b',
      'login of web-1',
      'name-a',
    ]);
    expect(choices.first.linked, isTrue);
    expect(choices[1].secret, 'pw');
  });

  test('lists the saved password a machine signs in with once', () {
    final choices = passwordChoices(
      profileFixture(id: 'web', password: 'old', savedPasswordId: 'b'),
      [saved('a'), saved('b')],
      loginLabel: login,
    );
    expect(choices.map((choice) => choice.label), ['name-b', 'name-a']);
    expect(choices.first.linked, isTrue);
    expect(choices.first.secret, 'secret-b');
  });

  test('offers no login password for a machine signed in with a key', () {
    final choices = passwordChoices(
      profileFixture(authMethod: AuthMethod.privateKey, password: null),
      [saved('a')],
      loginLabel: login,
    );
    expect(choices.map((choice) => choice.label), ['name-a']);
  });

  test('names the machine by its placeholder in anonymize mode', () {
    final choices = passwordChoices(
      profileFixture(id: 'web', name: 'web-1', password: 'pw'),
      const [],
      loginLabel: login,
      anonymize: true,
    );
    expect(choices.single.label, isNot(contains('web-1')));
  });

  group('on a desktop', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await loadAppSettings();
    });

    final linux = TargetPlatformVariant.only(TargetPlatform.linux);

    Future<Object?> pickWithKeys(
      WidgetTester tester,
      List<LogicalKeyboardKey> keys,
    ) async {
      Object? picked = 'still open';
      await pumpTestApp(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async => picked = await pickPasswordToType(
                context,
                profile: profileFixture(id: 'web'),
                saved: [
                  saved('a'),
                  saved('b', profileIds: ['web']),
                ],
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      for (final key in keys) {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }
      return picked;
    }

    testWidgets('Enter types the first password listed', (tester) async {
      expect(
        await pickWithKeys(tester, [LogicalKeyboardKey.enter]),
        'secret-b',
      );
    }, variant: linux);

    testWidgets('the arrows move to another one', (tester) async {
      expect(
        await pickWithKeys(tester, [
          LogicalKeyboardKey.arrowDown,
          LogicalKeyboardKey.arrowDown,
          LogicalKeyboardKey.enter,
        ]),
        'secret-a',
      );
    }, variant: linux);
  });
}
