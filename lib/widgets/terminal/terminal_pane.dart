import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:terminal_view/terminal_view.dart';

import '../../i18n/strings.g.dart';
import '../../models/active_session.dart';
import '../../services/app/app_commands.dart';
import '../../services/completion/command_line_reader.dart';
import '../../services/platform/clipboard_image.dart';
import '../../services/settings/terminal_settings.dart';
import '../../services/terminal/predictive_echo.dart';
import '../../services/terminal/session_terminal.dart';
import '../../services/terminal/terminal_search.dart';
import '../../services/terminal/terminal_text.dart';
import '../../theme/theme.dart' as app_theme;
import '../../utils/platform_info.dart';
import '../ui/app_notifications.dart';
import 'frame_stats_overlay.dart';
import 'terminal_rendering.dart';
import 'terminal_search_bar.dart';
import 'watching_zoom.dart';

export '../../services/settings/terminal_settings.dart'
    show kTerminalScrollbackLines;

/// The fewest rows the PTY is ever told it has.
///
/// `terminal_view` sizes the viewport as height minus padding, so a pane short
/// enough for the padding to outrun it produces a *negative* viewport. That
/// reaches the server as a window-change of 4294967295 rows, and the remote
/// shell does not survive the next screenful of output.
const _kMinTerminalRows = 3;

/// Room left under the last line: breathing space that scales with the line
/// height, capped so [_kMinTerminalRows] always fit.
///
/// The keyboard is not part of this sum. The pane is laid out inside a
/// `Scaffold` that resizes for the keyboard, so by the time this is asked the
/// height it is given already excludes it.
double terminalBottomPadding({
  required double availableHeight,
  required double lineHeight,
  required double cellHeight,
}) {
  final wanted = 4 * lineHeight;
  if (!availableHeight.isFinite || availableHeight <= 0) return wanted;
  final floor = cellHeight > 0 ? cellHeight * _kMinTerminalRows : 0.0;
  final ceiling = math.max(0.0, availableHeight - floor);
  return math.min(wanted, ceiling);
}

/// True while a finger drags a selection: from the moment it lands on a
/// selection handle, or a long press starts selecting, until it lifts.
///
/// The session swipe in `TerminalScreen` reads raw pointers through a
/// [Listener], which never enters the gesture arena, so it cannot lose to the
/// selection's recogniser the way a competing gesture would - both run. That
/// is how stretching a selection sideways ends up paging between tabs. The
/// selection claims the pointer here instead, and the swipe checks the flag
/// on every move.
final ValueNotifier<bool> terminalSelectionDragActive = ValueNotifier(false);

/// Whether a pane watching another device's session is zoomed in. A finger
/// dragged across it pans the view, so the session swipe in
/// `TerminalScreen` - which reads raw pointers like it does for
/// [terminalSelectionDragActive] - must leave it alone.
final ValueNotifier<bool> terminalWatchingZoomedIn = ValueNotifier(false);

final Set<Object> _zoomedPanes = {};

class TerminalPaneController {
  _TerminalPaneState? _state;

  void _attach(_TerminalPaneState state) => _state = state;

  void _detach(_TerminalPaneState state) {
    if (identical(_state, state)) _state = null;
  }

  void focusTerminal() => _state?.focusTerminal();

  void blurTerminal() => _state?.blurTerminal();

  Future<void> pause() async => blurTerminal();

  /// See [TerminalViewState.forgetTypedText].
  void forgetTypedText() => _state?._forgetTypedText();

  void setFontSize(double size) => _state?.setFontSize(size);

  void setFontFamily(String fontFamily) => _state?.setFontFamily(fontFamily);

  void setCursorBlink(bool blink) => _state?.setCursorBlink(blink);

  void setCursorStyle(String style) => _state?.setCursorStyle(style);

  void setPredictiveEcho(bool enabled) => _state?.setPredictiveEcho(enabled);

  void scrollToBottom() => _state?.scrollToBottom();

  /// Opens the search bar over the terminal, or focuses it if it is open.
  void openSearch() => _state?.openSearch();

  /// Whether a full-screen program (vim, less, htop) has the screen.
  bool get isUsingAltBuffer => _state?._terminal.isUsingAltBuffer ?? false;

  /// Whether the shell asked for pastes to be bracketed.
  bool get bracketedPasteMode => _state?._terminal.bracketedPasteMode ?? false;

  void setColors(app_theme.TerminalColorScheme colors) =>
      _state?.setColors(colors);

  Future<String?> getSelectedText() async => _state?.selectedText;

  /// See [terminalBufferText]; null before the pane is attached.
  String? bufferText() =>
      _state == null ? null : terminalBufferText(_state!._terminal.buffer);

  void clearSelection() => _state?.clearSelection();

  void doCopy() => _state?.copySelection();

  void setLineHeight(double lineHeight) => _state?.setLineHeight(lineHeight);

  void setSidePadding(double padding) => _state?.setSidePadding(padding);

  /// The settled keyboard height - resizes the PTY, once per open or close.
  void requestFit() => _state?.requestFit();

  void enterFollowMode() => _state?.scrollToBottom();

  /// Test hook for [_TerminalPaneState._revealWatchingCell].
  @visibleForTesting
  void revealWatchingCell(int column, int row) =>
      _state?._revealWatchingCell(column, row);

  void refreshTerminal() => _state?.refreshTerminal();

  /// The cursor's current on-screen position, in the coordinate space of the
  /// Stack this pane sits in - null before the terminal has laid out.
  /// Recomputed on each call rather than tracked continuously: callers ask
  /// for it once, at the moment they want to anchor something to it (see
  /// [CursorMenu]).
  Offset? cursorOffsetInStack() => _state?._cursorOffsetInStack();

  /// What is typed at the shell prompt; see [CommandLineReader.read].
  String? readCommandLine() => _state?._commandLine.read();

  /// See [CommandLineReader.textFollowsCursor].
  bool textFollowsCursor() => _state?._commandLine.textFollowsCursor() ?? false;

  /// The cursor's row up to the cursor, as text - where a program asking
  /// for a password has just printed its prompt.
  String? textBeforeCursor() => _state?._textBeforeCursor();

  /// The cursor's row in the whole buffer, scrollback included: tells a
  /// prompt printed again on a new row from the same one still waiting.
  int? cursorLine() => _state?._terminal.buffer.absoluteCursorY;

  /// The cursor's cell, in the coordinate space of the Stack this pane sits
  /// in - null before the terminal has laid out.
  Rect? cursorRectInStack() => _state?._cursorRectInStack();

  /// Called with each command line as it is submitted.
  void Function(String command)? onCommandSubmitted;

  final _screenListeners = <VoidCallback>{};

  /// Called on every change to the screen - every write, so often.
  void addScreenListener(VoidCallback listener) =>
      _screenListeners.add(listener);

  void removeScreenListener(VoidCallback listener) =>
      _screenListeners.remove(listener);

  void _screenChanged() {
    for (final listener in [..._screenListeners]) {
      listener();
    }
  }
}

class TerminalPane extends StatefulWidget {
  const TerminalPane({
    super.key,
    required this.terminal,
    this.inputStream,
    this.inputReceipts,
    required this.onInput,
    required this.onResize,
    this.controller,
    this.onFontSizeChanged,
    this.onSelectionStateChanged,
    this.onScrollModeChanged,
    this.onLinkDetected,
    this.onReady,
    this.onKeyEvent,
    this.fixedSize,
    this.holderIcon,
    this.naturalText = false,
    this.onPasteImage,
    this.readImage = readClipboardImage,
  });

  /// The session's terminal, which outlives this pane: mounting draws what
  /// it already holds, and unmounting leaves it parsing.
  final SessionTerminal terminal;

  /// What was actually sent to the shell, after any modifier the session
  /// applied to [onInput] - the bytes predictive echo predicts from.
  final Stream<SessionInput>? inputStream;

  /// The highest input number the server has confirmed receiving.
  final Stream<int>? inputReceipts;
  final void Function(List<int> bytes) onInput;
  final void Function(int cols, int rows) onResize;
  final TerminalPaneController? controller;
  final void Function(double fontSize)? onFontSizeChanged;
  final void Function(bool active, double topY, double bottomY)?
  onSelectionStateChanged;
  final void Function(bool isManual)? onScrollModeChanged;
  final void Function(String url, double tapY)? onLinkDetected;
  final VoidCallback? onReady;

