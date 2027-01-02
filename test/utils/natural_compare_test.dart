import 'package:flutter_test/flutter_test.dart';
import 'package:termphin/utils/natural_compare.dart';

void main() {
  List<String> sorted(List<String> names) => [...names]..sort(compareNatural);

  test('numbers in names count as numbers', () {
    expect(sorted(['file10', 'file2', 'file1', 'file']), [
      'file',
      'file1',
      'file2',
      'file10',
    ]);
    expect(sorted(['v1.10.0', 'v1.9.1', 'v1.9.0']), [
      'v1.9.0',
      'v1.9.1',
      'v1.10.0',
    ]);
  });

  test('case does not matter, and names that only differ in it keep one '
      'order', () {
    expect(sorted(['b', 'C', 'a']), ['a', 'b', 'C']);
    expect(sorted(['readme', 'README']), sorted(['README', 'readme']));
  });

  test('leading zeros do not make a number larger', () {
    expect(sorted(['010', '9', '11']), ['9', '010', '11']);
    expect(compareNatural('a01', 'a1'), isNot(0));
    expect(compareNatural('a01', 'a1'), -compareNatural('a1', 'a01'));
  });

  test('a number longer than an int holds', () {
    expect(compareNatural('9${'0' * 40}', '8${'0' * 41}'), lessThan(0));
  });
}
