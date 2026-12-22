import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/services/account/account_service.dart';
import 'package:termphin/services/pro/pro_service.dart';

import '../../support/fake_account_backend.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final pro = ProService.instance;
  late _SlowBackend backend;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    backend = _SlowBackend();
    AccountService.backendOverride = () => backend;
    AccountService.instance.resetForTest();
  });

  tearDown(() async {
    AccountService.backendOverride = null;
    AccountService.instance.resetForTest();
    await pro.signedOut();
  });

  test('signing in unsettles Pro until it is known for that account', () async {
    await pro.refresh();
    expect(pro.settled.value, isTrue);

    await AccountService.instance.signInWithGoogle();
    final asking = pro.refresh();
    expect(pro.settled.value, isFalse);

    await asking;
    expect(pro.settled.value, isTrue);
  });

  test('an answer about one account settles nothing for the next', () async {
    await AccountService.instance.signInWithGoogle();
    final token = Completer<AccountToken?>();
    backend.token = token.future;
    final before = pro.refresh();

    await AccountService.instance.signInWithGitHub();
    token.complete(null);
    await before;
    expect(pro.settled.value, isFalse);

    backend.token = null;
    await pro.refresh();
    expect(pro.settled.value, isTrue);
  });

  test('nobody signed in is not asked about in the store', () async {
    expect(await pro.trialDays(), isNull);
  });
}

/// Hands out [token] when it is set, whenever that completes.
class _SlowBackend extends FakeAccountBackend {
  Future<AccountToken?>? token;

  @override
  Future<AccountToken?> idToken({bool force = false}) =>
      token ?? super.idToken(force: force);
}
