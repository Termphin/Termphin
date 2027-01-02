import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';

import 'package:termphin/services/ssh/ssh_service.dart';

const _dirMode = 1 << 14;
const _fileMode = 1 << 15;
const _linkMode = (1 << 15) + (1 << 13);

SftpName sftpDir(String name, {int? modifyTime, int permissions = 0}) =>
    SftpName(
      filename: name,
      longname: name,
      attr: SftpFileAttrs(
        mode: SftpFileMode.value(_dirMode | permissions),
        modifyTime: modifyTime,
      ),
    );

SftpName sftpFile(
  String name, {
  int size = 4,
  int? modifyTime,
  int permissions = 0,
}) => SftpName(
  filename: name,
  longname: name,
  attr: SftpFileAttrs(
    mode: SftpFileMode.value(_fileMode | permissions),
    size: size,
    modifyTime: modifyTime,
  ),
);

SftpName sftpLink(String name) => SftpName(
  filename: name,
  longname: name,
  attr: SftpFileAttrs(mode: const SftpFileMode.value(_linkMode), size: 4),
);

class FakeSftpOpenFile implements SftpFile {
  FakeSftpOpenFile({this.onClose, List<int>? initial}) {
    if (initial != null) bytes.addAll(initial);
  }

  /// Handed the bytes written, so the tree can keep them - a real server does
  /// not forget a file the moment its handle is closed.
  final void Function(List<int> bytes)? onClose;

  final List<int> bytes = [];
  bool closed = false;

  @override
  Stream<Uint8List> read({
    int? length,
    int offset = 0,
    void Function(int bytesRead)? onProgress,
    int chunkSize = 16 * 1024,
    int maxPendingRequests = 64,
  }) async* {
    yield Uint8List.fromList(bytes);
  }

  @override
  Future<Uint8List> readBytes({int? length, int offset = 0}) async {
    final from = offset.clamp(0, bytes.length);
    final to = length == null ? bytes.length : offset + length;
    return Uint8List.fromList(
      bytes.sublist(from, to.clamp(from, bytes.length)),
    );
  }

  @override
  Future<void> writeBytes(
    Uint8List data, {
    int offset = 0,
    int chunkSize = 16 * 1024,
    int maxPendingRequests = 64,
  }) async {
    bytes.addAll(data);
  }

  @override
  Future<SftpFileAttrs> stat() async => SftpFileAttrs(
    mode: const SftpFileMode.value(_fileMode),
    size: bytes.length,
  );

  /// What the file was given while it was open.
  int? permissions;

  @override
  Future<void> setStat(SftpFileAttrs attrs) async {
    if (attrs.mode case final mode?) permissions = mode.value;
  }