  /// Asked first about every key the terminal gets; one it handles never
  /// reaches the shell.
  final FocusOnKeyEventCallback? onKeyEvent;

  /// The size another device holds the session at, while this one only
  /// watches it. The terminal keeps that size instead of following the
  /// pane, is drawn scaled down to fit when it is wider or taller, and
  /// takes no typing; null gives the pane back its own size.
  final ({int columns, int rows})? fixedSize;

  /// What the device holding the session is, drawn as a small badge on its
  /// cursor while this pane watches, so it is plain where the typing
  /// happens. The badge is where an avatar goes once sessions are shared
  /// between people whose accounts are known.
  final IconData? holderIcon;

  /// Whether the on-screen keyboard works as in any text field; see
  /// [TerminalView.naturalText].
  final bool naturalText;

  /// Takes a paste that found an image on the clipboard and no text - a
  /// screenshot - as PNG bytes, to upload it and put its path at the cursor.
  /// Null leaves such a paste doing nothing, as before.
  final Future<void> Function(Uint8List png)? onPasteImage;

  /// Reads that image ([readClipboardImage]); stands in for the system
  /// clipboard in tests.
  final Future<Uint8List?> Function() readImage;

  @override
  State<TerminalPane> createState() => _TerminalPaneState();
}

class _TerminalPaneState extends State<TerminalPane> {
  final _terminalViewKey = GlobalKey<TerminalViewState>();

  /// The stack the holder's pin is placed in, which its position is
  /// measured against through whatever zoom and pan lie in between.
  final _watchingOverlayKey = GlobalKey();
  final _terminalController = TerminalController();
  final _scrollController = ScrollController();
  final _focusNode = FocusNode();

  /// The terminal this pane was mounted on, for as long as it lives. A
  /// replay gives the session a new one, and the pane held on screen until
  /// its replacement is ready goes on showing the one it had.
  late final SessionTerminal _session;
  late final Terminal _terminal;
  late final PredictiveEcho _predictiveEcho;
  late final CommandLineReader _commandLine;
  StreamSubscription<SessionInput>? _inputSubscription;
  StreamSubscription<int>? _receiptSubscription;

  _SelectionGeometry? _selection;
  CellOffset? _dragAnchorCell;
  Offset? _dragLocal;
  Timer? _autoScrollTimer;

  bool _searchOpen = false;
  final _searchField = TextEditingController();
  final _searchFocus = FocusNode();
  bool _searchCaseSensitive = false;

  /// Anchored, so they follow their text as output arrives and the view
  /// scrolls.
  final _searchMatches = <(CellAnchor, CellAnchor)>[];
  final _searchHighlights = <TerminalHighlight>[];
  TerminalHighlight? _currentHighlight;
  int _searchIndex = 0;
  Timer? _searchRefresh;

  double _fontSize = 12;
  String _fontFamily = 'HackNerdFontMono';
  double _lineHeight = 1;
  double _sidePadding = 6;
  bool _cursorBlink = true;
  String _cursorStyle = 'block';
  app_theme.TerminalColorScheme _colors =
      app_theme.AppTheme.terminalSchemeDefault;

