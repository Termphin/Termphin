import 'package:clock/clock.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/i18n/strings.g.dart';
import 'package:termphin/models/ssh_certificate.dart';
import 'package:termphin/models/ssh_key.dart';
import 'package:termphin/providers/anonymize_provider.dart';
import 'package:termphin/providers/profiles_provider.dart';
import 'package:termphin/providers/ssh_certificates_provider.dart';
import 'package:termphin/providers/ssh_keys_provider.dart';
import 'package:termphin/screens/keys/key_form_screen.dart';
import 'package:termphin/services/ssh/ssh_certificate_details.dart';
import 'package:termphin/widgets/keys/certificate_section.dart';
import 'package:termphin/widgets/keys/certificate_status.dart';

import '../../support/certificates.dart';
import '../../support/fake_file_picker.dart';
import '../../support/fakes.dart';
import '../../support/fixtures.dart';
import '../../support/platform_mocks.dart';
import '../../support/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final t = AppLocale.en.buildSync();
  late ClipboardMock clipboard;
  late FakeCertificateStorage certificates;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SharedPreferences.resetStatic();
    clipboard = ClipboardMock()..install();
    certificates = FakeCertificateStorage();
  });
  tearDown(() => clipboard.uninstall());

  final key = sshKeyFixture(
    name: 'acme',
    privateKeyPem: unencryptedEd25519Pem,
    publicKeyOpenSSH: certifiedPublicKey,
  );
  final other = sshKeyFixture(
    id: 'other',
    name: 'other',
    publicKeyOpenSSH: otherPublicKey,
  );

  Future<ProviderContainer> pump(
    WidgetTester tester,
    Widget home, {
    List<SshKey> keys = const [],
  }) async {
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final container = ProviderContainer.test(
      overrides: [
        sshKeyStorageProvider.overrideWithValue(_KeyStorage(keys)),
        certificateStorageProvider.overrideWithValue(certificates),
        profileStorageProvider.overrideWithValue(FakeProfileStorage([])),
      ],
    );
    await container.read(sshCertificatesProvider.future);
    await pumpTestApp(
      tester,
      home,
      container: container,
      size: const Size(590, 1400),
    );
    await tester.pumpAndSettle();
    return container;
  }

  Future<void> give(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.byKey(const ValueKey('addCertificate')));
    await tester.tap(find.byKey(const ValueKey('addCertificate')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('certificateField')),
      text,
    );
    await tester.pumpAndSettle();
  }

  bool canAdd(WidgetTester tester) =>
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('certificateAdd')))
          .onPressed !=
      null;

  Future<void> add(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('certificateAdd')));
    await tester.pumpAndSettle(const Duration(seconds: 1));
  }

  List<(String, String)> stored() => [
    for (final certificate in certificates.certificates)
      (certificate.keyId, certificate.line),
  ];

  testWidgets('a certificate file is read when more could be ticked', (
    tester,
  ) async {
    FilePickerPlatform.instance = FakeFilePicker([
      FakePickedFile('id-cert.pub', firstCertificate),
      FakePickedFile('id.pub', certifiedPublicKey),
    ]);
    await pump(tester, const KeyFormScreen(), keys: [other, key]);
    await tester.ensureVisible(find.byKey(const ValueKey('addCertificate')));
    await tester.tap(find.byKey(const ValueKey('addCertificate')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('certificateFile')));
    await tester.pumpAndSettle();

    expect(find.text(t.certificates.forKey(name: 'acme')), findsOneWidget);
    expect(canAdd(tester), isTrue);
  });

  testWidgets('from a new key it finds the stored key by itself', (
    tester,
  ) async {
    await pump(tester, const KeyFormScreen(), keys: [other, key]);

    await give(tester, firstCertificate);
    expect(find.text(t.certificates.forKey(name: 'acme')), findsOneWidget);
    await add(tester);

    expect(stored(), [('key-1', firstCertificate)]);
    expect(find.byType(KeyFormScreen), findsNothing);
  });

  testWidgets('choosing to import first does not keep the empty form open', (
    tester,
  ) async {
    await pump(tester, const KeyFormScreen(), keys: [key]);
    await tester.tap(find.byKey(const ValueKey('keyTypeOption:import')));
    await tester.pumpAndSettle();

    await give(tester, firstCertificate);
    await add(tester);

    expect(stored(), [('key-1', firstCertificate)]);
    expect(find.byType(KeyFormScreen), findsNothing);
  });

  testWidgets('one for no stored key is refused', (tester) async {
    await pump(tester, const KeyFormScreen(), keys: [other]);

    await give(tester, firstCertificate);

    expect(find.text(t.certificates.noKey), findsOneWidget);
    expect(canAdd(tester), isFalse);
  });

  testWidgets('one for another key is refused on a key\'s own screen', (
    tester,
  ) async {
    await pump(tester, KeyFormScreen(existing: other), keys: [other, key]);

    await give(tester, firstCertificate);

    expect(find.text(t.certificates.otherKey), findsOneWidget);
    expect(canAdd(tester), isFalse);
  });

  testWidgets('a public key is told apart from a certificate', (tester) async {
    await pump(tester, KeyFormScreen(existing: key), keys: [key]);

    await give(tester, certifiedPublicKey);

    expect(find.text(t.certificates.problemPublicKey), findsOneWidget);
    expect(canAdd(tester), isFalse);
  });

  testWidgets('is shown on the key, replaced from the clipboard, removed', (
    tester,
  ) async {
    await certificates.put(
      SshCertificate.forKey(
        key.id,
        SshCertificateDetails.parse(firstCertificate),
      ),
    );
    await pump(tester, KeyFormScreen(existing: key), keys: [key]);
    expect(find.text('anna@acme'), findsOneWidget);
    expect(find.text('deploy, root'), findsOneWidget);

    clipboard.text = '$renewedCertificate\n';
    await tester.tap(find.byKey(const ValueKey('replaceCertificate')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('certificatePaste')));
    await tester.pumpAndSettle();
    expect(find.text(t.certificates.replaces(name: 'acme')), findsOneWidget);
    await add(tester);
    expect(stored(), [('key-1', renewedCertificate)]);

    await tester.tap(find.byKey(const ValueKey('removeCertificate')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, t.common.remove));
    await tester.pumpAndSettle();
    expect(stored(), isEmpty);
    expect(find.byKey(const ValueKey('addCertificate')), findsOneWidget);
  });

  testWidgets('the name and principals hide with Anonymize', (tester) async {
    await certificates.put(
      SshCertificate.forKey(
        key.id,
        SshCertificateDetails.parse(firstCertificate),
      ),
    );
    final container = await pump(
      tester,
      KeyFormScreen(existing: key),
      keys: [key],
    );
    await container.read(anonymizeProvider.notifier).setEnabled(true);
    await tester.pumpAndSettle();

    expect(find.text('anna@acme'), findsNothing);
    expect(find.text('deploy, root'), findsNothing);
  });

  testWidgets('a row says how long is left, in words', (tester) async {
    Future<void> at(DateTime now, String expected) =>
        withClock(Clock.fixed(now), () async {
          await pump(
            tester,
            CertificateStatus(key: ValueKey(now), keyId: key.id),
          );
          expect(find.text(expected, findRichText: true), findsOneWidget);
        });
    await certificates.put(
      SshCertificate.forKey(
        key.id,
        SshCertificateDetails.parse(firstCertificate),
      ),
    );

    await at(DateTime.utc(2026, 1, 1), 'Certificate, 90 days left');
    await at(DateTime.utc(2026, 3, 31, 18), 'Certificate, 6 hours left');
    await at(DateTime.utc(2026, 3, 31, 23, 59), 'Certificate, 1 minute left');
    await at(DateTime.utc(2026, 4, 2), t.certificates.statusExpired);
    await at(DateTime.utc(2025, 4, 2), t.certificates.statusNotYet);
  });

  testWidgets('a row on screen follows the time to the end', (tester) async {
    var now = DateTime.utc(2026, 3, 31, 23, 58, 30);
    await certificates.put(
      SshCertificate.forKey(
        key.id,
        SshCertificateDetails.parse(firstCertificate),
      ),
    );
    await withClock(Clock(() => now), () async {
      Future<void> after(Duration time, String expected) async {
        now = now.add(time);
        await tester.pump(time);
        expect(find.text(expected, findRichText: true), findsOneWidget);
      }

      await pump(tester, CertificateStatus(keyId: key.id));
      await after(Duration.zero, 'Certificate, 1 minute left');
      await after(const Duration(seconds: 70), 'Certificate, 1 minute left');
      await after(const Duration(seconds: 20), t.certificates.statusExpired);
    });
  });

  testWidgets('a certificate on screen expires in front of you', (
    tester,
  ) async {
    var now = DateTime.utc(2026, 3, 31, 23, 59, 50);
    await withClock(Clock(() => now), () async {
      await pump(
        tester,
        CertificateCard(details: SshCertificateDetails.parse(firstCertificate)),
      );
      expect(find.text(t.certificates.validUntil), findsOneWidget);
      now = now.add(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 10));
      expect(find.text(t.certificates.expired), findsOneWidget);
    });
  });

  Future<void> import(WidgetTester tester, String certificate) async {
    await pump(tester, const KeyFormScreen());
    await tester.tap(find.byKey(const ValueKey('keyTypeOption:import')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('keyNameField')), 'acme');
    await tester.enterText(
      find.byKey(const ValueKey('keyPemField')),
      unencryptedEd25519Pem,
    );
    await tester.pumpAndSettle();
    await give(tester, certificate);
    expect(find.text(t.certificates.waitsForKey), findsOneWidget);
    await add(tester);
    expect(stored(), isEmpty);
    await tester.tap(find.widgetWithText(TextButton, t.common.save));
    await tester.pumpAndSettle(const Duration(seconds: 1));
  }

  testWidgets('an imported key takes its certificate along', (tester) async {
    await import(tester, firstCertificate);

    expect(stored().single.$2, firstCertificate);
  });

  testWidgets('an imported key does not take another\'s', (tester) async {
    await import(tester, rsaCertificate);

    expect(stored(), isEmpty);
    expect(find.byType(KeyFormScreen), findsNothing);
  });
}

/// Imports every key as the one the certificates are for.
class _KeyStorage extends FakeSshKeyStorage {
  _KeyStorage(super.keys);

  @override
  Future<SshKey> importFromPem(
    String name,
    String pem, {
    required String group,
    String? passphrase,
  }) async {
    final imported = await super.importFromPem(
      name,
      pem,
      group: group,
      passphrase: passphrase,
    );
    return imported.copyWith(publicKeyOpenSSH: certifiedPublicKey);
  }
}
