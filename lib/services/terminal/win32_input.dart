import 'dart:typed_data';

/// The private mode a Windows console asks its terminal for with
/// `ESC[?9001h`: keys sent as whole key events (win32-input-mode) rather than
/// the bytes a terminal would type for them.
const kWin32InputMode = 9001;

/// The Escape key, pressed and released, as win32-input-mode key events
/// (`ESC [ Vk ; Sc ; Uc ; Kd ; Cs ; Rc _`).
final kWin32EscapeKey = Uint8List.fromList(
  '\x1b[27;1;27;1;0;1_\x1b[27;1;27;0;0;1_'.codeUnits,
);

/// [input] as it should reach a Windows console that asked for
/// win32-input-mode.
///
/// A lone Escape is the one key that needs it. The console reads a bare ESC
/// that reaches it together with the next escape sequence - an arrow, or the
/// app's own presence message, which the network packs into the same read -
/// as Alt on that sequence, and the Escape is gone. As a key event it cannot
/// be read any other way. Everything else goes as typed.
Uint8List forWin32Console(Uint8List input) =>
    input.length == 1 && input[0] == 0x1b ? kWin32EscapeKey : input;