  @override
  Future<void> close() async {
    closed = true;
    onClose?.call(bytes);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// In-memory directory tree backing [FakeSftpClient] - directory path to its
/// listing, mutated by mkdir/rmdir/remove/rename so a widget's refresh after
/// an action sees the result.
class FakeSftpTree {
  FakeSftpTree(this.children, {Map<String, String>? contents})
    : contents = contents ?? <String, String>{};

  final Map<String, List<SftpName>> children;

  /// File path to its text. Only what a test has put there; anything else
  /// reads as empty, the way an untouched fixture always did.
  final Map<String, String> contents;

  /// Files whose bytes are not UTF-8 text, for reading only.
  final Map<String, List<int>> rawContents = {};

  String cwd = '/home/user';

  (String, String) _split(String path) {
    final slash = path.lastIndexOf('/');
    if (slash <= 0) return ('/', path.substring(slash + 1));
    return (path.substring(0, slash), path.substring(slash + 1));
  }
}

/// A fake standing in for the real dartssh2 [SftpClient] - enough of the
/// surface [SftpService] and [SftpBrowserView] use, backed by [FakeSftpTree]
/// so create/delete/rename show up in the next listing the way the real
/// server's would.
class FakeSftpClient implements SftpClient {
  FakeSftpClient(this.tree);

  final FakeSftpTree tree;
  final List<String> listedPaths = [];
  Object? nextError;

  /// Every path removed, file or folder, in order.
  final List<String> removedPaths = [];

  /// Thrown by a rename of that source path, every time.
  final Map<String, Object> renameErrors = {};

  /// Every change of permissions by path, in order.
  final List<(String, int)> permissionsSet = [];

  @override
  Future<void> setStat(String path, SftpFileAttrs attrs) async {
    _throwIfNeeded();
    if (attrs.mode case final mode?) permissionsSet.add((path, mode.value));
  }

  /// Holds up [listdir] for a path until released, so a test can make an
  /// older navigation's listing resolve after a newer one's.
  final Map<String, Completer<void>> _listingGates = {};

  void gateListing(String path) => _listingGates[path] = Completer<void>();

  void releaseListing(String path) => _listingGates.remove(path)?.complete();

  void _throwIfNeeded() {
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw error;
    }
  }

  @override
  Future<List<SftpName>> listdir(String path) async {
    _throwIfNeeded();
    listedPaths.add(path);
    final gate = _listingGates[path];
    if (gate != null) await gate.future;
    final entries = tree.children[path];
    if (entries == null) {
      throw SftpStatusError(SftpStatusCode.noSuchFile, 'no such directory');
    }
    return [...entries];
  }

  @override
  Future<String> absolute(String path) async {
    if (path == '.') return tree.cwd;
    return path;
  }

  @override
  Future<SftpFileAttrs> stat(String path, {bool followLink = true}) async {
    _throwIfNeeded();
    final (parent, name) = tree._split(path);
    final entry = tree.children[parent]?.where((e) => e.filename == name);
    if (tree.children.containsKey(path)) {
      final own = entry?.firstOrNull?.attr;
      return own != null && own.isDirectory
          ? own
          : SftpFileAttrs(mode: const SftpFileMode.value(_dirMode));
    }
    if (entry == null || entry.isEmpty) {
      throw SftpStatusError(SftpStatusCode.noSuchFile, 'missing');
    }
    return entry.first.attr;
  }

  @override
  Future<void> mkdir(String path, [SftpFileAttrs? attrs]) async {
    _throwIfNeeded();
    final (parent, name) = tree._split(path);
    if (tree.children[parent]?.any((e) => e.filename == name) ?? false) {
      throw SftpStatusError(SftpStatusCode.failure, 'it is there already');
    }
    tree.children[path] = [];
    tree.children[parent]?.add(sftpDir(name));
  }

  @override
  Future<void> remove(String filename) async {
    _throwIfNeeded();
    removedPaths.add(filename);
    final (parent, name) = tree._split(filename);
    tree.children[parent]?.removeWhere((e) => e.filename == name);
  }

  @override
  Future<void> rmdir(String dirname) async {
    _throwIfNeeded();
    if (tree.children[dirname]?.isNotEmpty ?? false) {
      throw SftpStatusError(SftpStatusCode.failure, 'not empty');
    }
    removedPaths.add(dirname);
    tree.children.remove(dirname);
    final (parent, name) = tree._split(dirname);
    tree.children[parent]?.removeWhere((e) => e.filename == name);
  }

  @override
  Future<void> rename(String oldPath, String newPath) async {
    _throwIfNeeded();
    final refused = renameErrors[oldPath];
    if (refused != null) throw refused;
    final (oldParent, oldName) = tree._split(oldPath);
    final (newParent, newName) = tree._split(newPath);
    final siblings = tree.children[oldParent];
    if (siblings == null) return;
    final index = siblings.indexWhere((e) => e.filename == oldName);
    if (index == -1) return;
    final moved = siblings.removeAt(index);
    final movedContent = tree.contents.remove(oldPath);
    if (movedContent != null) tree.contents[newPath] = movedContent;
    final renamed = SftpName(
      filename: newName,
      longname: newName,
      attr: moved.attr,
    );
    final destination = tree.children[newParent] ??= [];
    destination.removeWhere((entry) => entry.filename == newName);
    destination.add(renamed);
    if (moved.attr.isDirectory) {
      for (final folder in [...tree.children.keys]) {
        if (folder != oldPath && !folder.startsWith('$oldPath/')) continue;
        tree.children[newPath + folder.substring(oldPath.length)] = tree
            .children
            .remove(folder)!;
      }
      for (final file in [...tree.contents.keys]) {
        if (!file.startsWith('$oldPath/')) continue;
        tree.contents[newPath + file.substring(oldPath.length)] = tree.contents
            .remove(file)!;
      }
    }
  }

  /// Told about every file as it is opened.
  void Function(String path)? onOpen;

  @override
  Future<SftpFile> open(
    String path, {
    SftpFileOpenMode mode = SftpFileOpenMode.read,
  }) async {
    _throwIfNeeded();
    onOpen?.call(path);
    late final FakeSftpOpenFile file;
    return file = FakeSftpOpenFile(
      initial: tree.rawContents[path] ?? utf8.encode(tree.contents[path] ?? ''),
      onClose: (bytes) {
        final created = mode.flag & SftpFileOpenMode.create.flag != 0;
        if (!created && bytes.isEmpty && !tree.contents.containsKey(path)) {
          return;
        }
        tree.contents[path] = utf8.decode(bytes, allowMalformed: true);
        final (parent, name) = tree._split(path);
        final siblings = tree.children[parent] ??= [];
        siblings
          ..removeWhere((entry) => entry.filename == name)
          ..add(
            sftpFile(
              name,
              size: bytes.length,
              modifyTime: nextMtime,
              permissions: file.permissions ?? 0,
            ),
          );
      },
    );
  }

  /// What a file written from now on is stamped with. A test bumps this to
  /// stand in for someone else having touched the file since it was opened.
  int? nextMtime;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// What a fake server answers a command with.
typedef FakeCommandResult = ({int? exitCode, String stdout, String stderr});

/// One exec channel's worth of [SSHSession]: output already there, stdin
/// recorded as closed so a test can check nothing is left waiting on it.
class FakeSshSession implements SSHSession {
  FakeSshSession(this.result) {
    _stdin.stream.listen(
      (data) => input.write(utf8.decode(data)),
      onDone: () => stdinClosed = true,
    );
  }

  final FakeCommandResult result;
  // ignore: close_sinks
  final _stdin = StreamController<Uint8List>();
  bool stdinClosed = false;

  /// What was written to the command.
  final StringBuffer input = StringBuffer();

  @override
  StreamSink<Uint8List> get stdin => _stdin.sink;

  @override
  Stream<Uint8List> get stdout =>
      Stream.value(Uint8List.fromList(utf8.encode(result.stdout)));

  @override
  Stream<Uint8List> get stderr =>
      Stream.value(Uint8List.fromList(utf8.encode(result.stderr)));

  @override
  int? get exitCode => result.exitCode;

  @override
  SSHSessionExitSignal? exitSignal;

  @override
  Future<void> get done async {}

  @override
  void close() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A command that runs until it is told to stop with a line on stdin, as one
/// made with `stoppable` does, or until [finish].
class FakeRunningSession implements SSHSession {
  FakeRunningSession() {
    _stdin.stream.listen((_) {
      stopped = true;
      finish(143);
    });
  }

  // ignore: close_sinks
  final _stdin = StreamController<Uint8List>();
  final _done = Completer<void>();
  bool stopped = false;
  int? _exitCode;

  void finish(int exitCode) {
    if (_done.isCompleted) return;
    _exitCode = exitCode;
    _done.complete();
  }

  @override
  StreamSink<Uint8List> get stdin => _stdin.sink;

  @override
  Stream<Uint8List> get stdout =>
      Stream.fromFuture(_done.future.then((_) => Uint8List(0)));

  @override
  Stream<Uint8List> get stderr =>
      Stream.fromFuture(_done.future.then((_) => Uint8List(0)));

  @override
  int? get exitCode => _exitCode;

  @override
  SSHSessionExitSignal? get exitSignal => null;

  @override
  Future<void> get done => _done.future;

  @override
  void close() => finish(-1);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeSftpSshClient implements SSHClient {
  FakeSftpSshClient(this.sftpClient, {this.onCommand});

  /// Takes the place of [onCommand] for a command it gives a session for.
  SSHSession? Function(String command)? onExecute;

  /// Every session made from [onCommand], in order.
  final List<FakeSshSession> sessions = [];

  final FakeSftpClient sftpClient;

  /// Answers every exec. Unset, the server runs no commands at all - the
  /// shape of an account locked to SFTP.
  FutureOr<FakeCommandResult> Function(String command)? onCommand;
  final List<String> commands = [];

  @override
  bool get isClosed => false;

  @override
  Future<SftpClient> sftp() async => sftpClient;

  @override
  Future<SSHSession> execute(
    String command, {
    SSHPtyConfig? pty,
    SSHX11Config? x11,
    Map<String, String>? environment,
  }) async {
    commands.add(command);
    if (onExecute?.call(command) case final session?) return session;
    final handler = onCommand;
    final session = FakeSshSession(
      handler == null
          ? (exitCode: 0, stdout: '', stderr: '')
          : await handler(command),
    );
    sessions.add(session);
    return session;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// [SshService] whose [client] is a fake wired to a [FakeSftpClient], so
/// [ActiveSessionView.sftpClient] resolves without a real SSH connection.
class FakeSftpSshService extends SshService {
  FakeSftpSshService(FakeSftpClient sftpClient)
    : fakeClient = FakeSftpSshClient(sftpClient);

  final FakeSftpSshClient fakeClient;

  @override
  SSHClient? get client => fakeClient;
}
