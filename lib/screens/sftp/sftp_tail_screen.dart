import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:re_editor/re_editor.dart' as re;

import '../../i18n/strings.g.dart';
import '../../services/analytics/analytics_service.dart';
import '../../services/settings/editor_settings.dart';
import '../../services/sftp/file_tail.dart';
import '../../services/sftp/sftp_service.dart';
import '../../theme/theme.dart';
import '../../utils/format_size.dart';
import '../../utils/sftp_error_handler.dart';
import '../../utils/sftp_path.dart';
import '../../widgets/sftp/code_editor_style.dart';
import '../../widgets/sftp/editor_find_bar.dart';
import '../../widgets/sftp/editor_selection_toolbar.dart';
import '../../widgets/terminal/pinch_font_zoom.dart';
import '../../widgets/ui/app_notifications.dart';
import '../../widgets/ui/app_sheet.dart';
import '../../widgets/ui/empty_state.dart';

/// How often a followed file is looked at.
const kTailPollEvery = Duration(seconds: 2);

/// The end of a file, read only, with what is added to it showing up as it
/// comes: a log, or anything else too long to open in the editor.
class SftpTailScreen extends StatefulWidget {
  const SftpTailScreen({
    super.key,
    required this.sftp,
    required this.path,
    required this.name,
  });

  final SftpService sftp;
  final String path;
  final String name;

  @override
  State<SftpTailScreen> createState() => _SftpTailScreenState();
}

