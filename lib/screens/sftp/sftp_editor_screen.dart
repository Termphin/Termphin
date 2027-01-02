import 'dart:async';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:re_editor/re_editor.dart' as re;

import '../../i18n/strings.g.dart';
import '../../models/active_session.dart';
import '../../services/analytics/analytics_service.dart';
import '../../services/settings/editor_settings.dart';
import '../../services/sftp/editor_document.dart';
import '../../services/sftp/sftp_service.dart';
import '../../theme/theme.dart';
import '../../utils/editor_languages.dart';
import '../../utils/editor_limits.dart';
import '../../utils/file_type.dart';
import '../../utils/format_size.dart';
import '../../utils/platform_info.dart';
import '../../utils/sftp_error_handler.dart';
import '../../utils/sftp_path.dart';
import '../../widgets/sftp/code_editor_style.dart';
import '../../widgets/sftp/editor_find_bar.dart';
import '../../widgets/sftp/editor_key_row.dart';
import '../../widgets/sftp/editor_selection_toolbar.dart';
import '../../widgets/sftp/markdown_view.dart';
import '../../widgets/sftp/root_password_dialog.dart';
import '../../widgets/terminal/pinch_font_zoom.dart';
import '../../widgets/ui/app_dropdown.dart';
import '../../widgets/ui/app_notifications.dart';
import '../../widgets/ui/app_sheet.dart';
import '../../widgets/ui/confirm_dialog.dart';
import '../../widgets/ui/empty_state.dart';
import '../../widgets/ui/info_note.dart';
import '../../widgets/ui/save_shortcuts.dart';
import '../../widgets/ui/shortcut_hint.dart';
import '../../widgets/ui/tag_chip.dart';
import '../../widgets/ui/text_input_dialog.dart';

/// Files larger than this are shown without syntax highlighting to keep the
/// editor responsive.
const _kMaxHighlightChars = 1024 * 1024;

/// Ctrl+G, the key editors on every system have for it.
const kGoToLineShortcut = SingleActivator(
  LogicalKeyboardKey.keyG,
  control: true,
);

class SftpEditorScreen extends StatefulWidget {
  final ActiveSessionView session;
  final SftpName fileItem;
  final String path;
  final SftpService? sftp;

  /// Called after each save that reached the server, so the file list
  /// behind the editor can show the new size and date.
  final VoidCallback? onSaved;

  /// Shows a Markdown file as it reads rather than as it is written.
  final bool startInPreview;

  /// Shows the end of a file that is too long to edit, in place of this.
  final VoidCallback? onShowEnd;

  const SftpEditorScreen({
    super.key,
    required this.session,
    required this.fileItem,
    required this.path,
    this.sftp,
    this.onSaved,
    this.startInPreview = false,
    this.onShowEnd,
  });

  @override
  State<SftpEditorScreen> createState() => _SftpEditorScreenState();
}

class _SftpEditorScreenState extends State<SftpEditorScreen> {
  late final SftpService _sftp;

  /// The file can only be opened or saved as root, and the password sudo took
  /// for it, null where it asks for none. Both last as long as this screen.
  bool _asRoot = false;
  String? _rootPassword;

  /// This account may not read the file, which root could.
  bool _rootCouldOpen = false;

  /// Set when the file is too long to hold, which its end is not.
  bool _tooLarge = false;

  late bool _previewing = widget.startInPreview;

  bool get _isMarkdown =>
      previewKindOf(widget.fileItem.filename) == PreviewKind.markdown;
  final _selectionToolbar = editorSelectionToolbar();
  final _editorFocus = FocusNode(debugLabel: 'sftpEditor');

  /// The channel this screen opened itself; one handed in is the browser's.
  SftpService? _ownSftp;
  final _editorScrollController = re.CodeScrollController();
  re.CodeLineEditingController? _ctrl;
  re.CodeFindController? _find;
  bool _isLoading = true;
  bool _isSaving = false;
  String _error = '';
  int _contentLength = 0;
  String _firstLine = '';

  /// The lines as they are on the server, for telling an edit from none.
  List<String> _savedLines = const [];

  /// What was read, for writing it back the same way. Null until loaded.
  EditorDocument? _document;

  /// The live size while a pinch is under way; the setting only takes the
  /// size a pinch settles on.
  double _fontSize = editorSettings.fontSize.value;
  Timer? _fontSizeSave;
  int? _loadedMtime;

