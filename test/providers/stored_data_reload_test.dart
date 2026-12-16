import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/models/saved_password.dart';
import 'package:termphin/providers/groups_provider.dart';
import 'package:termphin/providers/profiles_provider.dart';
import 'package:termphin/providers/saved_passwords_provider.dart';
import 'package:termphin/providers/snippets_provider.dart';
import 'package:termphin/providers/ssh_keys_provider.dart';
import 'package:termphin/providers/stored_data_reload.dart';
import 'package:termphin/services/storage/password_storage.dart';

import '../support/fakes.dart';

void main() {
  test('a reload after an import refreshes the keys too', () async {
    final container = ProviderContainer.test(
      overrides: [
        profileStorageProvider.overrideWithValue(FakeProfileStorage()),
        groupStorageProvider.overrideWithValue(FakeGroupStorage()),
        snippetStorageProvider.overrideWithValue(FakeSnippetStorage()),
        passwordStorageProvider.overrideWithValue(_NoPasswords()),
      ],
    );
    final before = container.read(sshKeysRevisionProvider);

    await reloadStoredData(container.read);

    expect(container.read(sshKeysRevisionProvider), before + 1);
  });
}

/// A store with nothing in it, so the test needs no platform storage.
class _NoPasswords implements PasswordStorage {
  @override
  Future<List<SavedPassword>> loadPasswords() async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
