import '../../models/remote_shell.dart';
import '../../utils/sftp_path.dart';
import '../sftp/remote_file_commands.dart' show psLiteral;
import '../ssh/remote_agent_service.dart' show shellQuote;

final _control = RegExp(r'[\x00-\x1F\x7F-\x9F]');

/// What to type at a shell waiting for a command to take it to [path], a
/// folder as SFTP names it. Whatever was being typed there is dropped first.
///
/// Null for a name with control characters in it: the terminal acts on those
/// before any shell sees the quotes around them, so a folder could be named
/// to run a command.
String? changeDirectoryInput(String path, RemoteShellType shell) {
  if (_control.hasMatch(path)) return null;
  if (shell == RemoteShellType.powershell || isWindowsSftpPath(path)) {
    final folder = psLiteral(sftpPathToDisplay(path));
    return 'Set-Location -LiteralPath $folder\r';
  }
  return '\u0015cd ${shellQuote(path)}\r';
}
