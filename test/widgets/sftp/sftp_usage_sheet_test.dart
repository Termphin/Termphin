import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:termphin/services/sftp/remote_file_commands.dart';
import 'package:termphin/services/sftp/sftp_remote_ops.dart';
import 'package:termphin/services/sftp/sftp_service.dart';
import 'package:termphin/widgets/sftp/sftp_usage_sheet.dart';

import '../../support/sftp_fakes.dart';
import '../../support/test_app.dart';

const _gb = 1024 * 1024;

void main() {
  late FakeSftpSshClient client;

  setUp(() {
    client = FakeSftpSshClient(
      FakeSftpClient(
        FakeSftpTree({
          '/srv': [sftpFile('a', size: 2048)],
        }),
      ),
      onCommand: (command) => (
        exitCode: 0,
        stdout: command.contains(execProbeMarker)
            ? execProbeMarker
            : command == folderSizeCommand('/srv')
            ? '${5 * _gb}\t/srv\n'
            : command.contains('df -kP')
            ? 'Filesystem 1024-blocks Used Available Capacity Mounted on\n'
                  '/dev/sda1 ${100 * _gb} ${90 * _gb} ${10 * _gb} 90% /\n'
            : '',
        stderr: '',
      ),
    );
  });

  Future<void> show(WidgetTester tester, String path) async {
    await pumpTestApp(
      tester,
      Scaffold(
        body: SftpUsageSheet(sftp: SftpService(client), path: path),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('shows the disk and the folder', (tester) async {
    await show(tester, '/srv');
    expect(find.text('10.00 GB free'), findsOneWidget);
    expect(find.text('90.00 GB of 100.00 GB used'), findsOneWidget);
    expect(find.text('90%'), findsOneWidget);
    expect(find.text('/srv'), findsOneWidget);
    expect(find.text('5.00 GB'), findsOneWidget);
  });

  testWidgets('does not count the whole disk again', (tester) async {
    await show(tester, '/');
    expect(find.text('10.00 GB free'), findsOneWidget);
    expect(find.text('/'), findsOneWidget);
    expect(client.commands.where((c) => c.contains('du -sk')), isEmpty);
  });

  testWidgets('closing it stops the counting', (tester) async {
    final counting = FakeRunningSession();
    client.onExecute = (command) =>
        command == folderSizeCommand('/srv') ? counting : null;
    await show(tester, '/srv');
    expect(find.text('10.00 GB free'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(counting.stopped, isTrue);
  });

  testWidgets('a server without a shell still tells of the folder', (
    tester,
  ) async {
    client.onCommand = (_) => (exitCode: 1, stdout: '', stderr: 'sftp only');
    await show(tester, '/srv');
    expect(find.textContaining('does not say'), findsOneWidget);
    expect(find.text('2.0 KB'), findsOneWidget);
  });
}
