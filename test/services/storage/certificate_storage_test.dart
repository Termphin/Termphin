import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/models/ssh_certificate.dart';
import 'package:termphin/services/backup/export_service.dart';
import 'package:termphin/services/ssh/ssh_certificate_details.dart';
import 'package:termphin/services/storage/certificate_storage.dart';
import 'package:termphin/services/storage/ssh_key_storage.dart';
import 'package:termphin/services/sync/storage_sync_local.dart';
import 'package:termphin/services/sync/sync_engine.dart';

import '../../support/certificates.dart';
import '../../support/fixtures.dart';
import '../../support/secure_storage_channel.dart';

void main() {
  final storage = CertificateStorage();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    mockSecureStorage();
  });

  SshCertificate certificate(String line, {String keyId = 'key-1'}) =>
      SshCertificate.forKey(keyId, SshCertificateDetails.parse(line));

  Future<List<String>> lines() async => [
    for (final certificate in await storage.loadCertificates())
      certificate.line,
  ];

  test('a renewed one replaces its authority\'s, another\'s stays', () async {
    await storage.put(certificate(firstCertificate));
    await storage.put(certificate(stagingCertificate));
    await storage.put(certificate(renewedCertificate));

    expect(
      await lines(),
      unorderedEquals([renewedCertificate, stagingCertificate]),
    );
  });

  test('deleting a key deletes its certificates alone', () async {
    await SshKeyStorage().saveKeys([sshKeyFixture()]);
    await storage.put(certificate(firstCertificate));
    await storage.put(certificate(rsaCertificate, keyId: 'key-2'));

    await SshKeyStorage().deleteKey('key-1');

    expect(await lines(), [rsaCertificate]);
  });

  test('one this version cannot read is kept', () async {
    final unknown = SshCertificate(
      id: 'x',
      keyId: 'key-1',
      line: 'future-cert-v02 AAAA',
      updatedAt: DateTime.utc(2026),
    );
    await storage.put(unknown);
    await storage.put(certificate(firstCertificate));

    expect(await lines(), contains(unknown.line));
    expect(unknown.details, isNull);
    expect(longestCertificate([unknown]), isNull);
  });

  test('they sync as records apps from before them cannot open', () async {
    await storage.put(certificate(firstCertificate));
    final local = StorageSyncLocal();

    final record = (await local.readAll()).singleWhere(
      (record) => record.kind == SyncKind.certificate,
    );
    expect(kSyncKindsEveryAppKnows, isNot(contains(record.kind)));
    expect(local.stores(record.kind), isTrue);

    await local.delete(record.kind, record.id);
    expect(await lines(), isEmpty);
    await local.upsert(record);
    expect(await lines(), [firstCertificate]);
    final again = (await local.readAll()).singleWhere(
      (record) => record.kind == SyncKind.certificate,
    );
    expect(again.hash, record.hash);
  });

  group('backup', () {
    Future<String> backup() async {
      await SshKeyStorage().saveKeys([sshKeyFixture()]);
      await storage.put(certificate(firstCertificate));
      await storage.put(certificate(rsaCertificate, keyId: 'gone'));
      return ExportService().exportToJson(const ExportOptions());
    }

    test('carries them with their keys', () async {
      final json = await backup();
      SharedPreferences.setMockInitialValues({});
      mockSecureStorage();

      final result = await ExportService().importFromJson(
        json,
        const ImportOptions(),
      );

      expect(await lines(), [firstCertificate]);
      expect(result.certificates.added, 1);
      expect(result.certificates.skipped, 1);
    });

    test('leaves them out with the keys', () async {
      final json = await backup();
      SharedPreferences.setMockInitialValues({});
      mockSecureStorage();

      await ExportService().importFromJson(
        json,
        const ImportOptions(sshKeyIds: {}),
      );
      await ExportService().importFromJson(
        json,
        const ImportOptions(mergeSshKeys: false),
      );
      expect(await lines(), isEmpty);

      final without = await ExportService().exportToJson(
        const ExportOptions(includeSshKeys: false),
      );
      expect(without, isNot(contains('certificates')));
    });

    test('keeps the one here unless told to replace', () async {
      final json = await backup();
      await storage.put(certificate(renewedCertificate));

      await ExportService().importFromJson(json, const ImportOptions());
      expect(await lines(), contains(renewedCertificate));

      await ExportService().importFromJson(
        json,
        const ImportOptions(conflicts: ImportConflicts.replace),
      );
      expect(await lines(), isNot(contains(renewedCertificate)));
    });
  });
}