class _SftpTailScreenState extends State<SftpTailScreen>
    with WidgetsBindingObserver {
  late final _tail = FileTail(widget.sftp, widget.path);
  final _text = re.CodeLineEditingController();
  late final _find = re.CodeFindController(_text);
  final _scroll = re.CodeScrollController();
  final _selectionToolbar = editorSelectionToolbar();
  double _fontSize = editorSettings.fontSize.value;
  Timer? _polling;
  bool _following = true;
  bool _inFront = true;
  bool _loading = true;
  bool _loadingEarlier = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    unawaited(AnalyticsService.instance.screen(AnalyticsScreen.sftpTail));
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
    _polling = Timer.periodic(kTailPollEvery, (_) => unawaited(_poll()));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _inFront = state == AppLifecycleState.resumed;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _polling?.cancel();
    _find.dispose();
    _text.dispose();
    _scroll.verticalScroller.dispose();
    _scroll.horizontalScroller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      await _tail.load();
      if (!mounted) return;
      _show();
      setState(() => _loading = false);
      _toEnd();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = resolveSftpError(error, Translations.of(context));
        _loading = false;
      });
    }
  }

  /// A look that fails is not worth a word: the next one may well not.
  Future<void> _poll() async {
    if (!_following || !_inFront || _loading || _error.isNotEmpty) return;
    try {
      if (!await _tail.poll() || !mounted) return;
    } catch (_) {
      return;
    }
    final atEnd = _isAtEnd;
    setState(_show);
    if (atEnd) _toEnd();
  }

  Future<void> _loadEarlier() async {
    setState(() => _loadingEarlier = true);
    final fromEnd = _fromEnd;
    try {
      await _tail.loadEarlier();
      if (!mounted) return;
      _show();
      WidgetsBinding.instance.addPostFrameCallback((_) => _keep(fromEnd));
    } catch (error) {
      if (!mounted) return;
      AppNotifications.error(
        context,
        resolveSftpError(error, Translations.of(context)),
      );
    } finally {
      if (mounted) setState(() => _loadingEarlier = false);
    }
  }

  void _show() {
    _text.codeLines = re.CodeLines.of([
      for (final line in _tail.lines) re.CodeLine(line),
    ]);
  }

  ScrollPosition? get _position => _scroll.verticalScroller.hasClients
      ? _scroll.verticalScroller.position
      : null;

  double get _fromEnd => switch (_position) {
    final position? => position.maxScrollExtent - position.pixels,
    null => 0,
  };

  bool get _isAtEnd => _fromEnd < 24;

  /// Goes back to where the reader was, which is as far from the end as
  /// before.
  void _keep(double fromEnd) {
    final position = _position;
    if (!mounted || position == null) return;
    position.jumpTo(
      (position.maxScrollExtent - fromEnd).clamp(0, position.maxScrollExtent),
    );
  }

  /// Twice: how long the text is only settles once its end has been laid out.
  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
    _keep(0);
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _keep(0))
      ..scheduleFrame();
  });

  void _toggleFollowing() {
    setState(() => _following = !_following);
    if (!_following) return;
    _toEnd();
    unawaited(_poll());
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final colors = context.colors;
    final ready = !_loading && _error.isEmpty;
    return Scaffold(
      backgroundColor: colors.backgroundPrimary,
      appBar: AppBar(
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(AppTheme.hairline),
          child: Container(
            height: AppTheme.hairline,
            color: colors.surfaceBorder,
          ),
        ),
        title: AppWindowTitle(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.name,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: AppTheme.font16),
              ),
              Text(
                sftpPathToDisplay(widget.path),
                overflow: TextOverflow.ellipsis,
                style: colors.monoSmall.copyWith(color: colors.textTertiary),
              ),
            ],
          ),
        ),
        actions: [
          if (ready) ...[
            IconButton(
              tooltip: t.editor.find,
              icon: const Icon(PhosphorIconsRegular.magnifyingGlass),
              onPressed: () {
                _find.findMode();
                _find.focusOnFindInput();
              },
            ),
            IconButton(
              tooltip: _following ? t.tail.stopFollowing : t.tail.follow,
              isSelected: _following,
              icon: Icon(
                PhosphorIconsRegular.arrowLineDown,
                color: _following ? colors.primary : colors.textTertiary,
              ),
              onPressed: _toggleFollowing,
            ),
          ],
        ],
      ),
      body: SafeArea(top: false, child: _buildBody(t)),
    );
  }

  Widget _buildBody(Translations t) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error.isNotEmpty) {
      return EmptyStatePanel(
        icon: PhosphorIconsRegular.warningCircle,
        title: _error,
        tone: EmptyStateTone.error,
        action: OutlinedButton(
          onPressed: () => unawaited(_load()),
          child: Text(t.common.retry),
        ),
      );
    }
    final colors = context.colors;
    return Column(
      children: [
        Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.only(
            left: AppTheme.space16,
            right: AppTheme.space8,
          ),
          decoration: BoxDecoration(
            color: colors.surfaceCard,
            border: Border(bottom: BorderSide(color: colors.surfaceBorder)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  switch (_tail) {
                    FileTail(size: 0) => t.tail.empty,
                    FileTail(:final shown, :final size) when shown < size =>
                      t.tail.shown(
                        shown: formatFileSize(shown),
                        total: formatFileSize(size),
                      ),
                    _ => t.tail.whole(total: formatFileSize(_tail.size)),
                  },
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: AppTheme.font12,
                  ),
                ),
              ),
              if (_tail.hasEarlier)
                TextButton(
                  onPressed: _loadingEarlier ? null : _loadEarlier,
                  child: Text(t.tail.earlier),
                ),
            ],
          ),
        ),
        Expanded(
          child: PinchFontZoom(
            fontSize: _fontSize,
            min: kEditorMinFontSize,
            max: kEditorMaxFontSize,
            onChanged: (size) => setState(() => _fontSize = size),
            child: re.CodeEditor(
              controller: _text,
              readOnly: true,
              autofocus: false,
              findController: _find,
              toolbarController: _selectionToolbar,
              findBuilder: (context, controller, readOnly) =>
                  EditorFindBar(controller: controller, readOnly: readOnly),
              scrollController: _scroll,
              wordWrap: editorSettings.wordWrap.value,
              style: codeEditorStyle(context, fontSize: _fontSize),
              padding: const EdgeInsets.all(AppTheme.space12),
            ),
          ),
        ),
      ],
    );
  }
}