  /// Whether the buffer differs from what is on the server, cached rather
  /// than recomputed on demand: working it out walks the lines, and [build]
  /// asks three times (the pop guard, Save's colour, Save's callback).
  bool _isDirty = false;

  /// The line set the cached flag was computed against. The editor notifies
  /// on selection and composing changes too, and those carry the same
  /// instance through - so moving the caret costs nothing here.
  Object? _dirtyCheckedAgainst;

  /// The route's own push transition, held only while [_onRouteAnimationDone]
  /// is still listening to it - set once `didChangeDependencies` attaches the
  /// listener, so a later call does not attach a second one, and [dispose]
  /// has something to detach even if the animation never completed.
  Animation<double>? _routeAnimation;

  @override
  void initState() {
    super.initState();
    unawaited(AnalyticsService.instance.screen(AnalyticsScreen.sftpEditor));
    editorSettings.changes.addListener(_onSettingsChanged);
    if (widget.sftp != null) {
      _sftp = widget.sftp!;
    } else {
      unawaited(_initSftp());
    }
  }

  Future<void> _initSftp() async {
    try {
      final session = widget.session;
      _sftp = _ownSftp = SftpService.resolving(() => session.sftpClient);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  /// Loading starts once. This is called again whenever a dialog comes up
  /// over the screen, the one that asks for root's password among them.
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started || _error.isNotEmpty) return;
    _started = true;
    final route = ModalRoute.of(context);
    if (route == null || route.animation!.isCompleted) {
      _loadFile();
    } else {
      _routeAnimation = route.animation;
      _routeAnimation!.addStatusListener(_onRouteAnimationDone);
    }
  }

  void _onRouteAnimationDone(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _routeAnimation?.removeStatusListener(_onRouteAnimationDone);
    _routeAnimation = null;
    if (mounted && _isLoading && _ctrl == null) _loadFile();
  }

  void _onSettingsChanged() {
    if (!mounted) return;
    setState(() => _fontSize = editorSettings.fontSize.value);
  }

  void _openFind() {
    final find = _find!;
    find.findMode();
    find.focusOnFindInput();
  }

  void _toggleWordWrap() =>
      unawaited(editorSettings.wordWrap.set(!editorSettings.wordWrap.value));

  Future<void> _goToLine() async {
    final ctrl = _ctrl;
    if (ctrl == null) return;
    final t = Translations.of(context);
    final last = ctrl.lineCount;
    final typed = await showTextInputDialog(
      context,
      title: t.editor.goToLine,
      confirmLabel: t.editor.go,
      hintText: t.editor.goToLineHint(last: last),
      digitsOnly: true,
    );
    final line = int.tryParse(typed ?? '');
    if (line == null || !mounted) return;
    final index = ctrl.lineIndex2Index(line.clamp(1, last) - 1).index;
    ctrl.selection = re.CodeLineSelection.collapsed(index: index, offset: 0);
    ctrl.makeCursorCenterIfInvisible();
    _editorFocus.requestFocus();
  }

  void _togglePreview() => setState(() => _previewing = !_previewing);

  void _showEnd() {
    Navigator.of(context).pop();
    widget.onShowEnd?.call();
  }

  /// Runs [work] with the password sudo wants, asking for it as often as it
  /// takes. Null when the user gave up.
  Future<T?> _withRoot<T>(Future<T> Function(String? password) work) async {
    while (true) {
      try {
        final result = await work(_rootPassword);
        _asRoot = true;
        return result;
      } on RootRefused catch (refused) {
        _rootPassword = null;
        if (!mounted) return null;
        final typed = await askRootPassword(
          context,
          profileId: widget.session.profile.id,
          wrong: refused.reason == RootRefusal.wrongPassword,
        );
        if (typed == null || !mounted) return null;
        _rootPassword = typed;
      }
    }
  }

  Future<void> _openAsRoot() async {
    setState(() {
      _isLoading = true;
      _error = '';
    });
    try {
      final bytes = await _withRoot(
        (password) => _sftp.readAsRoot(widget.path, password: password),
      );
      if (!mounted) return;
      if (bytes == null) {
        setState(() {
          _error = Translations.of(context).sftp.errors.permissionDenied;
          _isLoading = false;
        });
        return;
      }
      await _showContent(bytes);
    } catch (error) {
      _failToLoad(error);
    }
  }

