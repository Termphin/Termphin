import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/i18n/strings.g.dart';
import 'package:termphin/models/saved_password.dart';
import 'package:termphin/models/ssh_key.dart';
import 'package:termphin/models/ssh_profile.dart';
import 'package:termphin/providers/profiles_provider.dart';
import 'package:termphin/providers/saved_passwords_provider.dart';
import 'package:termphin/providers/ssh_keys_provider.dart';
import 'package:termphin/services/security/lock_service.dart';
import 'package:termphin/services/sftp/cancel_token.dart';
import 'package:termphin/services/ssh/authorized_keys.dart';
import 'package:termphin/widgets/keys/copy_key_sheet.dart';

import '../../support/fakes.dart';
import '../../support/fixtures.dart';
import '../../support/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final t = AppLocale.en.buildSync();
  final key = sshKeyFixture(id: 'new', name: 'New key');
  final other = sshKeyFixture(id: 'old', name: 'Old key');

  late List<SshProfile> signIns;
  late Future<KeyCopyResult> Function(CancelToken? cancel) answer;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SharedPreferences.resetStatic();
    LockService.instance.forgetPasswordConfirmation();
    signIns = [];
    answer = (_) async =>
        (outcome: KeyCopyOutcome.added, check: KeyCheck.works);
  });

  Future<FakeProfileStorage> pump(
    WidgetTester tester, {
    SshProfile? machine,
    SshProfile? login,
    List<SshProfile> profiles = const [],
    List<SshKey>? keys,
    List<SavedPassword> saved = const [],
  }) async {
    final storage = FakeProfileStorage(profiles);
    final container = ProviderContainer.test(
      overrides: [
        profileStorageProvider.overrideWithValue(storage),
        sshKeyStorageProvider.overrideWithValue(
          FakeSshKeyStorage(keys ?? [key, other]),
        ),
        passwordStorageProvider.overrideWithValue(FakePasswordStorage(saved)),
        keyCopyProvider.overrideWithValue((
          signIn,
          sshKey, {
          passphrase,
          cancel,
        }) {
          expect(sshKey.id, key.id);
          signIns.add(signIn);
          return answer(cancel);
        }),
      ],
    );
    await container.read(profilesProvider.notifier).loadProfiles();
    await container.read(savedPasswordsProvider.future);
    await pumpTestApp(
      tester,
      Scaffold(
        body: CopyKeySheet(sshKey: key, machine: machine, login: login),
      ),
      container: container,
    );
    await tester.pumpAndSettle();
    return storage;
  }

  final copyButton = find.widgetWithText(
    FilledButton,
    t.keys.copyToServerAction,
  );
  bool canCopy(WidgetTester tester) =>
      tester.widget<FilledButton>(copyButton).enabled;

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  final withPassword = profileFixture(
    id: 'web',
    name: 'web',
    authMethod: AuthMethod.password,
    password: 'own-secret',
  );
  final withThisKey = profileFixture(
    id: 'web',
    name: 'web',
    authMethod: AuthMethod.privateKey,
    sshKeyId: 'new',
  );

  testWidgets('signs in the way the picked machine does', (tester) async {
    await pump(tester, profiles: [withPassword]);
    expect(canCopy(tester), isFalse);

    await tap(tester, find.text(t.keys.copyToServerPickMachine));
    expect(find.text(t.profileForm.jumpHostNone), findsNothing);
    await tap(tester, find.text('web'));
    await tap(tester, copyButton);

    expect(signIns.single.password, 'own-secret');
    expect(
      find.text('${t.keys.copyToServerAdded} ${t.keys.copyToServerWorks}'),
      findsOneWidget,
    );
    expect(find.text(t.common.done), findsOneWidget);
  });

  testWidgets('a machine set to use this very key is signed in to with a '
      'password, which is not stored', (tester) async {
    final storage = await pump(
      tester,
      machine: withThisKey,
      profiles: [withThisKey],
    );
    expect(find.text(t.keys.copyToServerOwn), findsNothing);
    expect(canCopy(tester), isFalse);

    await tester.enterText(find.byType(TextFormField), 'typed');
    await tester.pump();
    await tap(tester, copyButton);

    expect(signIns.single.authMethod, AuthMethod.password);
    expect(signIns.single.password, 'typed');
    expect(signIns.single.sshKeyId, isNull);
    final stored = (await storage.loadProfiles()).single;
    expect(stored.toJson(), withThisKey.toJson());
  });

  testWidgets('a machine being switched to the key still has its old login', (
    tester,
  ) async {
    await pump(tester, machine: withThisKey, login: withPassword);
    expect(find.text(t.keys.copyToServerOwn), findsOneWidget);

    await tap(tester, copyButton);

    expect(signIns.single.password, 'own-secret');
  });

  testWidgets('with a saved password', (tester) async {
    await pump(
      tester,
      machine: withThisKey,
      saved: [
        SavedPassword(
          id: 'p',
          name: 'Office',
          secret: 'office-secret',
          createdAt: DateTime(2026),
        ),
      ],
    );
    await tap(tester, find.text(t.passwords.useSaved));
    await tap(tester, find.text('Office'));
    await tap(tester, copyButton);

    expect(signIns.single.password, 'office-secret');
    expect(signIns.single.savedPasswordId, isNull);
  });

  testWidgets('with another key', (tester) async {
    await pump(tester, machine: withThisKey);
    await tap(tester, find.text(t.keys.copyToServerOtherKey));
    expect(find.text('New key'), findsNothing);
    expect(canCopy(tester), isFalse);

    await tap(tester, find.text('Old key'));
    await tap(tester, copyButton);

    expect(signIns.single.authMethod, AuthMethod.privateKey);
    expect(signIns.single.sshKeyId, 'old');
  });

  testWidgets('offers no other key when there is none', (tester) async {
    await pump(tester, machine: withThisKey, keys: [key]);

    expect(find.text(t.keys.copyToServerOtherKey), findsNothing);
  });

  testWidgets('says why it did not work, and can be tried again', (
    tester,
  ) async {
    answer = (_) async =>
        throw const KeyCopyException(KeyCopyFailure.failed, 'Disk full');
    await pump(tester, machine: withPassword);
    await tap(tester, copyButton);

    expect(find.textContaining('Disk full'), findsOneWidget);
    expect(canCopy(tester), isTrue);
  });

  testWidgets('says when the key was copied but not let in', (tester) async {
    answer = (_) async =>
        (outcome: KeyCopyOutcome.alreadyThere, check: KeyCheck.refused);
    await pump(tester, machine: withPassword);
    await tap(tester, copyButton);

    expect(find.textContaining(t.keys.copyToServerRefused), findsOneWidget);
  });

  testWidgets('closing the sheet gives up on the copy', (tester) async {
    CancelToken? running;
    answer = (cancel) {
      running = cancel;
      return Completer<KeyCopyResult>().future;
    };
    await pump(tester, machine: withPassword);
    await tester.tap(copyButton);
    await tester.pump();
    expect(find.text(t.keys.copyToServerCopying), findsOneWidget);

    await tester.pumpWidget(const SizedBox());

    expect(running!.isCancelled, isTrue);
  });
}
