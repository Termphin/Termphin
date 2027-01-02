import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:termphin/providers/transfer_queue_provider.dart';
import 'package:termphin/services/sftp/transfer_queue.dart';
import 'package:termphin/widgets/sftp/close_transfers.dart';

import '../../support/test_app.dart';

void main() {
  testWidgets('a tab with transfers asks before it closes over them', (
    tester,
  ) async {
    late TransferQueue queue;
    final answers = <bool>[];
    await pumpTestApp(
      tester,
      Scaffold(
        body: Consumer(
          builder: (context, ref, _) {
            queue = ref.watch(transferQueueProvider('tab'));
            return TextButton(
              onPressed: () async => answers.add(
                await confirmCloseOverTransfers(context, ref, 'tab'),
              ),
              child: const Text('close'),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('close'));
    await tester.pumpAndSettle();
    expect(answers, [true], reason: 'nothing to lose, nothing to ask');

    for (var i = 0; i < 2; i++) {
      unawaited(
        queue
            .add(
              kind: TransferJobKind.upload,
              label: 'backup.tar',
              run: (job) => job.cancel.race(Completer<void>().future),
            )
            .then((_) {}, onError: (_) {}),
      );
    }
    await tester.tap(find.text('close'));
    await tester.pumpAndSettle();
    expect(answers, hasLength(1));
    expect(find.textContaining('2 transfers'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(answers, [true, false]);

    await tester.tap(find.text('close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Close and stop'));
    await tester.pumpAndSettle();
    expect(answers, [true, false, true]);
  });
}
