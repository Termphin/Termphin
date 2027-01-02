import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/i18n/strings.g.dart';
import 'package:termphin/services/settings/anonymize_setting.dart';
import 'package:termphin/services/sftp/sftp_remote_ops.dart';
import 'package:termphin/services/sftp/sftp_service.dart';
import 'package:termphin/widgets/sftp/sftp_details_sheet.dart';

import '../../support/sftp_fakes.dart';
import '../../support/test_app.dart';

/// A server that keeps the permissions it is given.
class _Client extends FakeSftpClient {
  _Client(super.tree, {this.refuses = false});

  final bool refuses;
  final given = <String, int>{};

  @override
  Future<void> setStat(String path, SftpFileAttrs attrs) async {
    if (refuses) {
      throw SftpStatusError(SftpStatusCode.permissionDenied, 'no');
    }
    given[path] = attrs.mode!.value;
  }
}

SftpName _deploy() => SftpName(
  filename: 'deploy',
  longname: '-rwxr-x---    1 alice    staff        2048 Jan 01 12:00 deploy',
  attr: SftpFileAttrs(
    mode: const SftpFileMode.value((1 << 15) + 488),
    size: 2048,
    userID: 1000,
    groupID: 50,
    modifyTime: DateTime(2024, 3, 5, 9, 7, 1).millisecondsSinceEpoch ~/ 1000,
  ),
);

void main() {
  final p = t.sftp.properties;
  late FakeSftpTree tree;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    tree = FakeSftpTree({
      '/srv': [_deploy(), sftpDir('docs')],
      '/srv/docs': [sftpFile('a.txt', size: 1000)],
    });
  });

  Future<_Client> show(
    WidgetTester tester,
    String path, {
    bool folder = false,
    bool refuses = false,
    FakeCommandResult Function(String command)? onCommand,
  }) async {
    final client = _Client(tree, refuses: refuses);
    await pumpTestApp(
      tester,
      Scaffold(
        body: SftpDetailsSheet(
          sftp: SftpService(FakeSftpSshClient(client, onCommand: onCommand)),
          path: path,
          isFolder: folder,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return client;
  }

  testWidgets('tells all there is about a file', (tester) async {
    await show(tester, '/srv/deploy');

    expect(find.text('2.0 KB'), findsOneWidget);
    expect(find.text('5 Mar 2024, 09:07:01'), findsOneWidget);
    expect(find.text('alice'), findsOneWidget);
    expect(find.text('staff'), findsOneWidget);
    expect(find.textContaining('750'), findsOneWidget);
    expect(find.text(p.applyInside), findsNothing);
  });

  testWidgets('hides who owns it while names are hidden', (tester) async {
    await anonymizeSetting.set(true);
    addTearDown(() => anonymizeSetting.set(false));
    await show(tester, '/srv/deploy');

    expect(find.text('alice'), findsNothing);
    expect(find.text('1000'), findsOneWidget);
    expect(find.text('50'), findsOneWidget);
  });

  testWidgets('changes one permission and leaves the others', (tester) async {
    final client = await show(tester, '/srv/deploy');
    final save = find.widgetWithText(FilledButton, p.save);
    expect(tester.widget<FilledButton>(save).onPressed, isNull);

    await tester.tap(find.byType(Checkbox).last);
    await tester.pumpAndSettle();
    expect(find.textContaining('751'), findsOneWidget);
    await tester.tap(save);
    await tester.pump();

    expect(client.given, {'/srv/deploy': 489});
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('says why they could not be changed, and stays', (tester) async {
    await show(tester, '/srv/deploy', refuses: true);
    await tester.tap(find.byType(Checkbox).last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, p.save));
    await tester.pumpAndSettle();

    expect(find.byType(SftpDetailsSheet), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, p.save))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('adds up a folder, and reaches inside where commands run', (
    tester,
  ) async {
    final commands = <String>[];
    await show(
      tester,
      '/srv/docs',
      folder: true,
      onCommand: (command) {
        commands.add(command);
        return (
          exitCode: 0,
          stdout: command.contains(execProbeMarker) ? execProbeMarker : '3\t.',
          stderr: '',
        );
      },
    );
    expect(find.text('3.0 KB'), findsOneWidget);

    await tester.tap(find.text(p.applyInside));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, p.save));
    await tester.pump();
    await tester.pump();

    expect(commands.last, contains('chmod'));
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('adds a folder up itself where nothing runs', (tester) async {
    await show(
      tester,
      '/srv/docs',
      folder: true,
      onCommand: (_) => (exitCode: 1, stdout: '', stderr: 'sftp only'),
    );

    expect(find.text('1000 B'), findsOneWidget);
    expect(find.text(p.applyInside), findsNothing);
  });
}
