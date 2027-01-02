/// A disk of a server, in bytes.
class ServerDisk {
  const ServerDisk({
    required this.mount,
    required this.total,
    required this.used,
    required this.free,
  });

  /// Where it is mounted, as an SFTP path.
  final String mount;

  /// [used] and [free] can come to less than [total]: part of a disk is often
  /// kept for root.
  final int total;
  final int used;
  final int free;

  /// How full it is for who is logged in, from 0 to 1.
  double get share => used + free <= 0 ? 0 : used / (used + free);
}

final _dfRow = RegExp(
  r'\s(\d+)\s+(\d+)\s+(-?\d+)\s+(?:\d+%|-)\s+(/.*?)\s*$',
  multiLine: true,
);

/// The disk in the answer to `diskCommand`.
ServerDisk? parseDf(String output) => switch (_dfRow.firstMatch(output)) {
  final row? => ServerDisk(
    mount: row[4]!,
    total: int.parse(row[1]!) * 1024,
    used: int.parse(row[2]!) * 1024,
    free: row[3]!.startsWith('-') ? 0 : int.parse(row[3]!) * 1024,
  ),
  null => null,
};

/// The drive of [path] out of the answer to `windowsDiskCommand`.
ServerDisk? parseWindowsDisk(String path, String output) {
  final said = RegExp(r'(\d+) (\d+)').firstMatch(output);
  if (said == null) return null;
  final total = int.parse(said[1]!);
  final free = int.parse(said[2]!);
  return ServerDisk(
    mount: '${path.substring(0, 3)}/',
    total: total,
    used: total - free,
    free: free,
  );
}
