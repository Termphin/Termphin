import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/models/saved_password.dart';

void main() {
  test('survives a JSON round trip', () {
    final password = SavedPassword(
      id: 'pw-1',
      name: 'Office sudo',
      secret: 'hunter2',
      profileIds: const ['machine-a', 'machine-b'],
      createdAt: DateTime.utc(2026, 1, 2, 3, 4, 5),
      updatedAt: DateTime.utc(2026, 2, 3, 4, 5, 6),
    );

    final decoded = SavedPassword.fromJson(password.toJson());

    expect(decoded.id, 'pw-1');
    expect(decoded.name, 'Office sudo');
    expect(decoded.secret, 'hunter2');
    expect(decoded.profileIds, ['machine-a', 'machine-b']);
    expect(decoded.createdAt, DateTime.utc(2026, 1, 2, 3, 4, 5));
    expect(decoded.updatedAt, DateTime.utc(2026, 2, 3, 4, 5, 6));
  });

  test('writes dates as UTC ISO-8601', () {
    final password = SavedPassword(
      id: 'pw-1',
      name: 'Name',
      secret: 'secret',
      createdAt: DateTime.utc(2026, 1, 2, 3, 4, 5),
    );

    final json = password.toJson();

    expect(json['createdAt'], '2026-01-02T03:04:05.000Z');
    expect(json['updatedAt'], '2026-01-02T03:04:05.000Z');
    expect(json['profileIds'], isEmpty);
  });

  test('tolerates missing profileIds and dates', () {
    final password = SavedPassword.fromJson({
      'id': 'pw-1',
      'name': 'Name',
      'secret': 'secret',
    });

    expect(password.profileIds, isEmpty);
    expect(
      password.createdAt,
      DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
    expect(password.updatedAt, password.createdAt);
  });

  test('a missing updatedAt reads as createdAt', () {
    final password = SavedPassword.fromJson({
      'id': 'pw-1',
      'name': 'Name',
      'secret': 'secret',
      'createdAt': '2026-01-02T03:04:05.000Z',
    });

    expect(password.updatedAt, DateTime.utc(2026, 1, 2, 3, 4, 5));
  });

  test('create gives a fresh id and equal timestamps', () {
    final first = SavedPassword.create(name: 'A', secret: 'a');
    final second = SavedPassword.create(name: 'B', secret: 'b');

    expect(first.id, isNot(second.id));
    expect(first.profileIds, isEmpty);
    expect(first.updatedAt, first.createdAt);
    expect(first.createdAt.isUtc, isTrue);
  });

  test('copyWith keeps the id and creation time', () {
    final original = SavedPassword.create(name: 'A', secret: 'a');

    final changed = original.copyWith(name: 'B', profileIds: const ['m']);

    expect(changed.id, original.id);
    expect(changed.createdAt, original.createdAt);
    expect(changed.name, 'B');
    expect(changed.secret, 'a');
    expect(changed.profileIds, ['m']);
  });
}
