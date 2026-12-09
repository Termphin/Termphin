import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/services/realtime/presence_keys.dart';
import 'package:termphin/services/settings/app_settings.dart';
import 'package:termphin/services/settings/toolbar_layout.dart';
import 'package:termphin/services/sync/storage_sync_local.dart';
import 'package:termphin/services/sync/sync_coordinator.dart';
import 'package:termphin/services/sync/sync_crypto.dart';
import 'package:termphin/services/sync/sync_service.dart';

import '../../support/fake_master_key_store.dart';
import '../../support/secure_storage_channel.dart';
import '../../support/sync_fakes.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    mockSecureStorage();
    await loadAppSettings();
  });

  test(
    'a device left alone with sync on settles after a sync and then never syncs '
    'again by itself, with the real stores and settings',
    () async {
      await toolbarSettings.customKeys.set(['ctrl+a', 'ctrl+b']);
      final presence = PresenceKeyStore(
        cipher: cipherFixture(store: FakeMasterKeyStore()),
      );
      final cloud = FakeSyncCloud()
        ..meta = SyncMeta(
          salt: Uint8List(16),
          iterations: kSyncKdfIterations,
          check: SyncKey(Uint8List(32)).sealCheck('u1'),
        );
      final vault = FakeSyncVault()..keys['u1'] = Uint8List(32);
      final service = SyncService(
        cloud: cloud,
        vault: vault,
        local: StorageSyncLocal(presence: presence),
        uid: () => 'u1',
      );
      final coordinator = SyncCoordinator(
        service: service,
        reload: () async {},
        localDelay: const Duration(milliseconds: 20),
        remoteDelay: const Duration(milliseconds: 20),
        minGap: Duration.zero,
      );
      addTearDown(coordinator.dispose);
      final local = syncedLocalChanges(presence: presence);
      local.addListener(coordinator.localChanged);
      addTearDown(() => local.removeListener(coordinator.localChanged));

      await coordinator.start();
      await Future<void>.delayed(const Duration(milliseconds: 500));
      final settled = cloud.fetches;
      await Future<void>.delayed(const Duration(milliseconds: 1500));

      expect(settled, lessThanOrEqualTo(2));
      expect(cloud.fetches, settled);
    },
  );
}
