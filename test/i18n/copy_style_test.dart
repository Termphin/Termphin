import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The app's words are written by many hands over time, so what they have in
/// common is checked here rather than remembered.
void main() {
  final strings = <String, String>{};
  void collect(Map<String, dynamic> node, String path) {
    for (final MapEntry(:key, :value) in node.entries) {
      if (value is Map<String, dynamic>) collect(value, '$path$key.');
      if (value is String) strings['$path$key'] = value;
    }
  }

  collect(
    jsonDecode(File('lib/i18n/strings_en.i18n.json').readAsStringSync())
        as Map<String, dynamic>,
    '',
  );

  List<String> matching(Pattern pattern, {Set<String> except = const {}}) => [
    for (final MapEntry(:key, :value) in strings.entries)
      if (value.contains(pattern) && !except.contains(key)) '$key: $value',
  ];

  test('an ellipsis is one character', () {
    expect(matching('...', except: {'keys.privateKeyHint'}), isEmpty);
  });

  test('a dash is a plain one', () {
    expect(matching('\u2014'), isEmpty);
  });

  test('a count picks its word instead of hedging with (s)', () {
    expect(matching('(s)'), isEmpty);
  });

  test('a saved machine is a machine, not a profile', () {
    expect(matching(RegExp(r'\bprofiles?\b', caseSensitive: false)), isEmpty);
  });

  test('color is spelled one way', () {
    expect(
      matching(
        RegExp('colour', caseSensitive: false),
        except: {
          'settings.searchKeywords.themeMode',
          'settings.searchKeywords.terminalAppearance',
        },
      ),
      isEmpty,
    );
  });

  test('a license is spelled one way', () {
    expect(
      matching(
        RegExp('licence', caseSensitive: false),
        except: {'settings.searchKeywords.licenses'},
      ),
      isEmpty,
    );
  });

  test('titles and buttons are in sentence case', () {
    const names = {
      'Termphin',
      'Pro',
      'Google',
      'Reddit',
      'Apple',
      'Play',
      'Store',
      'App',
      'Settings',
      'Enter',
      'Ctrl',
      'Lifetime',
      'Sign',
      'Start',
      'Downloads',
    };
    const exceptions = {
      'settings.downloadFolderIos',
      'settings.showThisComputer',
    };
    final titleCase = [
      for (final MapEntry(:key, :value) in strings.entries)
        if (!exceptions.contains(key) &&
            !value.contains(RegExp(r'[.?!\n]')) &&
            value.length < 40)
          if (value
              .split(' ')
              .skip(1)
              .any(
                (word) =>
                    RegExp(r'^[A-Z][a-z]+$').hasMatch(word) &&
                    !names.contains(word),
              ))
            '$key: $value',
    ];
    expect(titleCase, isEmpty);
  });
}
