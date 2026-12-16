import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/models/saved_password.dart';
import 'package:termphin/models/ssh_profile.dart';
import 'package:termphin/widgets/terminal/password_picker_sheet.dart';

import '../../support/fixtures.dart';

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
}
