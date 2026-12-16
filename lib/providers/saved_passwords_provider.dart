import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/saved_password.dart';
import '../services/storage/group_storage.dart';
import '../services/storage/password_storage.dart';

final passwordStorageProvider = Provider<PasswordStorage>((ref) {
  return PasswordStorage();
});

final savedPasswordsProvider =
    AsyncNotifierProvider<SavedPasswordsNotifier, List<SavedPassword>>(
      SavedPasswordsNotifier.new,
    );

/// Storage is asynchronous, so the list starts as loading and every change
/// is persisted before the state is replaced with what was stored.
class SavedPasswordsNotifier extends AsyncNotifier<List<SavedPassword>> {
  late final PasswordStorage _storage;

  @override
  Future<List<SavedPassword>> build() {
    _storage = ref.read(passwordStorageProvider);
    return _storage.loadPasswords();
  }

  Future<SavedPassword> add({
    required String name,
    required String secret,
    List<String> profileIds = const [],
    String group = GroupStorage.defaultGroup,
  }) async {
    final password = SavedPassword.create(
      name: name.trim(),
      secret: secret,
      profileIds: profileIds,
      group: group,
    );
    await _storage.addPassword(password);
    await _reload();
    return password;
  }

  /// Saves [password] as changed now, whatever its updatedAt was.
  Future<void> edit(SavedPassword password) async {
    await _storage.updatePassword(
      password.copyWith(updatedAt: DateTime.now().toUtc()),
    );
    await _reload();
  }

  Future<void> remove(String id) async {
    await _storage.deletePassword(id);
    await _reload();
  }

  /// Reads the passwords back from storage, after a backup import wrote
  /// them there.
  Future<void> reload() => _reload();

  Future<void> _reload() async {
    final passwords = await _storage.loadPasswords();
    if (!ref.mounted) return;
    state = AsyncData(passwords);
  }
}
