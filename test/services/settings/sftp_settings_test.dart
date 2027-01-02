import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/services/settings/sftp_settings.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await sftpFavoritesSetting.load();
    await sftpRecentFoldersSetting.load();
  });

  test('a star is kept for its own machine and taken away again', () async {
    await toggleSftpFavorite('a', '/srv');
    await toggleSftpFavorite('b', '/var/log');
    await toggleSftpFavorite('a', '/home/me/app');

    expect(sftpFoldersOf(sftpFavoritesSetting, 'a'), ['/srv', '/home/me/app']);
    expect(sftpFoldersOf(sftpFavoritesSetting, 'b'), ['/var/log']);

    await toggleSftpFavorite('a', '/srv');
    expect(sftpFoldersOf(sftpFavoritesSetting, 'a'), ['/home/me/app']);
  });

  test('a machine whose id begins with that of another is its own', () async {
    await toggleSftpFavorite('a', '/one');
    await toggleSftpFavorite('ab', '/two');

    expect(sftpFoldersOf(sftpFavoritesSetting, 'a'), ['/one']);
  });

  test('stars are still there after a restart', () async {
    await toggleSftpFavorite('a', '/srv');
    await sftpFavoritesSetting.load();

    expect(sftpFoldersOf(sftpFavoritesSetting, 'a'), ['/srv']);
  });

  test('recent folders are newest first, each once, and five', () async {
    await noteSftpFolder('b', '/other');
    for (final name in ['1', '2', '3', '4', '5', '6', '3']) {
      await noteSftpFolder('a', '/$name');
    }

    expect(sftpFoldersOf(sftpRecentFoldersSetting, 'a'), [
      '/3',
      '/6',
      '/5',
      '/4',
      '/2',
    ]);
    expect(sftpFoldersOf(sftpRecentFoldersSetting, 'b'), [
      '/other',
    ], reason: 'one machine does not push out the folders of another');
  });
}
