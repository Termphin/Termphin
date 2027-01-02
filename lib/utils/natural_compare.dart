/// Orders names the way people number them: `file2` before `file10`, without
/// regard to case. Two names that only differ in case or in leading zeros
/// still have one order.
int compareNatural(String a, String b) {
  final left = a.toLowerCase();
  final right = b.toLowerCase();
  var i = 0;
  var j = 0;
  while (i < left.length && j < right.length) {
    final x = left.codeUnitAt(i);
    final y = right.codeUnitAt(j);
    if (_isDigit(x) && _isDigit(y)) {
      final startX = _skipZeros(left, i);
      final startY = _skipZeros(right, j);
      i = _endOfDigits(left, startX);
      j = _endOfDigits(right, startY);
      final byLength = (i - startX).compareTo(j - startY);
      if (byLength != 0) return byLength;
      final byValue = left
          .substring(startX, i)
          .compareTo(right.substring(startY, j));
      if (byValue != 0) return byValue;
      continue;
    }
    if (x != y) return x.compareTo(y);
    i++;
    j++;
  }
  final rest = (left.length - i).compareTo(right.length - j);
  return rest != 0 ? rest : a.compareTo(b);
}

bool _isDigit(int unit) => unit >= 0x30 && unit <= 0x39;

int _skipZeros(String text, int at) {
  var i = at;
  while (i < text.length && text.codeUnitAt(i) == 0x30) {
    i++;
  }
  return i;
}

int _endOfDigits(String text, int at) {
  var i = at;
  while (i < text.length && _isDigit(text.codeUnitAt(i))) {
    i++;
  }
  return i;
}