  void _failToLoad(Object error) {
    if (!mounted) return;
    setState(() {
      _error = resolveSftpError(error, Translations.of(context));
      _rootCouldOpen = _isDenied(error);
      _isLoading = false;
    });
  }

  bool _isDenied(Object error) =>
      !isWindowsSftpPath(widget.path) &&
      error.toString().contains('sftp.errors.permissionDenied');

  String get _name => widget.fileItem.filename.split('/').last;

  /// A pinch is a stream of sizes; only where it settles is worth a write.
  void _onPinch(double size) {
    setState(() => _fontSize = size);
    _fontSizeSave?.cancel();
    _fontSizeSave = Timer(
      const Duration(milliseconds: 250),
      () => unawaited(editorSettings.fontSize.set(size)),
    );
  }

  /// Repaints the chrome that depends on the text - whether Save is enabled
  /// and whether back has to ask first.
  ///
  /// Only when that answer actually changes. Rebuilding on every notification
  /// redrew the whole screen, `CodeEditor` included, once per keystroke and
  /// once per caret move; there are two moments worth a repaint in an editing
  /// session, the first edit and a save.
  ///
  /// The editor notifies while it is itself building, and a plain `setState`
  /// there is "setState() called during build". Deferring only in that phase
  /// keeps the ordinary keystroke path a same-frame repaint.
  void _handleEditorChanged() {
    if (!mounted) return;
    final lines = _ctrl?.value.codeLines;
    if (identical(lines, _dirtyCheckedAgainst)) return;
    _dirtyCheckedAgainst = lines;
    if (!_refreshDirty()) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
      return;
    }
    setState(() {});
  }

  /// Recomputes [_isDirty]. Returns whether it changed, so the caller can
  /// skip a repaint that would draw the same pixels.
  bool _refreshDirty() {
    final next = _computeDirty();
    if (next == _isDirty) return false;
    _isDirty = next;
    return true;
  }

  Future<void> _loadFile() async {
    try {
      try {
        final attrs = await _sftp.stat(widget.path);
        _loadedMtime = attrs.modifyTime;
        if (isTooLargeToEdit(attrs.size)) {
          if (!mounted) return;
          setState(() {
            _error = Translations.of(
              context,
            ).sftp.fileTooLargeToEdit(size: formatFileSize(attrs.size));
            _tooLarge = true;
            _isLoading = false;
          });
          return;
        }
      } catch (_) {
        _loadedMtime = null;
      }

      await _showContent(await _sftp.readFileBytes(widget.path));
    } catch (error) {
      _failToLoad(error);
    }
  }

  Future<void> _showContent(Uint8List bytes) async {
    if (!mounted) return;
    final document = await compute(EditorDocument.decode, bytes);
    if (!mounted) return;

    final ctrl = re.CodeLineEditingController.fromText(
      document.text,
      re.CodeLineOptions(indentSize: editorSettings.tabWidth.value),
    );
    ctrl.addListener(_handleEditorChanged);

    setState(() {
      _ctrl = ctrl;
      _find = re.CodeFindController(ctrl);
      _document = document;
      _savedLines = _linesOf(ctrl);
      _error = '';
      _contentLength = document.text.length;
      _firstLine = ctrl.codeLines.first.text;
      _isDirty = false;
      _dirtyCheckedAgainst = ctrl.value.codeLines;
      _isLoading = false;
    });
    if (isDesktopPlatform) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _editorFocus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _routeAnimation?.removeStatusListener(_onRouteAnimationDone);
    editorSettings.changes.removeListener(_onSettingsChanged);
    unawaited(_ownSftp?.close());
    _fontSizeSave?.cancel();
    _find?.dispose();
    _ctrl?.dispose();
    _editorScrollController.dispose();
    _editorFocus.dispose();
    super.dispose();
  }

  bool get _hasChanges => _isDirty;

  static List<String> _linesOf(re.CodeLineEditingController ctrl) => [
    for (var i = 0; i < ctrl.codeLines.length; i++) ctrl.codeLines[i].text,
  ];

  bool _computeDirty() {
    final lines = _ctrl?.codeLines;
    if (lines == null) return false;
    if (lines.length != _savedLines.length) return true;
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].text != _savedLines[i]) return true;
    }
    return false;
  }

  Future<bool> _confirmOverwriteRemoteChange() async {
    return showConfirmDialog(
      context,
      title: t.editor.modifiedRemotelyTitle,
      message: t.editor.modifiedRemotelyBody,
      confirmLabel: t.editor.saveAnyway,
      destructive: true,
    );
  }

  bool get _isReadOnly => !(_document?.isUtf8 ?? true);

  Future<void> _saveFile() async {
    final document = _document;
    if (_ctrl == null || document == null || _isReadOnly) return;
    setState(() => _isSaving = true);
    try {
      if (_loadedMtime != null) {
        int? currentMtime;
        try {
          currentMtime = (await _sftp.stat(widget.path)).modifyTime;
        } catch (_) {
          currentMtime = null;
        }
        if (currentMtime != null && currentMtime != _loadedMtime) {
          final proceed = await _confirmOverwriteRemoteChange();
          if (!proceed) {
            if (mounted) setState(() => _isSaving = false);
            return;
          }
        }
      }

      final contentToSave = _ctrl!.text;
      final savedLines = _linesOf(_ctrl!);
      if (!await _write(document.restore(contentToSave))) return;
      widget.onSaved?.call();
      if (mounted) {
        _savedLines = savedLines;
        _contentLength = contentToSave.length;
        _refreshDirty();
        try {
          _loadedMtime = (await _sftp.stat(widget.path)).modifyTime;
        } catch (_) {}
        if (!mounted) return;
        AppNotifications.success(context, t.editor.savedSuccess);
      }
    } catch (e) {
      if (mounted) {
        AppNotifications.error(context, resolveSftpError(e, t));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  /// Writes [content], as root where the account itself may not and the user
  /// says so. False when they would rather not.
  Future<bool> _write(String content) async {
    if (!_asRoot) {
      try {
        await _sftp.writeStringToFile(widget.path, content);
        return true;
      } catch (error) {
        if (!_isDenied(error)) rethrow;
      }
      if (!mounted) return false;
      final t = Translations.of(context).editor.root;
      final agreed = await showConfirmDialog(
        context,
        title: t.saveTitle,
        message: t.saveBody(name: _name),
        confirmLabel: t.save,
      );
      if (!agreed || !mounted) return false;
    }
    int? size;
    try {
      size = (await _sftp.stat(widget.path)).size;
    } catch (_) {
      size = null;
    }
    final saved = await _withRoot((password) async {
      await _sftp.writeAsRoot(
        widget.path,
        content,
        password: password,
        size: size,
      );
      return true;
    });
    return saved ?? false;
  }

  /// Ctrl+S, or Cmd+S on a Mac: saves when the Save button would. The code
  /// editor binds the same keys to its own save intent and answers them
  /// before they reach [SaveShortcuts], so both lead here.
  void _saveFromKeys() {
    if (_isLoading || _isSaving || _error.isNotEmpty || !_hasChanges) return;
    unawaited(_saveFile());
  }

  Future<bool> _confirmDiscard() async {
    if (!_hasChanges) return true;
    return showConfirmDialog(
      context,
      title: t.editor.unsavedTitle,
      message: t.editor.discardConfirm,
      confirmLabel: t.common.discard,
      destructive: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_hasChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmDiscard() && mounted) {
          if (!context.mounted) return;
          Navigator.of(context).pop();
        }
      },
      child: SaveShortcuts(
        onSave: _saveFromKeys,
        onClose: () => Navigator.of(context).maybePop(),
        child: CallbackShortcuts(
          bindings: {kGoToLineShortcut: () => unawaited(_goToLine())},
          child: Scaffold(
            backgroundColor: context.colors.backgroundPrimary,
            appBar: AppBar(
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(AppTheme.hairline),
                child: Container(
                  height: AppTheme.hairline,
                  color: context.colors.surfaceBorder,
                ),
              ),
              title: AppWindowTitle(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            _name,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: AppTheme.font16),
                          ),
                        ),
                        if (_asRoot) ...[
                          const SizedBox(width: AppTheme.space8),
                          TagChip.display(
                            label: Translations.of(context).editor.root.badge,
                          ),
                        ],
                      ],
                    ),
                    Text(
                      sftpPathToDisplay(widget.path),
                      style: context.colors.monoSmall.copyWith(
                        color: context.colors.textTertiary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              actions: [
                if (_find != null && !_previewing)
                  IconButton(
                    tooltip: Translations.of(context).editor.find,
                    icon: const Icon(PhosphorIconsRegular.magnifyingGlass),
                    onPressed: _openFind,
                  ),
                if (_find != null && _isMarkdown)
                  IconButton(
                    tooltip: _previewing
                        ? Translations.of(context).editor.showSource
                        : Translations.of(context).editor.showPreview,
                    icon: Icon(
                      _previewing
                          ? PhosphorIconsRegular.pencilSimple
                          : PhosphorIconsRegular.bookOpenText,
                    ),
                    onPressed: _togglePreview,
                  ),
                if (_isSaving)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: AppTheme.space16,
                      ),
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  )
                else
                  IconButton(
                    tooltip: Translations.of(context).common.save,
                    icon: Icon(
                      PhosphorIconsRegular.floppyDisk,
                      color: _hasChanges
                          ? context.colors.primary
                          : context.colors.textTertiary,
                    ),
                    onPressed: _isLoading || _error.isNotEmpty || !_hasChanges
                        ? null
                        : _saveFile,
                  ),
                if (_ctrl != null) _buildMenu(),
              ],
            ),
            body: SafeArea(top: false, child: _buildBody()),
          ),
        ),
      ),
    );
  }

  Widget _buildMenu() {
    final t = Translations.of(context).editor;
    return Padding(
      padding: const EdgeInsets.only(right: AppTheme.space4),
      child: AppActionDropdown<VoidCallback>(
        tooltip: t.more,
        iconSize: AppTheme.icon22,
        buttonSize: 44,
        width: 220,
        onSelected: (action) => action(),
        items: [
          if (!_previewing)
            DropdownItem(
              value: _goToLine,
              intrinsicHeight: true,
              child: AppDropdownItem(
                icon: PhosphorIconsRegular.hash,
                label: t.goToLine,
                trailing: ShortcutHint.of(kGoToLineShortcut),
              ),
            ),
          DropdownItem(
            value: _toggleWordWrap,
            intrinsicHeight: true,
            child: AppDropdownItem(
              icon: PhosphorIconsRegular.arrowElbowDownLeft,
              label: t.wordWrap,
              selected: editorSettings.wordWrap.value,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCodeEditor() {
    final lang = editorLanguageForFile(_name, firstLine: _firstLine);
    final highlight = _contentLength <= _kMaxHighlightChars;
    return PinchFontZoom(
      fontSize: _fontSize,
      min: kEditorMinFontSize,
      max: kEditorMaxFontSize,
      onChanged: _onPinch,
      child: re.CodeEditor(
        controller: _ctrl!,
        focusNode: _editorFocus,
        readOnly: _isReadOnly,
        findController: _find,
        toolbarController: _selectionToolbar,
        findBuilder: (context, controller, readOnly) =>
            EditorFindBar(controller: controller, readOnly: readOnly),
        shortcutOverrideActions: {
          re.CodeShortcutSaveIntent: CallbackAction<re.CodeShortcutSaveIntent>(
            onInvoke: (_) {
              _saveFromKeys();
              return null;
            },
          ),
        },
        scrollController: _editorScrollController,
        wordWrap: editorSettings.wordWrap.value,
        style: codeEditorStyle(
          context,
          fontSize: _fontSize,
          language: highlight ? lang : null,
        ),
        padding: const EdgeInsets.all(AppTheme.space12),
        indicatorBuilder: editorLineNumbers(),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_error.isNotEmpty) {
      return EmptyStatePanel(
        icon: PhosphorIconsRegular.warningCircle,
        title: _error,
        tone: EmptyStateTone.error,
        compact: true,
        action: _tooLarge && widget.onShowEnd != null
            ? FilledButton(
                onPressed: _showEnd,
                child: Text(Translations.of(context).sftp.showEnd),
              )
            : _rootCouldOpen
            ? FilledButton(
                onPressed: () => unawaited(_openAsRoot()),
                child: Text(Translations.of(context).editor.root.open),
              )
            : null,
      );
    }

    return Column(
      children: [
        if (_isReadOnly)
          Padding(
            padding: const EdgeInsets.all(AppTheme.space12),
            child: InfoNote(t.editor.notUtf8, tone: InfoNoteTone.warning),
          ),
        Expanded(
          child: _previewing && _isMarkdown
              ? MarkdownView(text: _ctrl!.text)
              : _buildCodeEditor(),
        ),
        if (!_previewing &&
            !_isReadOnly &&
            platformHas(PlatformFeature.touchControls))
          EditorKeyRow(controller: _ctrl!),
      ],
    );
  }
}
