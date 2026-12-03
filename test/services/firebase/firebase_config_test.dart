import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/services/firebase/firebase_config.dart';

void main() {
  const ios = FirebaseDefines(
    projectId: 'project',
    senderId: '123',
    iosApiKey: 'key',
    iosAppId: '1:123:ios:abc',
    iosBundleId: 'dev.example.app',
    iosClientId: '123-xyz.apps.googleusercontent.com',
  );

  test('iOS carries its OAuth client, the scheme a GitHub sign-in returns '
      'through', () {
    final options = FirebaseConfig.optionsFor(
      TargetPlatform.iOS,
      debug: false,
      defines: ios,
    );
    expect(options?.iosClientId, '123-xyz.apps.googleusercontent.com');
  });

  test('a build without the iOS client leaves it out rather than empty', () {
    const defines = FirebaseDefines(
      projectId: 'project',
      senderId: '123',
      iosApiKey: 'key',
      iosAppId: '1:123:ios:abc',
      iosClientId: '',
    );
    final options = FirebaseConfig.optionsFor(
      TargetPlatform.iOS,
      debug: false,
      defines: defines,
    );
    expect(options, isNotNull);
    expect(options!.iosClientId, isNull);
  });
}
