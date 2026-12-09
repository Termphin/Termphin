import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:termphin/services/settings/setting.dart';

void main() {
  test('values the same by their entries are the same', () {
    expect(sameSettingValue(['a', 'b'], ['a', 'b']), isTrue);
    expect(sameSettingValue(['a', 'b'], ['b', 'a']), isFalse);
    expect(sameSettingValue({'a'}, {'a'}), isTrue);
    expect(sameSettingValue({'k': 1}, {'k': 1}), isTrue);
    expect(sameSettingValue(3, 3), isTrue);
    expect(sameSettingValue('x', 'y'), isFalse);
  });

  test('loading what is held tells nobody; loading a change does', () async {
    SharedPreferences.setMockInitialValues({
      'list': <String>['a'],
    });
    final setting = Setting<List<String>>(
      key: 'list',
      fallback: const [],
      read: (preferences) => preferences.getStringList('list') ?? const [],
      write: (preferences, value) => preferences.setStringList('list', value),
    );
    await setting.load();
    var told = 0;
    setting.addListener(() => told++);
    await setting.load();
    expect(told, 0);
    await (await SharedPreferences.getInstance()).setStringList('list', ['b']);
    await setting.load();
    expect(told, 1);
  });
}