  @override
  void initState() {
    super.initState();
    _session = widget.terminal
      ..bind(
        this,
        onOutput: (data) => widget.onInput(utf8.encode(data)),
        onResize: (columns, rows) => widget.onResize(columns, rows),
        onBell: _onBell,
        onPrivateOsc: _handlePrivateOSC,
      );
    _terminal = _session.terminal;
    _predictiveEcho = PredictiveEcho(_terminal)..attach();
    _commandLine = CommandLineReader(_terminal)
      ..onSubmit = (command) =>
          widget.controller?.onCommandSubmitted?.call(command);
    _terminal.addListener(_onTerminalChanged);
    terminalGlyphAtlas.addListener(_onRenderingChanged);
    _terminalController.addListener(_onSelectionChanged);
    _scrollController.addListener(_onScrollChanged);
    widget.controller?._attach(this);

    _listenToInput();
    _applyFixedSize();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onReady?.call();
    });
  }

  @override
  void didUpdateWidget(covariant TerminalPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.inputStream != widget.inputStream ||
        oldWidget.inputReceipts != widget.inputReceipts) {
      _listenToInput();
    }
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._detach(this);
      widget.controller?._attach(this);
    }
    if (oldWidget.fixedSize != widget.fixedSize) {
      if (widget.fixedSize == null) {
        _watchingZoom.reset();
        _measuredForFontSize = null;
        _syncZoomedIn();
      } else if (oldWidget.fixedSize == null) {
        final cell = _terminalViewKey.currentState?.renderTerminal.cellSize;
        if (cell != null) _watchingZoom.seedBaseCellSize(cell);
      }
      _applyFixedSize();
    }
  }

  /// Puts the terminal at [TerminalPane.fixedSize]. Once that is gone the
  /// view sizes it to the pane again on its next layout.
  void _applyFixedSize() {
    final fixed = widget.fixedSize;
    if (fixed == null) return;
    _terminal.resize(fixed.columns, fixed.rows);
  }

  /// Where the holder's cursor is drawn in this watching pane, with the
  /// size of one cell there; null while the cursor is hidden - a full-screen
  /// program that hides it is not typing at it - or not laid out yet.
  Rect? _holderCursor() {
    if (widget.fixedSize == null || !_terminal.cursorVisibleMode) return null;
    final render = _terminalViewKey.currentState?.renderTerminal;
    if (render == null || !render.hasSize) return null;
    final overlay = _watchingOverlayKey.currentContext?.findRenderObject();
    if (overlay is! RenderBox || !overlay.hasSize) return null;
    final cell = render.cellSize;
    final local = render.cursorOffset;
    final toOverlay = render.getTransformTo(overlay);
    return MatrixUtils.transformRect(toOverlay, local & cell);
  }

  /// Keeps [terminalWatchingZoomedIn] true while this pane is zoomed in,
  /// set after the frame since the screen listening to it builds too.
  void _syncZoomedIn() {
    final zoomed = widget.fixedSize != null && _watchingZoom.isZoomedIn;
    if (zoomed == _zoomedPanes.contains(this)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final now =
          mounted && widget.fixedSize != null && _watchingZoom.isZoomedIn;
      if (now) {
        _zoomedPanes.add(this);
      } else {
        _zoomedPanes.remove(this);
      }
      terminalWatchingZoomedIn.value = _zoomedPanes.isNotEmpty;
    });
  }

  /// Scrolls the zoomed watching viewport so cell ([column], [row]) is visible
  /// on screen.
  void _revealWatchingCell(int column, int row) {
    if (widget.fixedSize == null) return;
    setState(() => _watchingZoom.revealCell(column, row));
  }

  void _scheduleWatchingMeasure() {
    if (_watchingMeasureScheduled) return;
    final fontSize = _watchingZoom.renderedFontSize;
    if (_watchingZoom.hasMeasuredCellSize && _measuredForFontSize == fontSize) {
      return;
    }
    _watchingMeasureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _watchingMeasureScheduled = false;
      if (!mounted || widget.fixedSize == null) return;
      final render = _terminalViewKey.currentState?.renderTerminal;
      if (render == null || !render.hasSize) return;
      _measuredForFontSize = _watchingZoom.renderedFontSize;
      if (_watchingZoom.updateMeasuredCellSize(render.cellSize)) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _bellTimer?.cancel();
    if (_zoomedPanes.remove(this)) {
      terminalWatchingZoomedIn.value = _zoomedPanes.isNotEmpty;
    }
    widget.controller?._detach(this);
    _autoScrollTimer?.cancel();
    _searchRefresh?.cancel();
    _clearSearchMatches();
    _searchField.dispose();
    _searchFocus.dispose();
    _inputSubscription?.cancel();
    _receiptSubscription?.cancel();
    _terminal.removeListener(_onTerminalChanged);
    terminalGlyphAtlas.removeListener(_onRenderingChanged);
    _predictiveEcho.dispose();
    _session.release(this);
    _terminalController
      ..removeListener(_onSelectionChanged)
      ..dispose();
    _scrollController
      ..removeListener(_onScrollChanged)
      ..dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _listenToInput() {
    unawaited(_inputSubscription?.cancel());
    unawaited(_receiptSubscription?.cancel());
    _inputSubscription = widget.inputStream?.listen((input) {
      final view = _terminalViewKey.currentState;
      if (view != null && !view.isSendingTypedText) view.forgetTypedText();
      final text = utf8.decode(input.bytes, allowMalformed: true);
      _commandLine.userInput(text);
      _predictiveEcho.userInput(text, input.seq);
    });
    _receiptSubscription = widget.inputReceipts?.listen(
      _predictiveEcho.acknowledge,
    );
  }

  /// Output keeps coming while the search bar is open; recount once it
  /// settles.
  void _onRenderingChanged() {
    if (mounted) setState(() {});
  }

  void _onTerminalChanged() {
    widget.controller?._screenChanged();
    if (!_searchOpen || _searchField.text.isEmpty) return;
    _searchRefresh?.cancel();
    _searchRefresh = Timer(const Duration(milliseconds: 300), () {
      if (mounted && _searchOpen) _runSearch(reveal: false);
    });
  }

  void openSearch() {
    if (!_searchOpen) {
      setState(() => _searchOpen = true);
      if (_searchField.text.isNotEmpty) _runSearch(reveal: true);
    }
    _searchFocus.requestFocus();
  }

  void _closeSearch() {
    _searchRefresh?.cancel();
    _clearSearchMatches();
    setState(() => _searchOpen = false);
  }

  void _clearSearchMatches() {
    _currentHighlight?.dispose();
    _currentHighlight = null;
    for (final highlight in _searchHighlights) {
      highlight.dispose();
    }
    _searchHighlights.clear();
    for (final (begin, end) in _searchMatches) {
      begin.dispose();
      end.dispose();
    }
    _searchMatches.clear();
  }

  /// Finds the query again over the whole buffer. A refresh keeps the match
  /// in focus where it was; a new query starts from the newest one.
  void _runSearch({required bool reveal}) {
    CellOffset? kept;
    if (!reveal && _searchIndex < _searchMatches.length) {
      final (begin, _) = _searchMatches[_searchIndex];
      if (begin.attached) kept = begin.offset;
    }
    _clearSearchMatches();
    final buffer = _terminal.buffer;
    final matches = findInBuffer(
      buffer,
      _searchField.text,
      caseSensitive: _searchCaseSensitive,
    );
    final color = _colors.yellow.withValues(alpha: 0.35);
    for (final match in matches) {
      final begin = buffer.lines[match.begin.y].createAnchor(match.begin.x);
      final end = buffer.lines[match.end.y].createAnchor(match.end.x);
      _searchMatches.add((begin, end));
      _searchHighlights.add(
        _terminalController.highlight(p1: begin, p2: end, color: color),
      );
    }
    final keptIndex = kept == null
        ? -1
        : matches.indexWhere((match) => match.begin == kept);
    _focusSearchMatch(
      keptIndex >= 0 ? keptIndex : matches.length - 1,
      reveal: reveal,
    );
  }

  void _stepSearch(int delta) {
    if (_searchMatches.isEmpty) return;
    final count = _searchMatches.length;
    _focusSearchMatch((_searchIndex + delta) % count, reveal: true);
  }

  void _focusSearchMatch(int index, {required bool reveal}) {
    _currentHighlight?.dispose();
    _currentHighlight = null;
    setState(() => _searchIndex = index < 0 ? 0 : index);
    if (index < 0) return;
    final (begin, end) = _searchMatches[index];
    if (!begin.attached || !end.attached) return;
    _currentHighlight = _terminalController.highlight(
      p1: begin,
      p2: end,
      color: _colors.brightYellow.withValues(alpha: 0.55),
    );
    if (reveal) _revealRow(begin.y);
  }

  /// Scrolls [row] to the middle of the viewport.
  void _revealRow(int row) {
    final render = _terminalViewKey.currentState?.renderTerminal;
    if (render == null || !_scrollController.hasClients) return;
    final position = _scrollController.position;
    final target =
        (row * render.lineHeight -
                position.viewportDimension / 2 +
                render.lineHeight / 2)
            .clamp(0.0, position.maxScrollExtent);
    _scrollController.jumpTo(target);
  }

  void focusTerminal() {
    _focusNode.requestFocus();
    _terminalViewKey.currentState?.requestKeyboard();
  }

  void _forgetTypedText() => _terminalViewKey.currentState?.forgetTypedText();

  void blurTerminal() {
    _terminalViewKey.currentState?.closeKeyboard();
    _focusNode.unfocus();
    SystemChannels.textInput.invokeMethod('TextInput.hide');
  }

  void setFontSize(double size) {
    final value = size.clamp(8.0, 24.0);
    if ((_fontSize - value).abs() < 0.001) return;
    setState(() {
      _fontSize = value;
      _scalePreviewFontSize = null;
      _watchingZoom.invalidateCellMetrics();
      _measuredForFontSize = null;
    });
  }

  void setFontFamily(String fontFamily) {
    if (_fontFamily == fontFamily) return;
    setState(() {
      _fontFamily = fontFamily;
      _watchingZoom.invalidateCellMetrics();
      _measuredForFontSize = null;
    });
  }

  void setLineHeight(double lineHeight) {
    final value = lineHeight.clamp(1.0, 2.0);
    if ((_lineHeight - value).abs() < 0.001) return;
    setState(() {
      _lineHeight = value;
      _watchingZoom.invalidateCellMetrics();
      _measuredForFontSize = null;
    });
  }

  void setSidePadding(double padding) {
    final value = padding.clamp(0.0, 16.0);
    if ((_sidePadding - value).abs() < 0.001) return;
    setState(() => _sidePadding = value);
  }

  void setColors(app_theme.TerminalColorScheme colors) {
    setState(() => _colors = colors);
  }

  void setCursorStyle(String style) {
    if (_cursorStyle == style) return;
    setState(() => _cursorStyle = style);
  }

  void setPredictiveEcho(bool enabled) {
    _predictiveEcho.enabled = enabled;
  }

  void setCursorBlink(bool blink) {
    if (_cursorBlink == blink) return;
    setState(() => _cursorBlink = blink);
  }

  /// The blink itself lives in the render object: rebuilding the whole
  /// terminal twice a second only to swap one color meant re-measuring the
  /// font and dropping every cached glyph on each tick.
  Duration? get _blinkInterval =>
      _cursorBlink ? const Duration(milliseconds: 600) : null;

  void requestFit() {
    final renderObject = _terminalViewKey.currentState?.renderTerminal;
    renderObject?.markNeedsLayout();
  }

  void refreshTerminal() {
    _terminalViewKey.currentState?.renderTerminal.markNeedsPaint();
  }

  void scrollToBottom() {
    if (!_scrollController.hasClients) return;
    _scrollController.jumpTo(_restingScrollOffset);
  }

  /// Where the view sits while it follows the output. Not always the end:
  /// while the keyboard slides and the resize is held back, it is where the
  /// resize will leave it.
  double get _restingScrollOffset =>
      _terminalViewKey.currentState?.renderTerminal.restingScrollOffset ??
      _scrollController.position.maxScrollExtent;

  String? _textBeforeCursor() {
    final buffer = _terminal.buffer;
    final y = buffer.absoluteCursorY;
    if (y < 0 || y >= buffer.lines.length) return null;
    return buffer.lines[y].getText(0, buffer.cursorX);
  }

  /// The selection as [selectionText] reads it, so a paragraph a program
  /// wrapped itself pastes as one line. A block selection is a rectangle the
  /// user drew on purpose and comes out exactly as drawn.
  String? get selectedText {
    final selection = _terminalController.selection;
    if (selection == null) return null;
    final buffer = _terminal.buffer;
    if (selection is! BufferRangeLine) return buffer.getText(selection);
    final first = selection.normalized.begin.y;
    return selectionText([
      for (final segment in selection.toSegments())
        if (segment.line >= 0 && segment.line < buffer.height)
          (
            text: buffer.lines[segment.line].getText(
              segment.start,
              segment.end,
            ),
            column: segment.start ?? 0,
            wrapped:
                segment.line != first && buffer.lines[segment.line].isWrapped,
          ),
    ], width: buffer.viewWidth);
  }

  void clearSelection() => _terminalController.clearSelection();

  void copySelection() {
    final text = selectedText;
    if (text == null || text.isEmpty) return;
    unawaited(Clipboard.setData(ClipboardData(text: text)));
  }

  /// `OSC 52 ; Pc ; Pd` - the remote side asking for the clipboard.
  ///
  /// Writes are honoured with a snackbar, so the host can never swap the
  /// clipboard out from under the user unannounced. Reads (`Pd` is `?`) are
  /// always refused: answering one would hand the server whatever the user
  /// last copied.
  ///
  /// Suppressed during replay: that copy already happened, once, live.
  void _handlePrivateOSC(String ps, List<String> args) {
    if (ps != '52' || args.length < 2) return;
    if (_session.replaying) return;
    final payload = args[1];
    if (payload == '?' || payload.isEmpty) return;

    final String text;
    try {
      text = utf8.decode(base64.decode(payload), allowMalformed: true);
    } on FormatException {
      return;
    }
    if (text.isEmpty) return;

    unawaited(Clipboard.setData(ClipboardData(text: text)));
    if (!mounted) return;
    AppNotifications.info(
      context,
      Translations.of(context).terminal.remoteCopied,
    );
  }

  void _onSelectionChanged() {
    final selection = _terminalController.selection;
    if (selection == null) {
      widget.onSelectionStateChanged?.call(false, 0, 0);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _terminalController.selection != null) return;
        setState(() => _selection = null);
      });
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final geometry = _measureSelection();
      if (geometry == null) return;
      setState(() => _selection = geometry);
      final stackDy = _renderOriginInStack().dy;
      widget.onSelectionStateChanged?.call(
        true,
        geometry.begin.dy + stackDy,
        geometry.end.dy + geometry.lineHeight + stackDy,
      );
    });
  }

  /// `RenderTerminal`'s origin within this widget's own coordinate space.
  /// `TerminalView` applies the side padding as a `Container` that wraps the
  /// render object, so `RenderTerminal`'s local (0, 0) is not this widget's
  /// (0, 0) - selection handles and the copy/paste popup are positioned in
  /// this widget's Stack, so their coordinates need this added back in, or
  /// they land short by the side padding.
  Offset _renderOriginInStack() {
    final render = _terminalViewKey.currentState?.renderTerminal;
    final ancestor = context.findRenderObject();
    if (render == null || !render.attached || ancestor == null) {
      return Offset.zero;
    }
    return render.localToGlobal(Offset.zero, ancestor: ancestor);
  }

  /// The cursor cell's top-left corner, one line down so a menu anchored
  /// here sits below the cursor rather than on top of it - same coordinate
  /// space [_renderOriginInStack] puts the selection popup in.
  Rect? _cursorRectInStack() {
    final render = _terminalViewKey.currentState?.renderTerminal;
    if (render == null || !render.attached) return null;
    final origin = render.cursorOffset + _renderOriginInStack();
    return Rect.fromLTWH(
      origin.dx,
      origin.dy,
      render.cellSize.width,
      render.lineHeight,
    );
  }

  Offset? _cursorOffsetInStack() {
    final render = _terminalViewKey.currentState?.renderTerminal;
    if (render == null || !render.attached) return null;
    return render.cursorOffset +
        Offset(0, render.lineHeight) +
        _renderOriginInStack();
  }

  /// Pixel positions of the current selection's ends, in the coordinate space
  /// of the render object. Null when nothing is selected or the terminal has
  /// not been laid out yet.
  _SelectionGeometry? _measureSelection() {
    final selection = _terminalController.selection?.normalized;
    final render = _terminalViewKey.currentState?.renderTerminal;
    if (selection == null || render == null) return null;
    return _SelectionGeometry(
      begin: render.getOffset(selection.begin),
      end: render.getOffset(selection.end),
      beginCell: selection.begin,
      endCell: selection.end,
      lineHeight: render.lineHeight,
      cellWidth: render.cellSize.width,
    );
  }

  /// Handles are positioned in pixels, so they have to follow the scroll.
  void _onScrollChanged() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    widget.onScrollModeChanged?.call(
      position.pixels < _restingScrollOffset - 1,
    );
    if (_selection == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _selection == null) return;
      final geometry = _measureSelection();
      if (geometry != null) setState(() => _selection = geometry);
    });
  }

  /// The center of [cell] in render coordinates - the point to feed back into
  /// [RenderTerminal.selectCharacters] as the fixed end of the selection.
  Offset _cellCenter(RenderTerminal render, CellOffset cell) =>
      render.getOffset(cell) +
      Offset(render.cellSize.width / 2, render.lineHeight / 2);

  /// Dragging one handle keeps the opposite end anchored. The end offset
  /// is exclusive, so step back half a cell to land on the last selected
  /// cell.
  void _onHandleDragStart(bool isBegin) {
    final geometry = _selection;
    final render = _terminalViewKey.currentState?.renderTerminal;
    if (geometry == null || render == null) return;
    _dragAnchorCell = isBegin
        ? render.getCellOffset(
            geometry.end +
                Offset(-geometry.cellWidth / 2, geometry.lineHeight / 2),
          )
        : geometry.beginCell;
  }

  void _onHandleDragUpdate(DragUpdateDetails details) {
    final render = _terminalViewKey.currentState?.renderTerminal;
    final anchor = _dragAnchorCell;
    if (render == null || anchor == null) return;
    final local = render.globalToLocal(details.globalPosition);
    _dragLocal = local;
    render.selectCharacters(_cellCenter(render, anchor), local);
    final geometry = _measureSelection();
    if (geometry != null) setState(() => _selection = geometry);
    _autoScrollTimer ??= Timer.periodic(
      const Duration(milliseconds: 60),
      (_) => _autoScrollTick(),
    );
  }

  /// Belt and braces: a pane torn down mid-drag never gets the pointer-up.
  void _onHandleDragEnd() {
    _autoScrollTimer?.cancel();
    _autoScrollTimer = null;
    _dragLocal = null;
    _dragAnchorCell = null;
    terminalSelectionDragActive.value = false;
  }

  /// While a handle is held near the top or bottom edge, keep scrolling the
  /// scrollback and extending the selection towards it.
  void _autoScrollTick() {
    final local = _dragLocal;
    final anchor = _dragAnchorCell;
    final render = _terminalViewKey.currentState?.renderTerminal;
    if (local == null || anchor == null || render == null) return;
    if (!_scrollController.hasClients) return;

    final lineHeight = render.lineHeight;
    final edge = lineHeight * 1.5;
    final height = render.size.height;
    final delta = local.dy < edge
        ? -lineHeight
        : local.dy > height - edge
        ? lineHeight
        : 0.0;
    if (delta == 0) return;

    final position = _scrollController.position;
    final target = (position.pixels + delta).clamp(
      0.0,
      position.maxScrollExtent,
    );
    if ((target - position.pixels).abs() < 0.5) return;
    _scrollController.jumpTo(target);

    render.selectCharacters(_cellCenter(render, anchor), local);
    final geometry = _measureSelection();
    if (geometry != null) setState(() => _selection = geometry);
  }

  bool get _desktop => isDesktopPlatform;

  /// The one place a key can be kept from the shell. `HardwareKeyboard`
  /// handlers - the app's shortcuts, and anything else listening there -
  /// see a key first, but the terminal is handed it all the same and would
  /// send Ctrl+Shift+T on as ^T; here it is taken instead.
  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    final own = widget.onKeyEvent?.call(node, event);
    if (own != null && own != KeyEventResult.ignored) return own;
    if (_desktop && AppCommands.instance.claims(event)) {
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  bool _bellFlash = false;
  Timer? _bellTimer;

  /// A phone buzzes; a desktop has nothing to buzz, so the screen blinks
  /// once instead - quietly, the way a terminal's visual bell does.
  void _onBell() {
    if (platformHas(PlatformFeature.haptics)) {
      unawaited(HapticFeedback.mediumImpact());
      return;
    }
    if (!mounted) return;
    setState(() => _bellFlash = true);
    _bellTimer?.cancel();
    _bellTimer = Timer(const Duration(milliseconds: 120), () {
      if (mounted) setState(() => _bellFlash = false);
    });
  }

  bool get _isZoomModifierPressed {
    final keyboard = HardwareKeyboard.instance;
    return isMacOSPlatform ? keyboard.isMetaPressed : keyboard.isControlPressed;
  }

  /// Ctrl and the wheel - Cmd on a Mac - is the pinch of a desktop, and
  /// trackpad pinch arrives as [PointerScaleEvent].
  void _onPointerSignal(PointerSignalEvent event) {
    if (!_desktop) return;
    if (widget.fixedSize != null) {
      if (event is PointerScaleEvent) {
        if (event.scale <= 0 || (event.scale - 1.0).abs() < 1e-6) return;
        setState(
          () => _watchingZoom.zoomAround(
            factor: event.scale,
            focalInPane: event.localPosition,
          ),
        );
        return;
      }
      if (event is PointerScrollEvent &&
          _isZoomModifierPressed &&
          event.scrollDelta.dy != 0) {
        final factor = event.scrollDelta.dy < 0 ? 1.15 : 1 / 1.15;
        setState(
          () => _watchingZoom.zoomAround(
            factor: factor,
            focalInPane: event.localPosition,
          ),
        );
      }
      return;
    }
    if (event is! PointerScrollEvent) return;
    if (!_isZoomModifierPressed || event.scrollDelta.dy == 0) return;
    final next = (_fontSize + (event.scrollDelta.dy < 0 ? 1 : -1))
        .clamp(8.0, 24.0)
        .toDouble();
    if (next == _fontSize) return;
    setState(() => _fontSize = next);
    widget.onFontSizeChanged?.call(next);
  }

  /// The right-click menu, the desktop's way to the clipboard. The keys it
  /// shows are what [desktopTerminalShortcuts] binds: Cmd on a Mac;
  /// elsewhere plain Ctrl for copy and paste, Ctrl+Shift for select-all.
  /// The middle button pastes, as it does in every terminal on Linux: the
  /// text selected in this terminal, the closest the app gets to the X
  /// primary selection, or the clipboard when nothing is selected. A program
  /// with mouse reporting on gets the click instead and never calls this.
  Future<void> _onMiddleClick(TapDownDetails details, CellOffset offset) async {
    final selected = selectedText;
    focusTerminal();
    if (selected != null && selected.isNotEmpty) {
      _terminal.paste(selected);
      return;
    }
    await pasteFromClipboard();
  }

  /// Pastes the clipboard's text, or - with no text there - hands its image
  /// to [TerminalPane.onPasteImage]. Text wins when there is both: a copied
  /// path or command is what a paste has always meant.
  Future<void> pasteFromClipboard() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    if (!mounted) return;
    if (text != null && text.isNotEmpty) {
      _terminal.paste(text);
      clearSelection();
      return;
    }
    final onImage = widget.onPasteImage;
    if (onImage == null) return;
    final image = await widget.readImage();
    if (!mounted || image == null) return;
    clearSelection();
    await onImage(image);
  }

  Future<void> _onSecondaryTapDown(
    TapDownDetails details,
    CellOffset offset,
  ) async {
    final t = Translations.of(context);
    final hasSelection = (selectedText ?? '').isNotEmpty;
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (overlay == null) return;
    final at = overlay.globalToLocal(details.globalPosition);
    String keys(LogicalKeyboardKey key) {
      final activator = isMacOSPlatform
          ? SingleActivator(key, meta: true)
          : SingleActivator(
              key,
              control: true,
              shift: key == LogicalKeyboardKey.keyA,
            );
      return AppCommands.describeActivator(activator);
    }

    PopupMenuItem<String> item(
      String value,
      String label,
      IconData icon, {
      String? shortcut,
      bool enabled = true,
    }) => PopupMenuItem<String>(
      value: value,
      enabled: enabled,
      height: 36,
      child: Row(
        children: [
          Icon(icon, size: app_theme.AppTheme.icon16),
          const SizedBox(width: app_theme.AppTheme.space10),
          Expanded(child: Text(label)),
          if (shortcut != null) ...[
            const SizedBox(width: app_theme.AppTheme.space24),
            Text(
              shortcut,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).hintColor,
              ),
            ),
          ],
        ],
      ),
    );

    final choice = await showMenu<String>(
      context: context,
      popUpAnimationStyle: app_theme.AppTheme.popUpAnimation,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(at.dx, at.dy, 0, 0),
        Offset.zero & overlay.size,
      ),
      items: [
        item(
          'copy',
          t.contextMenu.copy,
          PhosphorIconsRegular.copy,
          shortcut: keys(LogicalKeyboardKey.keyC),
          enabled: hasSelection,
        ),
        item(
          'paste',
          t.contextMenu.paste,
          PhosphorIconsRegular.clipboardText,
          shortcut: keys(LogicalKeyboardKey.keyV),
        ),
        item(
          'selectAll',
          t.contextMenu.selectAll,
          PhosphorIconsRegular.selectionAll,
          shortcut: keys(LogicalKeyboardKey.keyA),
        ),
        const PopupMenuDivider(height: 8),
        item(
          'find',
          t.contextMenu.find,
          PhosphorIconsRegular.magnifyingGlass,
          shortcut: AppCommands.shortcutLabel(AppCommand.findInTerminal),
        ),
        if (hasSelection)
          item(
            'clear',
            t.contextMenu.clearSelection,
            PhosphorIconsRegular.selectionSlash,
          ),
      ],
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'copy':
        copySelection();
      case 'paste':
        await pasteFromClipboard();
      case 'selectAll':
        _terminalController.selectAll(_terminal.buffer);
      case 'find':
        openSearch();
      case 'clear':
        clearSelection();
    }
    focusTerminal();
  }

  /// A tap on a link or inside a mouse-reporting TUI leaves the keyboard as it
  /// was: raising it would push a link out from under its preview or pop the
  /// keyboard on every TUI button click, and closing it would fight typing
  /// inside the TUI. The view raises it on this same tap, right after this,
  /// so focus is shut off until the next frame; [_onPointerUp] has already
  /// queued its blur.
  void _onTapUp(TapUpDetails details, CellOffset offset) {
    final url = offset.y < _terminal.buffer.lines.length
        ? () {
            final (first, line) = _lineAround(_terminal.buffer, offset.y);
            return linkAt(line, offset.y - first, offset.x);
          }()
        : null;
    if (url != null) {
      _suppressTapKeyboard();
      widget.onLinkDetected?.call(url, details.localPosition.dy);
      return;
    }
    if (terminalSettings.mouseKeyboardGuard.value &&
        _terminal.mouseMode != MouseMode.none) {
      _suppressTapKeyboard();
    }
  }

  /// Prevents the view's own tap handler from raising the soft keyboard for
  /// this tap, including stale focus left behind after the system Back button
  /// hid the keyboard without unfocusing.
  void _suppressTapKeyboard() {
    _leaveKeyboardAlone = true;
    if (!isDesktopPlatform && _focusNode.hasFocus && !_isKeyboardVisible) {
      _focusNode.unfocus();
    }
    if (!_focusNode.hasFocus) {
      _focusNode.canRequestFocus = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focusNode.canRequestFocus = true;
      });
    }
  }

  int? _tapPointer;
  Offset _tapDownPosition = Offset.zero;
  bool _tapDownKeyboardUp = false;
  bool _leaveKeyboardAlone = false;

  bool get _isKeyboardVisible {
    final view = View.maybeOf(context);
    if (view != null && view.viewInsets.bottom > 0) return true;
    final mediaInsets = MediaQuery.maybeViewInsetsOf(context);
    if (mediaInsets != null && mediaInsets.bottom > 0) return true;
    return false;
  }

  void _onPointerDown(PointerDownEvent event) {
    if (_desktop && event.buttons == kPrimaryButton && !_focusNode.hasFocus) {
      focusTerminal();
    }
    if (_tapPointer != null) {
      _tapPointer = null;
      return;
    }
    _tapPointer = event.pointer;
    _tapDownPosition = event.position;
    _tapDownKeyboardUp = _isKeyboardVisible;
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (event.pointer != _tapPointer) return;
    if ((event.position - _tapDownPosition).distance > kTouchSlop) {
      _tapPointer = null;
    }
  }

  /// The view requests the keyboard on this same pointer, so this closes
  /// it after unless the tap landed on a link or a mouse-reporting TUI.
  void _onPointerUp(PointerUpEvent event) {
    if (event.pointer != _tapPointer) return;
    _tapPointer = null;
    _leaveKeyboardAlone = false;
    if (!_tapDownKeyboardUp) return;
    if (_terminalController.selection != null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          _leaveKeyboardAlone ||
          (terminalSettings.mouseKeyboardGuard.value &&
              _terminal.mouseMode != MouseMode.none)) {
        return;
      }
      blurTerminal();
    });
  }

  TerminalTheme get _terminalTheme => TerminalTheme(
    cursor: _colors.cursor,
    selection: _colors.selection,
    foreground: _colors.foreground,
    background: _colors.background,
    black: _colors.black,
    red: _colors.red,
    green: _colors.green,
    yellow: _colors.yellow,
    blue: _colors.blue,
    magenta: _colors.magenta,
    cyan: _colors.cyan,
    white: _colors.white,
    brightBlack: _colors.brightBlack,
    brightRed: _colors.brightRed,
    brightGreen: _colors.brightGreen,
    brightYellow: _colors.brightYellow,
    brightBlue: _colors.brightBlue,
    brightMagenta: _colors.brightMagenta,
    brightCyan: _colors.brightCyan,
    brightWhite: _colors.brightWhite,
    searchHitBackground: _colors.selection,
    searchHitBackgroundCurrent: _colors.cursor,
    searchHitForeground: _colors.background,
  );

  TerminalCursorType get _terminalCursorType => switch (_cursorStyle) {
    'bar' => TerminalCursorType.verticalBar,
    'underline' => TerminalCursorType.underline,
    _ => TerminalCursorType.block,
  };

  /// The search bar stands above the terminal and takes its own height,
  /// rather than lying over the top rows: what a search most often finds is
  /// in the lines just printed, and on a short screen those were exactly the
  /// ones under the bar. The terminal is a few rows shorter while it is open.
  ///
  /// The column is there whether or not the bar is, so the terminal keeps
  /// its place in the tree - and its state - as the bar comes and goes.
  @override
  Widget build(BuildContext context) {
    final terminal = LayoutBuilder(
      builder: (context, constraints) => _build(context, constraints.biggest),
    );
    return Column(
      children: [
        if (_searchOpen)
          TerminalSearchBar(
            controller: _searchField,
            focusNode: _searchFocus,
            total: _searchMatches.length,
            current: _searchIndex,
            caseSensitive: _searchCaseSensitive,
            onChanged: (_) => _runSearch(reveal: true),
            onToggleCase: () {
              _searchCaseSensitive = !_searchCaseSensitive;
              _runSearch(reveal: true);
            },
            onOlder: () => _stepSearch(-1),
            onNewer: () => _stepSearch(1),
            onClose: _closeSearch,
          ),
        Expanded(child: terminal),
      ],
    );
  }

  /// All the bundled font fallback options are Nerd Font variants - same
  /// monospace glyphs as the plain font, plus the Powerline/Devicons/icon
  /// glyph sets full-screen TUIs rely on. Nerd Fonts patches in specific
  /// icon sets, not general Unicode symbol blocks though, so plain symbols
  /// like the media glyphs (⏵⏸⏹, U+23xx) still miss - verified with
  /// `hb-shape` that Hack Nerd Font Mono has no glyph for them at all;
  /// "Noto Sans Symbols2" is what actually covers that block.
  ///
  /// Bottom padding leaves a little breathing room below the last line, or
  /// the prompt sits flush against the toolbar right below it, and scales
  /// with line height so a looser setting actually loosens the bottom edge
  /// too, not just the gaps between lines above it. Focus (and the
  /// keyboard with it) should only ever come from an explicit tap on the
  /// terminal, never from mounting, reconnecting or switching tabs, so
  /// `autofocus` stays off. The tap-toggles-keyboard overlay is a
  /// `Listener`, not a detector, so the view's own tap recogniser wins the
  /// arena against it.
  ///
  /// A desktop gets a right-click menu where a phone has its own selection
  /// bubble, and its clipboard keys from [desktopTerminalShortcuts]: off a
  /// Mac plain Ctrl+A and Ctrl+V belong to the shell (line start, tmux's
  /// prefix, literal next) and were being swallowed as select-all and
  /// paste. Selection handles are for a finger; a mouse drags the selection
  /// itself, so a desktop draws none.
  Widget _build(BuildContext context, Size viewportSize) {
    final availableHeight = viewportSize.height;
    final fixed = widget.fixedSize;
    final baseBottomPadding = terminalBottomPadding(
      availableHeight: availableHeight,
      lineHeight: _lineHeight,
      cellHeight: _fontSize * _lineHeight,
    );
    if (fixed != null) {
      _watchingZoom.configure(
        fixedSize: fixed,
        viewportSize: viewportSize,
        baseFontSize: _fontSize,
        lineHeight: _lineHeight,
        sidePadding: _sidePadding,
        bottomPadding: baseBottomPadding,
      );
      _scheduleWatchingMeasure();
    }
    final view = TerminalView(
      _terminal,
      key: _terminalViewKey,
      autoResize: fixed == null,
      readOnly: fixed != null,
      controller: _terminalController,
      onKeyEvent: _onKeyEvent,
      scrollController: _scrollController,
      onSelectionDragChanged: (active) =>
          terminalSelectionDragActive.value = active,
      focusNode: _focusNode,
      theme: _terminalTheme,
      textScaler: app_theme.AppTheme.terminalTextScaler(context),
      textStyle: TerminalStyle(
        fontSize: fixed == null ? _fontSize : _watchingZoom.renderedFontSize,
        height: _lineHeight,
        fontFamily: _fontFamily,
        fontFamilyFallback: const [
          'Roboto Mono',
          'Noto Sans Symbols2',
          'Menlo',
          'Monaco',
          'Consolas',
          'Liberation Mono',
          'Courier New',
          'Noto Sans Mono CJK SC',
          'Noto Sans Mono CJK TC',
          'Noto Sans Mono CJK KR',
          'Noto Sans Mono CJK JP',
          'Noto Sans Mono CJK HK',
          'Noto Color Emoji',
          'Noto Sans Symbols',
          'monospace',
          'sans-serif',
        ],
      ),
      padding: fixed == null
          ? EdgeInsets.fromLTRB(
              _sidePadding,
              0,
              _sidePadding,
              baseBottomPadding,
            )
          : EdgeInsets.fromLTRB(
              _watchingZoom.renderedSidePadding,
              0,
              _watchingZoom.renderedSidePadding,
              _watchingZoom.renderedBottomPadding,
            ),
      autofocus: false,
      deleteDetection: true,
      naturalText: widget.naturalText,
      keyboardType: TextInputType.text,
      keyboardAppearance: Brightness.dark,
      cursorType: _terminalCursorType,
      blinkInterval: _blinkInterval,
      resizeSettleDelay: kTerminalResizeSettleDelay,
      glyphAtlas: terminalGlyphAtlas.value,
      simulateScroll: true,
      onTapUp: _onTapUp,
      onSecondaryTapDown: _desktop ? _onSecondaryTapDown : null,
      onTertiaryTapDown: _desktop ? _onMiddleClick : null,
      shortcuts: _desktop ? desktopTerminalShortcuts() : null,
      foregroundPainter: _linkUnderlines(
        _terminal,
        _colors.foreground.withValues(alpha: 0.6),
      ),
    );
    final selection = _selection;

    return ColoredBox(
      color: _colors.background,
      child: Stack(
        children: [
          Positioned.fill(
            child: Listener(
              onPointerSignal: _onPointerSignal,
              onPointerDown: _onPointerDown,
              onPointerMove: _onPointerMove,
              onPointerUp: _onPointerUp,
              onPointerCancel: (_) => _tapPointer = null,
              child: fixed != null
                  ? _buildWatchingView(view)
                  : GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onScaleStart: (_) {
                        _scaleStartFontSize = _fontSize;
                        _scalePreviewFontSize = null;
                      },
                      onScaleUpdate: (details) {
                        if (details.pointerCount < 2) return;
                        final value = (_scaleStartFontSize * details.scale)
                            .clamp(8.0, 24.0);
                        final preview = _scalePreviewFontSize ?? _fontSize;
                        if ((preview - value).abs() < 0.01) return;
                        setState(() => _scalePreviewFontSize = value);
                      },
                      onScaleEnd: (_) {
                        final value = _scalePreviewFontSize;
                        if (value == null) return;
                        setState(() {
                          _fontSize = value;
                          _scalePreviewFontSize = null;
                        });
                        widget.onFontSizeChanged?.call(value);
                      },
                      child: Transform.scale(
                        scale: (_scalePreviewFontSize ?? _fontSize) / _fontSize,
                        child: _desktop
                            ? Actions(
                                actions: {
                                  CopyIfSelectedIntent: _CopyIfSelectedAction(
                                    this,
                                  ),
                                  TerminalPasteIntent: _TerminalPasteAction(
                                    this,
                                  ),
                                },
                                child: view,
                              )
                            : view,
                      ),
                    ),
            ),
          ),

          if (kFrameStats)
            const Positioned(
              top: app_theme.AppTheme.space4,
              right: app_theme.AppTheme.space4,
              child: FrameStatsOverlay(),
            ),
          if (_bellFlash)
            Positioned.fill(
              child: IgnorePointer(
                child: ColoredBox(
                  key: const ValueKey('terminalBellFlash'),
                  color: _colors.foreground.withValues(alpha: 0.08),
                ),
              ),
            ),
          if (selection != null && !_desktop) ...[
            _buildSelectionHandle(
              isBegin: true,
              anchor:
                  selection.begin.translate(0, selection.lineHeight) +
                  _renderOriginInStack(),
            ),
            _buildSelectionHandle(
              isBegin: false,
              anchor:
                  selection.end.translate(0, selection.lineHeight) +
                  _renderOriginInStack(),
            ),
          ],
        ],
      ),
    );
  }

  /// A draggable selection handle sitting just below the line it belongs to,
  /// with its pointed corner touching [anchor].
  ///
  /// Wrapped in a [Listener] rather than relying on the gesture detector
  /// alone: pointer events walk the hit-test path inwards first, so this
  /// runs before the swipe's listener further up the tree ever sees the
  /// touch.
  Widget _buildSelectionHandle({
    required bool isBegin,
    required Offset anchor,
  }) {
    const touchSize = 40.0;
    const knobSize = 18.0;
    const radius = Radius.circular(knobSize);
    return Positioned(
      left: anchor.dx - (isBegin ? touchSize : 0),
      top: anchor.dy,
      child: Listener(
        onPointerDown: (_) => terminalSelectionDragActive.value = true,
        onPointerUp: (_) => terminalSelectionDragActive.value = false,
        onPointerCancel: (_) => terminalSelectionDragActive.value = false,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (_) => _onHandleDragStart(isBegin),
          onPanUpdate: _onHandleDragUpdate,
          onPanEnd: (_) => _onHandleDragEnd(),
          onPanCancel: _onHandleDragEnd,
          child: SizedBox.square(
            dimension: touchSize,
            child: Align(
              alignment: isBegin ? Alignment.topRight : Alignment.topLeft,
              child: Container(
                width: knobSize,
                height: knobSize,
                decoration: BoxDecoration(
                  color: _colors.cursor,
                  borderRadius: BorderRadius.only(
                    topLeft: isBegin ? radius : Radius.zero,
                    topRight: isBegin ? Radius.zero : radius,
                    bottomLeft: radius,
                    bottomRight: radius,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  double _scaleStartFontSize = 12;
  double? _scalePreviewFontSize;

  final _watchingZoom = WatchingZoom();
  Offset _lastWatchingFocal = Offset.zero;
  Offset _doubleTapPosition = Offset.zero;
  double? _measuredForFontSize;
  bool _watchingMeasureScheduled = false;

  /// Wraps [view] with watching zoom/pan transforms and gestures.
  ///
  /// While zoomed out to fit, single-finger drags pass through to the
  /// terminal (scrollback, selection) and two-finger pinches zoom. Once zoomed
  /// in, pointers to [view] are blocked so one-finger drags pan cleanly.
  Widget _buildWatchingView(Widget view) {
    final gridSize = _watchingZoom.committedGridSize;
    final sizedView = SizedBox(
      width: gridSize.width,
      height: gridSize.height,
      child: IgnorePointer(ignoring: _watchingZoom.isZoomedIn, child: view),
    );
    final transformed = ClipRect(
      child: OverflowBox(
        alignment: Alignment.topLeft,
        minWidth: 0,
        maxWidth: double.infinity,
        minHeight: 0,
        maxHeight: double.infinity,
        child: Transform.translate(
          offset: -_watchingZoom.panOffset,
          child: Transform.scale(
            scale: _watchingZoom.displayScale,
            alignment: Alignment.topLeft,
            child: sizedView,
          ),
        ),
      ),
    );
    final gestures = <Type, GestureRecognizerFactory>{
      _WatchingScaleGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<_WatchingScaleGestureRecognizer>(
            () => _WatchingScaleGestureRecognizer(
              allowSingleFingerPan: _watchingZoom.isZoomedIn,
              debugOwner: this,
            ),
            (_WatchingScaleGestureRecognizer instance) {
              instance
                ..allowSingleFingerPan = _watchingZoom.isZoomedIn
                ..onStart = (details) {
                  _watchingZoom.startGesture();
                  _lastWatchingFocal = details.localFocalPoint;
                }
                ..onUpdate = (details) {
                  if (details.pointerCount < 2 && !_watchingZoom.isZoomedIn) {
                    return;
                  }
                  setState(() {
                    _watchingZoom.updateGesture(
                      scale: details.scale,
                      focalInPane: details.localFocalPoint,
                      previousFocalInPane: _lastWatchingFocal,
                    );
                    _lastWatchingFocal = details.localFocalPoint;
                  });
                }
                ..onEnd = (_) {
                  setState(() => _watchingZoom.endGesture());
                };
            },
          ),
      DoubleTapGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<DoubleTapGestureRecognizer>(
            () => DoubleTapGestureRecognizer(debugOwner: this),
            (DoubleTapGestureRecognizer instance) {
              instance
                ..onDoubleTapDown = (details) {
                  _doubleTapPosition = details.localPosition;
                }
                ..onDoubleTap = () {
                  setState(
                    () => _watchingZoom.toggleDoubleTap(_doubleTapPosition),
                  );
                };
            },
          ),
    };
    _syncZoomedIn();
    final interactive = Stack(
      children: [
        Positioned.fill(
          child: RawGestureDetector(
            behavior: _watchingZoom.isZoomedIn
                ? HitTestBehavior.opaque
                : HitTestBehavior.translucent,
            gestures: gestures,
            child: Stack(
              key: _watchingOverlayKey,
              children: [
                Positioned.fill(child: transformed),
                _CursorBadge(
                  terminal: _terminal,
                  scroll: _scrollController,
                  icon: widget.holderIcon,
                  locate: _holderCursor,
                ),
              ],
            ),
          ),
        ),
        if (_watchingZoom.isZoomedIn)
          Positioned(
            right: app_theme.AppTheme.space12,
            bottom: app_theme.AppTheme.space12,
            child: _FitButton(onPressed: () => setState(_watchingZoom.fit)),
          ),
      ],
    );
    return _desktop
        ? Actions(
            actions: {
              CopyIfSelectedIntent: _CopyIfSelectedAction(this),
              TerminalPasteIntent: _TerminalPasteAction(this),
            },
            child: interactive,
          )
        : interactive;
  }
}

/// The holder's pin on its cursor: an accent circle with its device's icon
/// and a point aimed down at the cursor cell, standing just above it so the
/// character being typed stays visible. Follows output and scrolling.
class _CursorBadge extends StatefulWidget {
  const _CursorBadge({
    required this.terminal,
    required this.scroll,
    required this.icon,
    required this.locate,
  });

  final Terminal terminal;
  final ScrollController scroll;
  final IconData? icon;
  final Rect? Function() locate;

  @override
  State<_CursorBadge> createState() => _CursorBadgeState();
}

class _CursorBadgeState extends State<_CursorBadge> {
  @override
  void initState() {
    super.initState();
    widget.terminal.addListener(_moved);
    widget.scroll.addListener(_moved);
  }

  @override
  void dispose() {
    widget.terminal.removeListener(_moved);
    widget.scroll.removeListener(_moved);
    super.dispose();
  }

  Rect? _shown;

  void _moved() {
    if (mounted) setState(() {});
  }

  /// The cursor is measured on the layout of the frame before, and a zoom
  /// that just re-rendered the terminal moves it after that: checked again
  /// once the frame is laid out, the pin catches up rather than staying a
  /// frame behind until the next output.
  void _recheckAfterLayout() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.locate() != _shown) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final cursor = widget.locate();
    _shown = cursor;
    _recheckAfterLayout();
    if (cursor == null) return const SizedBox.shrink();
    final colors = context.colors;
    const head = app_theme.AppTheme.icon20;
    const tail = Size(app_theme.AppTheme.space8, app_theme.AppTheme.space6);
    return Positioned(
      key: const ValueKey('holderCursor'),
      left: cursor.center.dx - head / 2,
      top: cursor.top - head - tail.height + app_theme.AppTheme.space2,
      child: IgnorePointer(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: head,
              height: head,
              decoration: BoxDecoration(
                color: colors.primary,
                shape: BoxShape.circle,
              ),
              child: Icon(
                widget.icon ?? PhosphorIconsFill.user,
                size: app_theme.AppTheme.icon12,
                color: colors.onPrimary,
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -app_theme.AppTheme.space2),
              child: CustomPaint(
                size: tail,
                painter: _PinTailPainter(colors.primary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The point of the pin, aimed down at the cursor cell.
class _PinTailPainter extends CustomPainter {
  _PinTailPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PinTailPainter oldDelegate) => oldDelegate.color != color;
}

/// Zooms a watching pane all the way out again, for when pinching back
/// down is more work than a tap.
class _FitButton extends StatelessWidget {
  const _FitButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Material(
      key: const ValueKey('watchingFit'),
      color: colors.surfaceElevated,
      shape: CircleBorder(
        side: BorderSide(
          color: colors.surfaceBorder,
          width: app_theme.AppTheme.hairline,
        ),
      ),
      child: IconButton(
        tooltip: Translations.of(context).terminal.control.showAll,
        icon: Icon(
          PhosphorIconsRegular.arrowsIn,
          size: app_theme.AppTheme.icon20,
          color: colors.textPrimary,
        ),
        onPressed: onPressed,
      ),
    );
  }
}

/// Scale recogniser that stays out of single-finger drags at fitted zoom so
/// scrollback scrolling and selection still reach `TerminalView`.
class _WatchingScaleGestureRecognizer extends ScaleGestureRecognizer {
  _WatchingScaleGestureRecognizer({
    required this.allowSingleFingerPan,
    super.debugOwner,
  });

  bool allowSingleFingerPan;

  @override
  void handleEvent(PointerEvent event) {
    super.handleEvent(event);
    if (event is PointerDownEvent && pointerCount >= 2) {
      super.resolve(GestureDisposition.accepted);
    }
  }

  @override
  void resolve(GestureDisposition disposition) {
    if (!allowSingleFingerPan &&
        disposition == GestureDisposition.accepted &&
        pointerCount < 2) {
      return;
    }
    super.resolve(disposition);
  }
}

class _SelectionGeometry {
  const _SelectionGeometry({
    required this.begin,
    required this.end,
    required this.beginCell,
    required this.endCell,
    required this.lineHeight,
    required this.cellWidth,
  });

  /// Top-left pixel of the first selected cell.
  final Offset begin;

  /// Top-left pixel of the cell just past the last selected one.
  final Offset end;

  final CellOffset beginCell;
  final CellOffset endCell;
  final double lineHeight;
  final double cellWidth;
}

/// Underlines the web addresses on the rows in view, so it shows what a tap
/// would open. `terminal_view` draws no underline of its own.
TerminalForegroundPainter _linkUnderlines(Terminal terminal, Color color) =>
    (canvas, origin, render, first, last) {
      final lineHeight = render.lineHeight;
      final paint = Paint()
        ..color = color
        ..strokeWidth = 1;
      var y = first;
      while (y <= last) {
        final (top, line) = _lineAround(terminal.buffer, y);
        final spans = linkSpans(line);
        for (var i = 0; i < line.length; i++) {
          final row = top + i;
          if (row < first || row > last) continue;
          for (final (start, end) in spans[i]) {
            final from = origin + render.getOffset(CellOffset(start, row));
            final to = origin + render.getOffset(CellOffset(end, row));
            final baseline = from.dy + lineHeight - 1.5;
            canvas.drawLine(
              Offset(from.dx, baseline),
              Offset(to.dx, baseline),
              paint,
            );
          }
        }
        y = top + line.length;
      }
    };

/// The first row of the line [y] belongs to, and the line's slices: a link
/// the terminal's wrap, or a full-screen program's own break, split across
/// rows has to be read across them. A line runs at most [_maxLineRows] either
/// way, so a screen of dump output is not walked whole on every paint.
(int, List<LineSlice>) _lineAround(Buffer buffer, int y) {
  final lines = buffer.lines;
  bool joins(int row) =>
      row > 0 &&
      row < lines.length &&
      continuesLine(
        lines[row - 1].getText(),
        lines[row].getText(),
        wrapped: lines[row].isWrapped,
        prevWrapped: lines[row - 1].isWrapped,
        width: buffer.viewWidth,
      );
  var first = y;
  while (y - first < _maxLineRows && joins(first)) {
    first--;
  }
  var last = y;
  while (last - y < _maxLineRows && joins(last + 1)) {
    last++;
  }
  return (
    first,
    lineSlices(
      [for (var i = first; i <= last; i++) lines[i].getText()],
      [for (var i = first; i <= last; i++) lines[i].isWrapped],
    ),
  );
}

const _maxLineRows = 16;

/// Pastes what the clipboard holds: its text, as the terminal always did,
/// or - with no text there - an image, which goes up to the server and comes
/// back as its path ([TerminalPane.onPasteImage]).
class TerminalPasteIntent extends Intent {
  const TerminalPasteIntent();
}

class _TerminalPasteAction extends Action<TerminalPasteIntent> {
  _TerminalPasteAction(this.state);

  final _TerminalPaneState state;

  @override
  Object? invoke(TerminalPasteIntent intent) {
    unawaited(state.pasteFromClipboard());
    return null;
  }
}

/// Copies the terminal's selection - and only claims the key when there is
/// one, so a Ctrl+C with nothing selected still reaches the shell as the
/// interrupt it has always been there.
class CopyIfSelectedIntent extends Intent {
  const CopyIfSelectedIntent();
}

/// Copies and then drops the selection: copied is done with, so the next
/// Ctrl+C is an interrupt again, as in every terminal that copies on it.
class _CopyIfSelectedAction extends Action<CopyIfSelectedIntent> {
  _CopyIfSelectedAction(this.state);

  final _TerminalPaneState state;

  @override
  bool isEnabled(CopyIfSelectedIntent intent) =>
      (state.selectedText ?? '').isNotEmpty;

  @override
  Object? invoke(CopyIfSelectedIntent intent) {
    state.copySelection();
    state.clearSelection();
    return null;
  }
}

/// The terminal's own clipboard keys on a desktop.
///
/// Off a Mac, Ctrl+C copies when something is selected and is the shell's
/// interrupt when nothing is, and Ctrl+V pastes - what people expect from a
/// desktop app - with Ctrl+Shift+C/V and Shift+Insert as every terminal there
/// has them. On a Mac it is Cmd, and Ctrl stays the shell's entirely.
/// Select-all is never plain Ctrl+A: that is the shell's line start and
/// tmux's prefix.
Map<ShortcutActivator, Intent> desktopTerminalShortcuts() {
  if (isMacOSPlatform) {
    return {
      const SingleActivator(LogicalKeyboardKey.keyC, meta: true):
          CopySelectionTextIntent.copy,
      const SingleActivator(LogicalKeyboardKey.keyV, meta: true):
          const TerminalPasteIntent(),
      const SingleActivator(LogicalKeyboardKey.keyA, meta: true):
          const SelectAllTextIntent(SelectionChangedCause.keyboard),
    };
  }
  return {
    const SingleActivator(LogicalKeyboardKey.keyC, control: true):
        const CopyIfSelectedIntent(),
    const SingleActivator(LogicalKeyboardKey.keyV, control: true):
        const TerminalPasteIntent(),
    const SingleActivator(LogicalKeyboardKey.keyC, control: true, shift: true):
        CopySelectionTextIntent.copy,
    const SingleActivator(LogicalKeyboardKey.keyV, control: true, shift: true):
        const TerminalPasteIntent(),
    const SingleActivator(LogicalKeyboardKey.insert, shift: true):
        const TerminalPasteIntent(),
    const SingleActivator(LogicalKeyboardKey.keyA, control: true, shift: true):
        const SelectAllTextIntent(SelectionChangedCause.keyboard),
  };
}
