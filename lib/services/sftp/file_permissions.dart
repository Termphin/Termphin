/// The nine permission bits of a file, and who owns it, the way a person
/// reads them.
abstract final class FilePermissions {
  static const all = 0x1FF;

  /// The bit for what one of owner, group and everyone ([who], 0 to 2) may
  /// do: read, write or run ([what], 0 to 2).
  static int bit(int who, int what) => 1 << (8 - who * 3 - what);

  /// `755`, or `4755` with one of the special bits set.
  static String octal(int mode) {
    final special = mode >> 9 & 7;
    final nine = (mode & all).toRadixString(8).padLeft(3, '0');
    return special == 0 ? nine : '$special$nine';
  }

  /// `rwxr-xr-x`.
  static String symbolic(int mode) => [
    for (var i = 0; i < 9; i++) mode & 1 << 8 - i == 0 ? '-' : 'rwx'[i % 3],
  ].join();

  /// The owner and group out of [longname], the line `ls -l` would print for
  /// the file. SFTP gives both as numbers only; the names are nowhere else.
  static (String owner, String group)? owners(String longname) {
    final parts = longname.trim().split(RegExp(r'\s+'));
    if (parts.length < 8) return null;
    if (!RegExp(r'^[-a-z][-rwxsStT]{9}').hasMatch(parts.first)) return null;
    return (parts[2], parts[3]);
  }
}
