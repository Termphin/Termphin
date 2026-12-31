import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/screens/tunnels/tunnel_page_screen.dart';

void main() {
  PageLink linkFor(String url) => pageLinkFor(Uri.parse(url));

  test('plain http loads from this device alone', () {
    expect(linkFor('http://localhost:3000/login'), PageLink.here);
    expect(linkFor('http://127.0.0.1:3000/'), PageLink.here);
    expect(linkFor('http://192.168.1.4/'), PageLink.outside);
    expect(linkFor('http://localhost.example.com/'), PageLink.outside);
    expect(linkFor('http://localhost@example.com/'), PageLink.outside);
  });

  test('a sign-in on another site comes back to the page', () {
    expect(linkFor('https://accounts.example.com/oauth'), PageLink.here);
  });

  test('what belongs to another app is handed over', () {
    expect(linkFor('mailto:admin@example.com'), PageLink.outside);
    expect(linkFor('ssh://nas.local'), PageLink.outside);
    expect(linkFor('file:///etc/hosts'), PageLink.outside);
  });

  test('a phone opens the page in the app, a desktop in the browser', () {
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    for (final (platform, inApp) in [
      (TargetPlatform.android, true),
      (TargetPlatform.iOS, true),
      (TargetPlatform.macOS, false),
      (TargetPlatform.windows, false),
      (TargetPlatform.linux, false),
    ]) {
      debugDefaultTargetPlatformOverride = platform;
      expect(tunnelPagesOpenInApp, inApp, reason: '$platform');
    }
  });
}
