import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:dartssh2/dartssh2.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/gestures.dart'
    show PointerDeviceKind, kDoubleTapTimeout;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../models/active_session.dart';
import '../../screens/sftp/sftp_document_screen.dart';
import '../../screens/sftp/sftp_editor_screen.dart';
import '../../screens/sftp/sftp_image_preview_screen.dart';
import '../../screens/sftp/sftp_tail_screen.dart';
import '../../services/app/app_commands.dart';
import '../../services/settings/sftp_settings.dart';
import '../../services/sftp/cancel_token.dart';
import '../../services/sftp/copy_between.dart';
import '../../services/sftp/download_resume.dart';
import '../../services/sftp/download_service.dart';
import '../../services/sftp/local_folder.dart';
import '../../services/sftp/local_names.dart';
import '../../services/sftp/remote_file_commands.dart';
import '../../services/sftp/remote_path.dart';
import '../../services/sftp/sftp_remote_ops.dart';
import '../../services/sftp/sftp_service.dart';
import '../../services/sftp/transfer_queue.dart';
import '../../services/sftp/upload_batch.dart';
import '../../services/sftp/upload_plan.dart';
import '../../theme/theme.dart';
import '../../utils/editor_limits.dart';
import '../../utils/file_type.dart';
import '../../utils/natural_compare.dart';
import '../../utils/platform_info.dart';
import '../../utils/sftp_error_handler.dart';
import '../../utils/sftp_path.dart';
import '../../utils/text_sniffer.dart';
import '../terminal/terminal_scheme_theme.dart';
import '../ui/app_divider.dart';
import '../ui/app_dropdown.dart';
import '../ui/app_notifications.dart';
import '../ui/app_sheet.dart';
import '../ui/clipboard_and_links.dart';
import '../ui/confirm_dialog.dart';
import '../ui/context_menu.dart';
import '../ui/empty_state.dart';
import '../ui/file_drop_area.dart';
import '../ui/shortcut_hint.dart';
import '../ui/text_input_dialog.dart';
import '../window/app_menu.dart';
import 'confirm_overwrite.dart';
import 'sftp_compress_dialog.dart';
import 'sftp_details_sheet.dart';
import 'sftp_drag.dart';
import 'sftp_file_row.dart';
import 'sftp_folder_picker.dart';
import 'sftp_path_bar.dart';
import 'sftp_row_actions.dart';
import 'sftp_search_bar.dart';
import 'sftp_selection_bar.dart';
import 'sftp_shortcuts.dart';
import 'sftp_sort_sheet.dart';
import 'sftp_usage_sheet.dart';
import 'transfer_conflict_dialog.dart';

enum _AddAction { upload, uploadFolder, uploadPhotos, newFolder, newFile }

class SftpBrowserView extends StatefulWidget {
  const SftpBrowserView({
    super.key,
    required this.session,
    this.transferQueue,
    this.terminalDirectory,
    this.liveSession,
    this.unfinishedUploads,
    this.peers,
    this.onOpenTerminal,
  });
  final ActiveSessionView session;

  /// The other machines connected right now, to copy files to.
  final List<SftpPeer> Function()? peers;

  /// Opens a terminal in a folder, given as an SFTP path.
  final ValueChanged<String>? onOpenTerminal;

  /// The session behind the tab right now, which a reconnect can replace.
  /// [session] when null or when there is none.
  final ActiveSessionView? Function()? liveSession;

  /// See [SftpService.resolving].
  final Set<String>? unfinishedUploads;

  /// Where uploads, downloads, copies and moves wait their turn - the
  /// session's, so they outlive the browser being out of sight. Without one
  /// the browser keeps a queue of its own.
  final TransferQueue? transferQueue;

  /// The directory the session's shell is in, in SFTP form, or null when it
  /// is not known or not wanted. Opened first, then again by
  /// [SftpBrowserViewState.followTerminal].
  final Future<String?> Function()? terminalDirectory;

  @override
  State<SftpBrowserView> createState() => SftpBrowserViewState();
}

class SftpBrowserViewState extends State<SftpBrowserView> {
  SftpService? _sftp;
  List<SftpName> _items = [];
  bool _isLoading = true;
  bool _isRefreshing = false;
  String _currentPath = '.';
  String? _homePath;
  List<String>? _rootNames;

  /// The terminal's directory the browser last went to, so coming back to it
  /// only moves when the shell has moved since.
  String? _followedDirectory;
  String _error = '';
  final List<String> _history = [];
  bool _showHidden = sftpShowHiddenSetting.value;

  /// Mirrors [SftpPathBar]'s own editing state, just so the list below it can
  /// grow a tap-to-unfocus catcher while a path is being typed.
  bool _editingPath = false;

  SftpSortField _sortField = SftpSortField.name;
  bool _sortDescending = false;

  /// Bumped by every call to [_loadDirectory], so a load that resolves after
  /// a newer one has already started can tell it is stale and drop its
  /// result instead of overwriting what the newer load put up.
  int _loadGeneration = 0;

  final Set<String> _selected = {};

  /// Whether the selection has the bar of its own in place of the path bar.
  ///
  /// On a phone that is any selection: it starts with a long press and means
  /// the user is picking. On a desktop a click selects, as in a file manager,
  /// so one selected row is the ordinary state of the listing - the path bar
  /// stays, and the bar for the selection comes with the second row.
  bool get _selectionMode =>
      isDesktopPlatform ? _selected.length > 1 : _selected.isNotEmpty;

  TransferQueue? _ownQueue;

  TransferQueue get _queue =>
      widget.transferQueue ?? (_ownQueue ??= TransferQueue());

  /// Whether the server runs commands, which copying, packing and the like
  /// need. True until it has shown that it does not.
  bool get _commands => _sftp?.canRunCommands != false && !_noCommands;
  bool _noCommands = false;

  List<SftpPeer> get _peers => widget.peers?.call() ?? const [];

  /// A copy on this machine is the server's work, one to another machine is
  /// not.
  bool get _copyAvailable => _commands || _peers.isNotEmpty;

  String get _machine => widget.session.profile.id;

  final _searchText = TextEditingController();
  final _searchFocus = FocusNode(debugLabel: 'sftpSearch');
  bool _searching = false;

  /// What a search through the folders below turned up; null while only the
  /// folder on screen is being narrowed down.
  SftpMatches? _found;
  CancelToken? _finding;

  /// The rows on screen: the folder's own, the ones of them that match what
  /// is being searched for, or what was found further down. Those carry a
  /// path relative to the folder for a name.
  List<SftpName> get _visible {
    if (_found case final found?) return found.entries;
    final wanted = _searchText.text.trim().toLowerCase();
    if (!_searching || wanted.isEmpty) return _items;
    return [
      for (final item in _items)
        if (item.filename != '..' &&
            item.filename.toLowerCase().contains(wanted))
          item,
    ];
  }

  /// The row the list was just brought to, lit for a moment.
  String? _flashing;
  Timer? _flashTimer;

  /// Content sniffing results, keyed by path - one read per file per listing.
  final Map<String, TextProbe> _textProbes = {};

  /// Paths currently being sniffed, so two rows probed at once each keep
  /// their own spinner rather than sharing one that whichever finishes first
  /// clears for both.
  final Set<String> _probingPaths = {};

  /// One per row, keyed by path, so its actions menu can be opened
  /// programmatically - tapping a file that turns out to be binary opens the
  /// same menu its own `⋮` button would, rather than a second, separate one.
  final Map<String, ValueNotifier<Object?>> _fileMenuOpeners = {};

  ValueNotifier<Object?> _menuOpenerFor(String path) =>
      _fileMenuOpeners.putIfAbsent(path, () => ValueNotifier(null));

  Color get _background => Theme.of(context).scaffoldBackgroundColor;
  Color get _surface => Theme.of(context).colorScheme.surface;
  Color get _accent => Theme.of(context).colorScheme.primary;

  @override
  void initState() {
    super.initState();
    sftpShowHiddenSetting.addListener(_onShowHiddenChanged);
    sftpFavoritesSetting.addListener(_onPlacesChanged);
    sftpRecentFoldersSetting.addListener(_onPlacesChanged);
    _initSftp();
  }

  Future<void> _initSftp() async {
    try {
      final session = widget.session;
      final sftp = SftpService.resolving(
        () => session.sftpClient,
        unfinished: widget.unfinishedUploads,
      );
      await _loadPrefs();
      if (!mounted) return;
      setState(() => _sftp = sftp);
      await _initAndLoad();
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = resolveSftpError(e, t);
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadPrefs() async {
    await sftpFavoritesSetting.load();
    await sftpRecentFoldersSetting.load();
    final field = await sftpSortFieldSetting.load();
    final descending = await sftpSortDescendingSetting.load();
    if (!mounted) return;
    setState(() {
      _sortField = field;
      _sortDescending = descending;
    });
  }

  Future<void> _toggleShowHidden() =>
      sftpShowHiddenSetting.set(!sftpShowHiddenSetting.value);

  void _onPlacesChanged() {
    if (mounted) setState(() {});
  }

  /// Notes that something was done in [folder], for the places menu.
  void _noteWorkedIn(String folder) =>
      unawaited(noteSftpFolder(_machine, folder));

  /// The eye button and the switch in Settings are one setting; either way
  /// round, the listing is reloaded with or without the dotfiles.
  void _onShowHiddenChanged() {
    if (!mounted) return;
    setState(() => _showHidden = sftpShowHiddenSetting.value);
    unawaited(_loadDirectory());
  }

  Future<void> _setSort(SftpSortField field, bool descending) async {
    setState(() {
      _sortField = field;
      _sortDescending = descending;
    });
    await sftpSortFieldSetting.set(field);
    await sftpSortDescendingSetting.set(descending);
    await _loadDirectory();
  }

  @override
  void dispose() {
    _doubleClickTimer?.cancel();
    _listScroll.dispose();
    _keysFocus.dispose();
    sftpShowHiddenSetting.removeListener(_onShowHiddenChanged);
    sftpFavoritesSetting.removeListener(_onPlacesChanged);
    sftpRecentFoldersSetting.removeListener(_onPlacesChanged);
    _finding?.cancel();
    _flashTimer?.cancel();
    _searchText.dispose();
    _searchFocus.dispose();
    for (final opener in _fileMenuOpeners.values) {
      opener.dispose();
    }
    unawaited(_sftp?.close());
    _ownQueue?.dispose();
    super.dispose();
  }

  /// Uses SFTP-native absolute path resolution, which works cross-platform -
  /// unlike the exec-channel `pwd`, which returns OS-native paths on Windows.
  Future<void> _initAndLoad() async {
    final sftp = _sftp;
    if (sftp == null) return;
    setState(() {
      _isLoading = true;
      _error = '';
    });
    try {
      await sftp.init();
      try {
        _currentPath = await sftp.sftp.absolute('.');
      } catch (_) {
        _currentPath = '/';
      }
      _homePath = _currentPath;
      final terminal = await widget.terminalDirectory?.call();
      if (terminal != null && await sftp.exists(terminal)) {
        _currentPath = terminal;
      }
      _followedDirectory = terminal;
      unawaited(_loadQuickLocations());
      await _loadDirectory();
    } catch (e) {
      if (mounted) {
        final t = Translations.of(context);
        setState(() {
          _error = resolveSftpError(e, t);
          _isLoading = false;
        });
      }
    }
  }

  /// Enumerates `/` so the quick-locations menu detects macOS vs Linux, shows
  /// only standard folders present on the server, and lists live Windows drives.
  Future<void> _loadQuickLocations() async {
    final sftp = _sftp;
    if (sftp == null) return;
    try {
      final entries = await sftp.listDirectory('/');
      if (!mounted) return;
      final names = [
        for (final entry in entries)
          if (entry.filename != '.' &&
              entry.filename != '..' &&
              (entry.attr.isDirectory ||
                  entry.attr.isSymbolicLink ||
                  RegExp(r'^[A-Za-z]:$').hasMatch(entry.filename)))
            entry.filename,
      ];
      setState(() => _rootNames = names);
    } catch (_) {}
  }

  /// Goes to the terminal's directory if the shell has moved since the
  /// browser last went there. If not, it stays wherever the user browsed to
  /// and only reads that folder again: what was run in the terminal may well
  /// have changed it.
  Future<void> followTerminal() async {
    if (_sftp == null) return;
    final terminal = _selectionMode || _searching
        ? null
        : await widget.terminalDirectory?.call();
    if (!mounted) return;
    if (terminal != null && terminal != _followedDirectory) {
      _followedDirectory = terminal;
      if (!sameSftpPath(terminal, _currentPath)) {
        _history.add(_currentPath);
        _currentPath = terminal;
        await _loadDirectory();
        return;
      }
    }
    await _loadDirectory(showSpinner: false, quiet: true);
  }

  /// The links in the folder on screen that lead to folders.
  Set<String> _folderLinks = const {};

  /// The same among what a search turned up further down.
  Set<String> _foundFolderLinks = const {};

  bool _isFolder(SftpName item) =>
      item.attr.isDirectory ||
      (_found == null ? _folderLinks : _foundFolderLinks).contains(
        item.filename,
      );

  /// Which of [items] are links to folders - the listing only says that they
  /// are links. Asked all at once, so it costs one more round trip; past
  /// [_maxLinksRead] of them the rest stay plain links.
  Future<Set<String>> _readFolderLinks(
    SftpService sftp,
    String folder,
    List<SftpName> items,
  ) async {
    Future<String?> read(SftpName link) async {
      try {
        final target = await sftp.stat(
          joinRemotePath(folder, link.filename),
          followLink: true,
        );
        return target.isDirectory ? link.filename : null;
      } catch (_) {
        return null;
      }
    }

    final links = items.where((i) => i.attr.isSymbolicLink);
    final found = await Future.wait(links.take(_maxLinksRead).map(read));
    return found.nonNulls.toSet();
  }

  static const _maxLinksRead = 200;

  /// The folder the list shows, and how far down each one was left.
  String? _shownPath;
  final _leftAt = <String, double>{};

  /// A folder opens at its top; going back up to one, or back to one, finds
  /// it where it was left.
  void _placeScroll(String path) {
    final before = _shownPath;
    _shownPath = path;
    if (before == null || before == path) return;
    final offset = isSameOrInside(before, path) || _wentBack
        ? _leftAt[path] ?? 0.0
        : 0.0;
    _wentBack = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_listScroll.hasClients) return;
      final end = _listScroll.position.maxScrollExtent;
      _listScroll.jumpTo(math.min(offset, end));
    });
  }

  bool _wentBack = false;

  int _compareItems(SftpName a, SftpName b) {
    if (a.filename == '..') return -1;
    if (b.filename == '..') return 1;
    final aDir = _isFolder(a);
    final bDir = _isFolder(b);
    if (aDir && !bDir) return -1;
    if (!aDir && bDir) return 1;

    int cmp;
    switch (_sortField) {
      case SftpSortField.name:
        cmp = compareNatural(a.filename, b.filename);
      case SftpSortField.size:
        cmp = (a.attr.size ?? 0).compareTo(b.attr.size ?? 0);
      case SftpSortField.modified:
        cmp = (a.attr.modifyTime ?? 0).compareTo(b.attr.modifyTime ?? 0);
    }
    return _sortDescending ? -cmp : cmp;
  }

  /// Clears the sniffed-text cache on every load, since a file may have been
  /// rewritten since it was last sniffed.
  ///
  /// Claims a new [_loadGeneration] before awaiting the listing, so if
  /// another call to this method starts and claims a later generation before
  /// this one's request resolves, this one notices on the way back - in
  /// success or in failure - and drops its result instead of overwriting
  /// whatever the newer, now-current load already put up. Without it, a
  /// navigation whose listing takes longer than the one after it could win
  /// the race and leave the list showing one directory while the path bar
  /// already points at another.
  ///
  /// A reload of the folder already on screen keeps what is selected there.
  /// A [quiet] one, which nobody asked for, shows no progress and leaves the
  /// list alone when it fails.
  Future<void> _loadDirectory({
    bool showSpinner = true,
    bool quiet = false,
  }) async {
    if (!mounted || _sftp == null) return;
    if (quiet && (_isLoading || _isRefreshing || _shownPath != _currentPath)) {
      return;
    }
    final generation = ++_loadGeneration;
    final moved = _shownPath != null && _shownPath != _currentPath;
    setState(() {
      if (showSpinner && _items.isEmpty) _isLoading = true;
      if (!quiet) _isRefreshing = true;
      _error = '';
      if (moved) _endSearch();
    });
    try {
      final path = _currentPath;
      final items = await _sftp!.listDirectory(path);
      final folderLinks = await _readFolderLinks(_sftp!, path, items);
      if (!mounted || generation != _loadGeneration) return;
      _folderLinks = folderLinks;
      items.sort(_compareItems);
      final shown = _shownPath;
      if (shown != null && _listScroll.hasClients) {
        _leftAt[shown] = _listScroll.offset;
      }
      _placeScroll(path);
      _textProbes.clear();

      setState(() {
        _items = items.where((i) {
          if (i.filename == '.') return false;
          if (!_showHidden &&
              i.filename != '..' &&
              i.filename.startsWith('.')) {
            return false;
          }
          return true;
        }).toList();
        _isLoading = false;
        _isRefreshing = false;
        if (_found == null) {
          final names = {for (final item in _items) item.filename};
          if (moved) {
            _selected.clear();
          } else {
            _selected.retainAll(names);
          }
          if (!_selected.contains(_lastClicked)) _lastClicked = null;
          if (!names.contains(_cursor)) _cursor = null;
        }
      });
      if (_found != null && !quiet) unawaited(_searchBelow());
    } catch (e) {
      if (!mounted || generation != _loadGeneration) return;
      if (quiet) {
        setState(() => _isRefreshing = false);
        return;
      }
      final fallback = _history.isNotEmpty ? _history.removeLast() : null;
      if (fallback != null) {
        _currentPath = fallback;
      }
      final message = resolveSftpError(e, Translations.of(context));
      final nothingShown = _shownPath == null && fallback == null;
      setState(() {
        _isLoading = false;
        _isRefreshing = false;
        if (nothingShown) _error = message;
      });
      if (!nothingShown) AppNotifications.error(context, message);
      if (fallback != null) await _loadDirectory();
    }
  }

  String _joinPath(String name) => joinRemotePath(_currentPath, name);

  void _navigateToSegment(int index) {
    if (_selectionMode) return;
    final target = remoteSegmentPath(_currentPath, index);
    if (sameSftpPath(target, _currentPath)) return;
    _history.add(_currentPath);
    _currentPath = target;
    _loadDirectory();
  }

  void _navigateToPath(String target) {
    if (_selectionMode || sameSftpPath(target, _currentPath)) return;
    _history.add(_currentPath);
    _currentPath = target;
    _loadDirectory();
  }

  /// A symlink that fails to resolve is treated as a broken link, which
  /// falls through to being opened as a file.
  Future<void> _navigateTo(SftpName item) async {
    if (item.filename == '..') {
      _goUp();
      return;
    }
    var isDir = _isFolder(item);
    if (!isDir && item.attr.isSymbolicLink && _sftp != null) {
      try {
        final resolved = await _sftp!.stat(
          _joinPath(item.filename),
          followLink: true,
        );
        isDir = resolved.isDirectory;
      } catch (_) {}
    }
    if (!isDir) {
      unawaited(_openFile(item));
      return;
    }
    _history.add(_currentPath);
    _currentPath = _joinPath(item.filename);
    unawaited(_loadDirectory());
  }

  void _goUp() {
    _history.add(_currentPath);
    _currentPath = sftpParentPath(_currentPath);
    unawaited(_loadDirectory());
  }

  /// Back closes a search first, then retraces the folders.
  bool get canGoBackHistory => _searching || _history.isNotEmpty;

  void goBackHistory() {
    if (_searching) {
      _closeSearch();
      return;
    }
    if (_history.isNotEmpty) {
      _wentBack = true;
      _currentPath = _history.removeLast();
      unawaited(_loadDirectory());
    }
  }

  void _openSearch() {
    if (_sftp == null) return;
    setState(() {
      _searching = true;
      _selected.clear();
    });
    _searchFocus.requestFocus();
  }

  void _closeSearch() {
    setState(_endSearch);
    if (isDesktopPlatform) _keysFocus.requestFocus();
  }

  void _endSearch() {
    _finding?.cancel();
    _finding = null;
    _found = null;
    _searching = false;
    _searchText.clear();
  }

  /// From the search field into the rows under it, where the arrows and Enter
  /// then work.
  void _leaveSearchField() {
    _keysFocus.requestFocus();
    if (_cursor == null) _moveCursor(1, extend: false, keep: false);
  }

  void _onSearchChanged(String _) => setState(() {
    _finding?.cancel();
    _finding = null;
    _found = null;
    _selected.clear();
    _cursor = null;
  });

  /// Looks for what is typed in every folder below this one.
  Future<void> _searchBelow() async {
    final sftp = _sftp;
    final wanted = _searchText.text.trim();
    if (sftp == null || wanted.isEmpty) return;
    _finding?.cancel();
    final token = _finding = CancelToken();
    setState(() {});
    try {
      final found = await sftp.search(
        _currentPath,
        wanted,
        showHidden: _showHidden,
        cancel: token,
      );
      final links = await _readFolderLinks(sftp, _currentPath, found.entries);
      if (!mounted || _finding != token) return;
      setState(() {
        _finding = null;
        _found = found;
        _foundFolderLinks = links;
        found.entries.sort(_compareItems);
        _selected.clear();
        _cursor = null;
      });
      if (_listScroll.hasClients) _listScroll.jumpTo(0);
    } catch (error) {
      if (!mounted || _finding != token) return;
      setState(() => _finding = null);
      if (error is TransferCancelled) return;
      AppNotifications.error(
        context,
        resolveSftpError(error, Translations.of(context)),
      );
    }
  }

  void _cancelSearchBelow() {
    _finding?.cancel();
    setState(() => _finding = null);
  }

  /// Brings the row called [name] on screen and lights it for a moment. The
  /// rows of a phone are as tall as their text, so where one is can only be
  /// worked out from how long the whole list is. A desktop also selects it,
  /// unless told not to [select] over what the user has picked.
  void _bringTo(String name, {bool select = true}) {
    if (isDesktopPlatform && select) _selectOnly(name);
    _flashTimer?.cancel();
    setState(() => _flashing = name);
    _flashTimer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _flashing = null);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_listScroll.hasClients) return;
      final rows = _visible;
      final index = rows.indexWhere((item) => item.filename == name);
      if (index < 0) return;
      if (isDesktopPlatform) return _revealRow(index);
      final position = _listScroll.position;
      final whole = position.maxScrollExtent + position.viewportDimension;
      final middle = whole / rows.length * (index + 0.5);
      _listScroll.jumpTo(
        (middle - position.viewportDimension / 2).clamp(
          0.0,
          position.maxScrollExtent,
        ),
      );
    });
  }

  /// Goes to the folder a found row is in, and to the row there.
  Future<void> _showInFolder(SftpName item) async {
    final path = _joinPath(item.filename);
    final (folder, name) = splitFoundName(item.filename);
    if (folder != null) {
      _history.add(_currentPath);
      _currentPath = sftpParentPath(path);
    }
    setState(_endSearch);
    await _loadDirectory();
    if (mounted) _bringTo(name);
  }

  void _toggleSelected(String filename) {
    setState(() {
      if (_selected.contains(filename)) {
        _selected.remove(filename);
      } else {
        _selected.add(filename);
      }
    });
  }

  /// Selects every row, or - when every row already is - clears the
  /// selection, so the same button undoes itself.
  void _selectAll() {
    if (_found != null) return;
    final all = _visible
        .where((i) => i.filename != '..')
        .map((i) => i.filename)
        .toSet();
    setState(() {
      if (_selected.containsAll(all)) {
        _selected.clear();
      } else {
        _selected
          ..clear()
          ..addAll(all);
      }
    });
  }

  void _clearSelection() => setState(_selected.clear);

  /// The row a Shift-click or Shift-arrow extends a selection from.
  String? _lastClicked;

  /// The row the keyboard is on, on a desktop: where the arrows move from,
  /// what Enter opens and Space toggles. Usually the one selected row, but
  /// Ctrl (Cmd) with the arrows walks it past a selection without touching
  /// it.
  String? _cursor;

  /// The row a click just landed on, while a second click would still make
  /// it a double click. A timer rather than two timestamps, so the first
  /// click acts at once instead of waiting to learn whether it is half of a
  /// pair.
  String? _clickedOnce;
  Timer? _doubleClickTimer;

  final _listScroll = ScrollController();

  /// Takes the keyboard on a desktop: the browser answers the keys a file
  /// manager does.
  final _keysFocus = FocusNode(debugLabel: 'sftpBrowserKeys');

  /// Gives the list the keyboard, or as soon as the list is there.
  void takeKeys() {
    if (isDesktopPlatform) _keysFocus.requestFocus();
  }

  /// Makes the rows between [from] and [to] the selection, both included.
  void _selectRange(String from, String to) {
    final names = _visible.map((i) => i.filename).toList();
    final a = names.indexOf(from);
    final b = names.indexOf(to);
    if (a < 0 || b < 0) return;
    setState(() {
      _selected
        ..clear()
        ..addAll(names.sublist(math.min(a, b), math.max(a, b) + 1))
        ..remove('..');
    });
  }

  /// A click on a desktop row, as a file manager takes it: it selects the
  /// row, Ctrl (Cmd) adds or removes it, Shift takes in everything from the
  /// row the selection started at, and a second click in time opens it.
  void _onDesktopClick(SftpName item) {
    final name = item.filename;
    if (rangeModifierPressed && _found == null) {
      final from = _lastClicked ?? _cursor ?? name;
      _lastClicked = from;
      _cursor = name;
      _selectRange(from, name);
      return;
    }
    if (selectionModifierPressed && _found == null) {
      _lastClicked = name;
      _cursor = name;
      if (name != '..') _toggleSelected(name);
      return;
    }
    if (_clickedOnce == name) {
      _doubleClickTimer?.cancel();
      _clickedOnce = null;
      unawaited(_navigateTo(item));
      return;
    }
    _doubleClickTimer?.cancel();
    _clickedOnce = name;
    _doubleClickTimer = Timer(kDoubleTapTimeout, () => _clickedOnce = null);
    _selectOnly(name);
  }

  /// Puts the cursor on [name] and makes it the whole selection; `..` takes
  /// the cursor and leaves nothing selected, there being nothing to do to
  /// it but open it.
  void _selectOnly(String name) {
    setState(() {
      _cursor = name;
      _lastClicked = name;
      _selected.clear();
      if (name != '..') _selected.add(name);
    });
  }

  /// Moves the cursor [step] rows. Plain, the row it lands on becomes the
  /// selection; with [extend] (Shift) the selection grows or shrinks from
  /// where it started; with [keep] (Ctrl, Cmd) only the cursor moves.
  void _moveCursor(int step, {required bool extend, required bool keep}) {
    if (_visible.isEmpty) return;
    final names = _visible.map((i) => i.filename).toList();
    final at = _cursor == null ? -1 : names.indexOf(_cursor!);
    final index = at < 0
        ? (step > 0 ? 0 : names.length - 1)
        : (at + step).clamp(0, names.length - 1);
    final name = names[index];
    if (extend && _found == null) {
      final from = _lastClicked ?? (at < 0 ? name : names[at]);
      _lastClicked = from;
      _cursor = name;
      _selectRange(from, name);
    } else if (keep) {
      setState(() => _cursor = name);
    } else {
      _selectOnly(name);
    }
    _revealRow(index);
  }

  /// Scrolls just far enough that row [index] is on screen. The desktop's
  /// rows are all [kSftpRowHeight] tall, so where one is needs no measuring.
  void _revealRow(int index) {
    if (!_listScroll.hasClients) return;
    final position = _listScroll.position;
    final top = index * kSftpRowHeight;
    final bottom = top + kSftpRowHeight;
    if (top < position.pixels) {
      _listScroll.jumpTo(top);
    } else if (bottom > position.pixels + position.viewportDimension) {
      _listScroll.jumpTo(bottom - position.viewportDimension);
    }
  }

  /// How many rows Page Up and Page Down move by: a screenful less one, so
  /// the row that was at the edge stays in view.
  int get _pageRows {
    if (!_listScroll.hasClients) return 10;
    final rows = _listScroll.position.viewportDimension ~/ kSftpRowHeight;
    return math.max(rows - 1, 1);
  }

  /// A right click: the row's own actions, opened under the pointer the way
  /// a desktop opens a context menu - or, over a selection, what can be done
  /// to all of it.
  ///
  /// A row outside the selection becomes the selection first, so the menu is
  /// never about something other than what was clicked.
  void _onRowSecondaryTap(SftpName item, Offset globalPosition) {
    final t = Translations.of(context);
    _keysFocus.requestFocus();
    if (!_selected.contains(item.filename)) _selectOnly(item.filename);
    if (_selectionMode) {
      unawaited(
        showAppContextMenu(
          context,
          globalPosition: globalPosition,
          entries: [
            ContextMenuEntry(
              label: t.sftp.download,
              icon: PhosphorIconsRegular.downloadSimple,
              shortcut: AppCommands.describeActivator(SftpShortcuts.download),
              onSelected: () => unawaited(_downloadSelected()),
            ),
            if (_copyAvailable)
              ContextMenuEntry(
                label: t.sftp.copyTo,
                icon: PhosphorIconsRegular.folders,
                shortcut: AppCommands.describeActivator(SftpShortcuts.copyTo),
                onSelected: () => unawaited(_transferSelected(move: false)),
              ),
            ContextMenuEntry(
              label: t.sftp.moveTo,
              icon: PhosphorIconsRegular.arrowSquareRight,
              shortcut: AppCommands.describeActivator(SftpShortcuts.moveTo),
              onSelected: () => unawaited(_transferSelected(move: true)),
            ),
            if (_commands)
              ContextMenuEntry(
                label: t.sftp.compress,
                icon: PhosphorIconsRegular.fileZip,
                onSelected: () => unawaited(_compressSelected()),
              ),
            null,
            ContextMenuEntry(
              label: t.common.delete,
              icon: PhosphorIconsRegular.trash,
              shortcut: AppCommands.describeActivator(SftpShortcuts.delete),
              destructive: true,
              onSelected: () => unawaited(_deleteSelected()),
            ),
          ],
        ),
      );
      return;
    }
    unawaited(
      showAppContextMenu(
        context,
        globalPosition: globalPosition,
        entries: _rowMenuEntries(item, t),
      ),
    );
  }

  List<SftpRowAction> _rowActions(SftpName item, Translations t) {
    final isFolder = _isFolder(item);
    return sftpRowActions(
      t,
      item: item,
      isFolder: isFolder,
      commands: _commands,
      copies: _copyAvailable,
      favorite: isFolder && _isFavorite(_joinPath(item.filename)),
      found: _found != null,
      terminal: widget.onOpenTerminal != null,
    );
  }

  /// One row's actions as a context menu - what its `⋮` offers, in the same
  /// order, with the keys that do the same.
  List<ContextMenuEntry?> _rowMenuEntries(SftpName item, Translations t) => [
    for (final entry in _rowActions(item, t)) ...[
      if (entry.destructive) null,
      ContextMenuEntry(
        label: entry.label,
        icon: entry.icon,
        shortcut: switch (entry.shortcut) {
          final key? => AppCommands.describeActivator(key),
          null => null,
        },
        destructive: entry.destructive,
        onSelected: () => _handleFileAction(entry.action, item),
      ),
    ],
  ];

  bool _isFavorite(String path) => sftpFoldersOf(
    sftpFavoritesSetting,
    _machine,
  ).any((folder) => sameSftpPath(folder, path));

  /// The browser's menu in the title bar: everything its keys do, each with
  /// its key, greyed out while there is nothing selected for it to act on.
  List<AppMenu> menus(Translations t) {
    final ready = _sftp != null;
    final some = ready && _selected.isNotEmpty;
    final one = ready && _selected.length == 1;
    return [
      AppMenu(t.window.menuFiles, [
        [
          AppMenuItem(
            label: t.sftp.newFolder,
            icon: PhosphorIconsRegular.folderPlus,
            activator: SftpShortcuts.newFolder,
            enabled: ready,
            onSelected: () => unawaited(_createFolder()),
          ),
          AppMenuItem(
            label: t.sftp.newFile,
            icon: PhosphorIconsRegular.filePlus,
            activator: SftpShortcuts.newFile,
            enabled: ready,
            onSelected: () => unawaited(_createFile()),
          ),
          AppMenuItem(
            label: t.sftp.uploadFiles,
            icon: PhosphorIconsRegular.uploadSimple,
            enabled: ready,
            onSelected: () => unawaited(_uploadFile()),
          ),
          AppMenuItem(
            label: t.sftp.uploadFolder,
            icon: PhosphorIconsRegular.folderSimplePlus,
            enabled: ready,
            onSelected: () => unawaited(_uploadFolder()),
          ),
        ],
        [
          AppMenuItem(
            label: t.common.rename,
            icon: PhosphorIconsRegular.pencilSimple,
            activator: SftpShortcuts.rename,
            enabled: one && _found == null,
            onSelected: _renameSelected,
          ),
          AppMenuItem(
            label: t.sftp.download,
            icon: PhosphorIconsRegular.downloadSimple,
            activator: SftpShortcuts.download,
            enabled: some,
            onSelected: () => unawaited(_downloadSelected()),
          ),
          AppMenuItem(
            label: t.sftp.copyTo,
            icon: PhosphorIconsRegular.folders,
            activator: SftpShortcuts.copyTo,
            enabled: some && _copyAvailable && _found == null,
            onSelected: () => unawaited(_transferSelected(move: false)),
          ),
          AppMenuItem(
            label: t.sftp.moveTo,
            icon: PhosphorIconsRegular.arrowSquareRight,
            activator: SftpShortcuts.moveTo,
            enabled: some && _found == null,
            onSelected: () => unawaited(_transferSelected(move: true)),
          ),
          AppMenuItem(
            label: t.common.delete,
            icon: PhosphorIconsRegular.trash,
            activator: SftpShortcuts.delete,
            enabled: some,
            onSelected: () => unawaited(_deleteSelected()),
          ),
        ],
        [
          AppMenuItem(
            label: t.sftp.search,
            icon: PhosphorIconsRegular.magnifyingGlass,
            activator: SftpShortcuts.search,
            enabled: ready,
            onSelected: _openSearch,
          ),
          AppMenuItem(
            label: t.sftp.selectAll,
            icon: PhosphorIconsRegular.checks,
            activator: SftpShortcuts.selectAll,
            enabled: ready,
            onSelected: _selectAll,
          ),
        ],
        [
          AppMenuItem(
            label: t.sftp.parentFolder,
            icon: PhosphorIconsRegular.arrowUp,
            activator: SftpShortcuts.parentFolder,
            enabled: ready,
            onSelected: _goUp,
          ),
          AppMenuItem(
            label: t.sftp.back,
            icon: PhosphorIconsRegular.arrowLeft,
            activator: SftpShortcuts.back,
            enabled: canGoBackHistory,
            onSelected: goBackHistory,
          ),
          AppMenuItem(
            label: t.common.refresh,
            icon: PhosphorIconsRegular.arrowClockwise,
            activator: SftpShortcuts.refresh,
            enabled: ready,
            onSelected: () => unawaited(_loadDirectory(showSpinner: false)),
          ),
          AppMenuItem(
            label: t.sftp.showHidden,
            checked: _showHidden,
            activator: SftpShortcuts.toggleHidden,
            onSelected: () => unawaited(_toggleShowHidden()),
          ),
        ],
      ]),
    ];
  }

  void _renameSelected() {
    if (_selected.length != 1 || _found != null) return;
    final item = _visible.where((i) => i.filename == _selected.first);
    if (item.isNotEmpty) unawaited(_renameItem(item.first));
  }

  /// The keys a file manager answers. Arrows, Page Up and Down, Home and
  /// End move the cursor and repeat while held; Shift extends the selection
  /// with them and Ctrl (Cmd) moves without selecting. Enter opens the row
  /// the cursor is on, Space adds it to the selection or takes it out. The
  /// rest - new folder, hidden files, rename, download and so on - are
  /// [SftpShortcuts], the list the menu and the tooltips print them from.
  KeyEventResult _onBrowserKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    final primary = isMacOSPlatform
        ? keyboard.isMetaPressed
        : keyboard.isControlPressed;
    final key = event.logicalKey;
    final step = switch (key) {
      LogicalKeyboardKey.arrowDown => 1,
      LogicalKeyboardKey.arrowUp => -1,
      LogicalKeyboardKey.pageDown => _pageRows,
      LogicalKeyboardKey.pageUp => -_pageRows,
      LogicalKeyboardKey.end => _visible.length,
      LogicalKeyboardKey.home => -_visible.length,
      _ => null,
    };
    if (step != null && !keyboard.isAltPressed) {
      _moveCursor(step, extend: keyboard.isShiftPressed, keep: primary);
      return KeyEventResult.handled;
    }
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    bool pressed(SingleActivator activator) =>
        activator.accepts(event, keyboard);
    if (pressed(SftpShortcuts.back)) {
      goBackHistory();
      return KeyEventResult.handled;
    }
    if (pressed(SftpShortcuts.search)) {
      _openSearch();
      return KeyEventResult.handled;
    }
    if (pressed(SftpShortcuts.newFolder)) {
      unawaited(_createFolder());
      return KeyEventResult.handled;
    }
    if (pressed(SftpShortcuts.newFile)) {
      unawaited(_createFile());
      return KeyEventResult.handled;
    }
    if (pressed(SftpShortcuts.toggleHidden)) {
      unawaited(_toggleShowHidden());
      return KeyEventResult.handled;
    }
    if (pressed(SftpShortcuts.download)) {
      if (_selected.isNotEmpty) unawaited(_downloadSelected());
      return KeyEventResult.handled;
    }
    if (pressed(SftpShortcuts.moveTo)) {
      if (_selected.isNotEmpty) unawaited(_transferSelected(move: true));
      return KeyEventResult.handled;
    }
    if (pressed(SftpShortcuts.copyTo)) {
      if (_selected.isNotEmpty && _copyAvailable) {
        unawaited(_transferSelected(move: false));
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      final item = _visible.where((i) => i.filename == _cursor).firstOrNull;
      if (item == null) return KeyEventResult.ignored;
      unawaited(_navigateTo(item));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.space) {
      final cursor = _cursor;
      if (cursor == null || cursor == '..') return KeyEventResult.ignored;
      if (_found != null) {
        _selectOnly(cursor);
        return KeyEventResult.handled;
      }
      _lastClicked = cursor;
      _toggleSelected(cursor);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape && _selected.isNotEmpty) {
      _clearSelection();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape && _searching) {
      _closeSearch();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.backspace && !primary) {
      if (_searching) {
        _closeSearch();
        return KeyEventResult.handled;
      }
      final up = _items.where((i) => i.filename == '..').firstOrNull;
      if (up != null) _navigateTo(up);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.f5) {
      unawaited(_loadDirectory(showSpinner: false));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.delete && _selected.isNotEmpty) {
      unawaited(_deleteSelected());
      return KeyEventResult.handled;
    }
    if (primary && key == LogicalKeyboardKey.keyA) {
      _selectAll();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.f2 && _selected.length == 1) {
      _renameSelected();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// Files of any kind, or with [media] the ones in the photo library, which
  /// the iPhone's file picker does not show. Where they go is settled before
  /// the picker opens, since the list may move on meanwhile.
  Future<void> _uploadFile({bool media = false}) async {
    final destination = _currentPath;
    final result = await FilePicker.pickFiles(
      type: media ? FileType.media : FileType.any,
    );
    if (result.isEmpty) return;
    await _uploadLocalFiles([
      for (final file in result)
        if (file.path case final path?) LocalUpload.file(file.name, path),
    ], destination: destination);
  }

  /// A folder picked on this device, with everything in it.
  Future<void> _uploadFolder() async {
    final destination = _currentPath;
    final LocalFolder? folder;
    try {
      folder = await pickLocalFolder();
    } catch (_) {
      if (mounted) {
        AppNotifications.error(
          context,
          Translations.of(context).sftp.uploadFolderFailed,
        );
      }
      return;
    }
    if (folder == null || !mounted) return;
    await _uploadLocalFiles(
      folder.files,
      folders: folder.folders,
      destination: destination,
    );
  }

  /// The rows a drag starting on [item] carries: the selection when [item]
  /// is in it, else [item] alone.
  List<SftpName> _dragItems(SftpName item) =>
      _selected.contains(item.filename) ? _selectedItems : [item];

  SftpDragPayload? _dragPayloadFor(SftpName item) {
    final sftp = _sftp;
    if (sftp == null || _found != null) return null;
    return SftpDragPayload(
      machine: widget.session.profile.id,
      sftp: sftp,
      sourceDirectory: _currentPath,
      items: _dragItems(item),
      origin: this,
      onSourceChanged: () {
        if (mounted) unawaited(_loadDirectory(showSpinner: false));
      },
    );
  }

  /// Whether a drag may land in [destination]: from another machine always,
  /// from this one only where [sftpCanDropOnSameMachine] allows. The list
  /// itself ([listLevel]) takes drops from other lists only - a drop back
  /// onto the folder the rows came from means nothing.
  bool _acceptsDrop(
    SftpDragPayload payload,
    String destination, {
    required bool listLevel,
  }) {
    if (_sftp == null) return false;
    if (listLevel && identical(payload.origin, this)) return false;
    if (payload.machine != widget.session.profile.id) return true;
    return sftpCanDropOnSameMachine(payload, destination);
  }

  /// Settles what the drop does by [sftpDropAction], with the keys held as
  /// the button comes up, and does it.
  Future<void> _onDrop(SftpDragPayload payload, String destination) async {
    final keyboard = HardwareKeyboard.instance;
    final sameList = identical(payload.origin, this);
    final action = sftpDropAction(
      sameMachine: payload.machine == widget.session.profile.id,
      sameList: sameList,
      shift: keyboard.isShiftPressed,
      primary: isMacOSPlatform
          ? keyboard.isMetaPressed
          : keyboard.isControlPressed,
    );
    _keysFocus.requestFocus();
    switch (action) {
      case SftpDropAction.copyAcross:
        await _copyAcross(payload, destination);
      case SftpDropAction.copy || SftpDropAction.move:
        final move = action == SftpDropAction.move;
        if (sameList) _clearSelection();
        await _transferInto(
          payload.items,
          sourceDirectory: payload.sourceDirectory,
          destination: destination,
          move: move,
        );
        if (move && !sameList) payload.onSourceChanged();
    }
  }

  /// A drop from another machine: it is read from there and written here as it
  /// arrives, without a stop on this device.
  Future<void> _copyAcross(SftpDragPayload payload, String destination) async {
    SftpPeer? origin() =>
        _peers.where((peer) => peer.id == payload.machine).firstOrNull;
    await _copyToMachine(
      payload.items,
      sourceDirectory: payload.sourceDirectory,
      destination: destination,
      openSource: () => origin()?.open(),
      source: payload.sftp,
      openTarget: _openOwn,
      machine: _machine,
    );
  }

  /// A copy of rows of this list to [peer].
  Future<void> _copyToPeer(
    List<SftpName> items, {
    required SftpPeer peer,
    required String sourceDirectory,
    required String destination,
  }) => _copyToMachine(
    items,
    sourceDirectory: sourceDirectory,
    destination: destination,
    openSource: _openOwn,
    openTarget: () =>
        _peers.where((other) => other.id == peer.id).firstOrNull?.open() ??
        peer.open(),
    machine: peer.id,
    machineName: peer.name,
  );

  /// Copies [items] from one machine to another. Names already taken are
  /// settled before anything moves.
  ///
  /// The job opens connections of its own: it may outlive both lists, and a
  /// retry may come after either machine was connected again. Only when the
  /// source cannot be opened any more does it fall back on [source].
  Future<void> _copyToMachine(
    List<SftpName> items, {
    required String sourceDirectory,
    required String destination,
    required SftpService? Function() openSource,
    SftpService? source,
    required SftpService Function() openTarget,
    required String machine,
    String? machineName,
  }) async {
    final t = Translations.of(context);
    final entries = [
      for (final item in items)
        if (isEntryName(item.filename)) item,
    ];
    if (entries.isEmpty) return;
    final namesThere = NamesForServer();
    final nameOf = {
      for (final item in entries)
        item: namesThere.take(destination, item.filename),
    };
    final settling = openTarget();
    final Map<String, String>? names;
    try {
      names = await settleUploadClashes(
        context,
        sftp: settling,
        directory: destination,
        entries: [
          for (final item in entries)
            RemoteEntry(nameOf[item]!, isDirectory: _isFolder(item)),
        ],
      );
    } catch (error) {
      if (mounted) AppNotifications.error(context, resolveSftpError(error, t));
      return;
    } finally {
      unawaited(settling.close());
    }
    if (names == null || names.isEmpty || !mounted) return;
    final copies = <CrossCopy>[
      for (final item in entries)
        if (names[nameOf[item]] case final name?)
          (
            from: joinRemotePath(sourceDirectory, item.filename),
            to: joinRemotePath(destination, name),
            isFolder: _isFolder(item) || item.attr.isDirectory,
          ),
    ];
    final label = copies.length == 1
        ? copies.single.to.split('/').last
        : t.sftp.queue.items(count: copies.length);
    final landed = <String>{};
    final closed = <String, int>{};

    Future<void> run() async {
      try {
        await _queue.add<void>(
          kind: TransferJobKind.send,
          label: label,
          retry: () => unawaited(run()),
          run: (job) async {
            final opened = openSource();
            final from = opened ?? source;
            if (from == null) throw Exception('sftp.errors.connectionLost');
            final to = openTarget();
            try {
              await copyBetween(
                source: from,
                target: to,
                entries: copies,
                label: label,
                landed: landed,
                closed: closed,
                cancel: job.cancel,
                onProgress: job.report,
              );
            } finally {
              await Future.wait([to.close(), ?opened?.close()]);
            }
          },
        );
        unawaited(noteSftpFolder(machine, destination));
        if (mounted) {
          AppNotifications.success(context, switch (machineName) {
            final name? => t.sftp.copiedToMachine(name: name),
            null when copies.length == 1 => t.sftp.copiedName(name: label),
            null => t.sftp.copiedCount(count: copies.length),
          });
        }
      } on TransferCancelled {
        if (mounted) AppNotifications.info(context, t.sftp.queue.cancelled);
      } catch (error) {
        if (mounted) {
          AppNotifications.error(context, resolveSftpError(error, t));
        }
      }
      if (mounted && machine == _machine) {
        await _loadDirectory(showSpinner: false);
      }
    }

    await run();
  }

  /// A file connection to this machine for a job to have to itself: it may
  /// still run, or be tried again, when this view is gone and the session has
  /// been connected anew.
  SftpService _openOwn() {
    final session = widget.session;
    final live = widget.liveSession;
    return SftpService.resolving(
      () => (live?.call() ?? session).sftpClient,
      unfinished: widget.unfinishedUploads,
    );
  }

  /// Runs [work] on a connection of its own, and remembers it when that one
  /// learns that the server runs no commands.
  Future<T> _onOwnConnection<T>(Future<T> Function(SftpService sftp) work) =>
      _runOn(_openOwn(), work);

  Future<T> _runOn<T>(
    SftpService sftp,
    Future<T> Function(SftpService sftp) work,
  ) async {
    try {
      return await work(sftp);
    } finally {
      if (sftp.canRunCommands == false && mounted && !_noCommands) {
        setState(() => _noCommands = true);
      }
      await sftp.close();
    }
  }

  /// What a drop from the computer's file manager runs, for a test to call
  /// without a platform drag.
  @visibleForTesting
  Future<void> Function(List<String> paths) get debugUploadDropped =>
      _uploadDropped;

  Future<void> _uploadDropped(List<String> paths) =>
      _uploadPaths(paths, destination: _currentPath);

  /// Uploads [paths] - files, and folders with everything in them - into
  /// [destination]. A folder used to be skipped without a word, since only
  /// files were looked for.
  Future<void> _uploadPaths(
    List<String> paths, {
    required String destination,
  }) async {
    final files = <LocalUpload>[];
    final folders = <String>[];
    for (final path in paths) {
      switch (await FileSystemEntity.type(path)) {
        case FileSystemEntityType.file:
          files.add(
            LocalUpload.file(path.split(Platform.pathSeparator).last, path),
          );
        case FileSystemEntityType.directory:
          final LocalFolder folder;
          try {
            folder = await readLocalFolder(path);
          } on FileSystemException {
            if (mounted) {
              AppNotifications.error(
                context,
                Translations.of(context).sftp.uploadFolderFailed,
              );
            }
            return;
          }
          files.addAll(folder.files);
          folders.addAll(folder.folders);
        default:
          break;
      }
    }
    await _uploadLocalFiles(files, folders: folders, destination: destination);
  }

  /// Names already taken are settled first, in one question for the lot, or a
  /// modal would be asking it from behind the progress.
  ///
  /// A name with a `/` in it is a file inside one of [folders], which are
  /// created first, parents before children. Only the top-level names can
  /// clash; what is inside a folder merges into the one there.
  Future<void> _uploadLocalFiles(
    List<LocalUpload> files, {
    List<String> folders = const [],
    String? destination,
  }) async {
    final sftp = _sftp;
    if ((files.isEmpty && folders.isEmpty) || !mounted || sftp == null) return;
    final target = destination ?? _currentPath;
    String topOf(String name) => name.split('/').first;
    final folderTops = {...folders.map(topOf)};
    final tops = {...files.map((f) => topOf(f.name)), ...folderTops};
    final Map<String, String>? names;
    try {
      names = await settleUploadClashes(
        context,
        sftp: sftp,
        directory: target,
        entries: [
          for (final top in tops)
            RemoteEntry(top, isDirectory: folderTops.contains(top)),
        ],
      );
    } catch (error) {
      if (mounted) {
        AppNotifications.error(
          context,
          resolveSftpError(error, Translations.of(context)),
        );
      }
      return;
    }
    if (names == null || !mounted) return;
    String? settled(String name) => switch (names![topOf(name)]) {
      final top? => '$top${name.substring(topOf(name).length)}',
      null => null,
    };
    final planned = [
      for (final file in files)
        if (settled(file.name) case final name?) file.renamed(name),
    ];
    final plannedFolders = [for (final folder in folders) ?settled(folder)]
      ..sort((a, b) => '/'.allMatches(a).length - '/'.allMatches(b).length);
    if (planned.isEmpty && plannedFolders.isEmpty) return;

    await _runUpload(planned, folders: plannedFolders, directory: target);
  }

  /// Uploads what [_uploadLocalFiles] settled on. A retry asks nothing again
  /// and leaves out what already landed. It can come after this view is gone:
  /// the queue outlives it, and the connection may be another one by then.
  Future<void> _runUpload(
    List<LocalUpload> planned, {
    required List<String> folders,
    required String directory,
  }) async {
    final tops = {
      for (final name in [...planned.map((file) => file.name), ...folders])
        name.split('/').first,
    };
    final label = tops.length == 1
        ? tops.single
        : planned.firstOrNull?.name ?? folders.first;
    final landed = <String>{};
    try {
      await _queue.add<void>(
        kind: TransferJobKind.upload,
        label: label,
        retry: () => unawaited(
          _runUpload(
            [
              for (final file in planned)
                if (!landed.contains(joinRemotePath(directory, file.name)))
                  file,
            ],
            folders: folders,
            directory: directory,
          ),
        ),
        run: (job) async {
          final sftp = _openOwn();
          try {
            await uploadBatch(
              sftp: sftp,
              files: [
                for (final file in planned)
                  (
                    file: file,
                    remotePath: joinRemotePath(directory, file.name),
                  ),
              ],
              folders: [
                for (final folder in folders) joinRemotePath(directory, folder),
              ],
              label: label,
              completeTarget: tops.length == 1
                  ? tops.single
                  : (remotePathSegments(directory).lastOrNull ??
                        sftpPathToDisplay(directory)),
              cancel: job.cancel,
              onProgress: job.report,
              onLanded: landed.add,
              showAndroidComplete: false,
            );
          } finally {
            await sftp.close();
          }
        },
      );
    } catch (e) {
      if (mounted) {
        final t = Translations.of(context);
        if (e is TransferCancelled) {
          AppNotifications.info(context, t.sftp.uploadCancelled);
        } else {
          AppNotifications.error(context, resolveSftpError(e, t));
        }
      }
    }
    if (landed.isNotEmpty) _noteWorkedIn(directory);
    if (mounted && (landed.isNotEmpty || folders.isNotEmpty)) {
      await _loadDirectory(showSpinner: false);
    }
  }

  /// Says where the download landed and offers to open it - a finished
  /// transfer should never end in silence.
  void _announceSaved(SavedDownload saved) {
    if (!mounted) return;
    final t = Translations.of(context);
    final message = saved.fileCount > 1
        ? t.sftp.savedFilesToDownloads(
            count: saved.fileCount,
            folder: saved.fileName,
          )
        : t.sftp.savedToDownloads(name: saved.fileName);
    final box = context.findRenderObject() as RenderBox?;
    final origin = box != null && box.hasSize
        ? (box.localToGlobal(Offset.zero) & box.size)
        : null;
    AppNotifications.success(
      context,
      message,
      actionLabel: saved.uri == null
          ? null
          : platformHas(PlatformFeature.revealInFileManager)
          ? t.contextMenu.showInFolder
          : (isIOSPlatform ? t.sftp.shareDownload : t.sftp.openDownload),
      onAction: saved.uri == null
          ? null
          : platformHas(PlatformFeature.revealInFileManager)
          ? () => DownloadService.revealSavedDownload(saved)
          : () async {
              try {
                await DownloadService.openSavedDownload(
                  saved,
                  sharePositionOrigin: origin,
                );
              } catch (_) {
                if (mounted) {
                  AppNotifications.info(
                    context,
                    isIOSPlatform ? t.sftp.couldNotShare : t.sftp.noAppToOpen,
                  );
                }
              }
            },
    );
  }

  /// Downloads one entry - a file straight through, a directory walked and
  /// copied file by file.
  Future<void> _downloadFile(SftpName item) async {
    if (_sftp == null) return;
    final remotePath = _joinPath(item.filename);
    final name = item.filename.split('/').last;
    final isFolder = _isFolder(item);
    _noteWorkedIn(sftpParentPath(remotePath));

    await _runDownload(
      label: name,
      resume: DownloadResume(),
      run: (job, sftp, resume) => isFolder
          ? DownloadService.downloadSftpDirectory(
              sftp: sftp,
              remotePath: remotePath,
              folderName: name,
              cancel: job.cancel,
              onProgress: job.report,
              resume: resume,
            )
          : DownloadService.downloadSftpFile(
              sftp: sftp,
              remotePath: remotePath,
              fileName: name,
              cancel: job.cancel,
              onProgress: job.report,
              resume: resume,
            ),
    );
  }

  Future<void> _downloadSelected() async {
    final items = _selectedItems;
    if (_sftp == null || items.isEmpty) return;
    if (items.length == 1) {
      _clearSelection();
      return _downloadFile(items.single);
    }
    final t = Translations.of(context);
    final parentPath = _currentPath;
    final entries = [
      for (final item in items)
        SftpEntryRef(
          name: item.filename,
          isDirectory: _isFolder(item),
          size: item.attr.size,
        ),
    ];
    _clearSelection();
    _noteWorkedIn(parentPath);

    await _runDownload(
      label: t.sftp.queue.items(count: items.length),
      resume: DownloadResume(),
      run: (job, sftp, resume) => DownloadService.downloadSftpSelection(
        sftp: sftp,
        parentPath: parentPath,
        entries: entries,
        multiFileLabel: t.sftp.downloadsFolder,
        cancel: job.cancel,
        onProgress: job.report,
        resume: resume,
      ),
    );
  }

  List<SftpName> get _selectedItems => [
    for (final item in _visible)
      if (_selected.contains(item.filename)) item,
  ];

  /// The one place a download is queued and reported: a cancelled transfer
  /// is reported as cancelled rather than as a failure. Paths are settled
  /// before the job is queued, since the browser may have moved on by the
  /// time it runs. A retry goes on with what [resume] kept.
  Future<void> _runDownload({
    required String label,
    required DownloadResume resume,
    required Future<SavedDownload?> Function(
      TransferJob job,
      SftpService sftp,
      DownloadResume resume,
    )
    run,
  }) async {
    final t = Translations.of(context);
    Future<void> attempt() async {
      try {
        final saved = await _queue.add(
          kind: TransferJobKind.download,
          label: label,
          retry: () => unawaited(attempt()),
          onDiscard: () => unawaited(resume.discard()),
          run: (job) => _onOwnConnection((sftp) => run(job, sftp, resume)),
        );
        if (!mounted || saved == null) return;
        _announceSaved(saved);
      } catch (e) {
        if (!mounted) return;
        if (e is TransferCancelled) {
          AppNotifications.info(context, t.sftp.downloadCancelled);
        } else {
          AppNotifications.error(context, resolveSftpError(e, t));
        }
      }
    }

    await attempt();
  }

  Future<void> _deleteItem(SftpName item) async {
    final t = Translations.of(context);
    final name = item.filename.split('/').last;
    final confirmed = await showConfirmDialog(
      context,
      title: t.sftp.deleteTitle,
      message: item.attr.isSymbolicLink
          ? t.sftp.deleteLinkConfirm(filename: name)
          : item.attr.isDirectory
          ? t.sftp.deleteFolderConfirm(filename: name)
          : t.sftp.deleteConfirm(filename: name),
      confirmLabel: t.common.delete,
      destructive: true,
    );
    if (confirmed && mounted) await _delete([item]);
  }

  Future<void> _deleteSelected() async {
    final t = Translations.of(context);
    final items = _selectedItems;
    if (_sftp == null || items.isEmpty) return;
    if (items.length == 1) return _deleteItem(items.single);
    final confirmed = await showConfirmDialog(
      context,
      title: t.sftp.deleteSelectedTitle(count: items.length),
      message: items.any((item) => item.attr.isDirectory)
          ? t.sftp.deleteSelectedFoldersConfirm(count: items.length)
          : t.sftp.deleteSelectedConfirm(count: items.length),
      confirmLabel: t.common.delete,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    _clearSelection();
    await _delete(items);
  }

  /// More than this many files go as a job, with progress and Cancel, the way
  /// a folder always does.
  static const _deletedAtOnce = 20;

  /// Deletes [items]. What is taken straight away is gone before the list is
  /// read again; the rest shows as a job meanwhile. A partly deleted folder
  /// still changed on disk, so the listing is refreshed either way.
  Future<void> _delete(List<SftpName> items) {
    final entries = [
      for (final item in items)
        (
          path: _joinPath(item.filename),
          name: item.filename.split('/').last,
          isFolder: item.attr.isDirectory && !item.attr.isSymbolicLink,
        ),
    ];
    return entries.length > _deletedAtOnce || entries.any((e) => e.isFolder)
        ? _deleteAsJob(entries)
        : _deleteNow(entries);
  }

  Future<void> _deleteNow(List<_Doomed> entries) async {
    final sftp = _sftp;
    if (sftp == null) return;
    setState(() => _isRefreshing = true);
    final failures = <String, Object>{};
    for (final entry in entries) {
      try {
        await sftp.deletePath(entry.path);
      } catch (error) {
        failures[entry.name] = error;
      }
    }
    await _loadDirectory(showSpinner: false);
    if (mounted && failures.isNotEmpty) _showDeleteFailures(failures);
  }

  /// One failure does not strand the rest: every entry is tried, and a retry
  /// takes the ones that are left, which can come after this view is gone.
  Future<void> _deleteAsJob(
    List<_Doomed> entries, [
    Translations? texts,
  ]) async {
    final t = texts ?? Translations.of(context);
    final left = [...entries];
    try {
      await _queue.add<void>(
        kind: TransferJobKind.delete,
        beside: true,
        label: entries.length == 1
            ? entries.single.name
            : t.sftp.queue.items(count: entries.length),
        retry: () => unawaited(_deleteAsJob(left, t)),
        run: (job) => _onOwnConnection((sftp) async {
          final failed = <String, Object>{};
          var removed = 0;
          for (final (i, entry) in entries.indexed) {
            job.cancel.throwIfCancelled();
            void report(int inside) => job.report(
              TransferProgress(
                label: entry.name,
                itemIndex: i + 1,
                itemCount: entries.length,
                bytes: removed + inside,
                fraction: entries.length == 1 ? null : i / entries.length,
              ),
            );
            report(0);
            var inside = 0;
            try {
              await sftp.deleteTree(
                entry.path,
                isDirectory: entry.isFolder,
                cancel: job.cancel,
                onProgress: (count) => report(inside = count),
              );
              left.remove(entry);
            } on TransferCancelled {
              rethrow;
            } catch (error) {
              if (job.cancel.isCancelled) rethrow;
              failed[entry.name] = error;
            }
            removed += inside;
          }
          if (failed.isNotEmpty) throw _TransferFailures(failed);
        }),
      );
    } on _TransferFailures catch (error) {
      if (mounted) _showDeleteFailures(error.failures);
    } on TransferCancelled {
      if (mounted) AppNotifications.info(context, t.sftp.queue.cancelled);
    } catch (error) {
      if (mounted) AppNotifications.error(context, resolveSftpError(error, t));
    }
    if (mounted) await _loadDirectory(showSpinner: false);
  }

  void _showDeleteFailures(Map<String, Object> failures) {
    final t = Translations.of(context);
    final first = failures.entries.first;
    AppNotifications.error(
      context,
      failures.length == 1
          ? '${first.key}: ${resolveSftpError(first.value, t)}'
          : t.sftp.deleteFailedCount(
              count: failures.length,
              error: resolveSftpError(first.value, t),
            ),
    );
  }

  /// The server renames straight over whatever is already called that, so
  /// the overwrite question has to be asked here - the same one an upload
  /// asks.
  Future<void> _renameItem(SftpName item) async {
    final t = Translations.of(context);
    final newName = await showTextInputDialog(
      context,
      title: t.common.rename,
      confirmLabel: t.common.rename,
      initialValue: item.filename,
    );
    if (newName == null || newName.isEmpty || newName == item.filename) return;

    final target = _joinPath(newName);
    if (_sftp != null && await _sftp!.exists(target)) {
      if (!mounted) return;
      if (!await confirmOverwrite(context, newName)) return;
    }
    if (!mounted) return;

    try {
      await _sftp?.rename(_joinPath(item.filename), target);
      await _loadDirectory();
      if (mounted) _bringTo(newName);
    } catch (e) {
      if (mounted) {
        AppNotifications.error(context, resolveSftpError(e, t));
      }
    }
  }

  List<RemoteEntry> _entriesOf(List<SftpName> items) => [
    for (final item in items)
      RemoteEntry(
        item.filename,
        isDirectory: item.attr.isDirectory && !item.attr.isSymbolicLink,
      ),
  ];

  Future<void> _transferSelected({required bool move}) {
    final items = _selectedItems;
    return _transferTo(items, move: move);
  }

  /// Copy to / move to: pick a folder, settle clashes once for the lot, and
  /// have the server do the work. A copy into its own folder can only mean
  /// a second one beside it, so conflicts are skipped and everything keeps
  /// both. Rows found further down are left out: their names are paths, and
  /// the folder they are in is where that is done.
  Future<void> _transferTo(List<SftpName> items, {required bool move}) async {
    final sftp = _sftp;
    if (sftp == null || items.isEmpty || _found != null) return;
    final t = Translations.of(context);
    final sourceDirectory = _currentPath;
    final sources = [for (final item in items) _joinPath(item.filename)];
    final single = items.length == 1 ? items.single.filename : null;

    final picked = await showSftpDestinationPicker(
      context: context,
      sftp: sftp,
      title: switch ((move, single)) {
        (true, final String name) => t.sftp.moveNameTo(name: name),
        (true, null) => t.sftp.moveItemsTo(count: items.length),
        (false, final String name) => t.sftp.copyNameTo(name: name),
        (false, null) => t.sftp.copyItemsTo(count: items.length),
      },
      actionLabel: move ? t.sftp.moveHere : t.sftp.copyHere,
      startPath: sourceDirectory,
      canChoose: (folder) =>
          (move || _commands) &&
          canTransferInto(
            destination: folder,
            sourceDirectory: sourceDirectory,
            sources: sources,
            move: move,
          ),
      canEnter: (folder) => !sources.any((s) => isSameOrInside(folder, s)),
      recent: _places,
      peers: move ? const [] : _peers,
      showHidden: _showHidden,
    );
    if (picked == null || !mounted) return;
    _clearSelection();
    final destination = picked.path;
    if (picked.peer case final peer?) {
      return _copyToPeer(
        items,
        peer: peer,
        sourceDirectory: sourceDirectory,
        destination: destination,
      );
    }
    _noteWorkedIn(destination);
    await _transferInto(
      items,
      sourceDirectory: sourceDirectory,
      destination: destination,
      move: move,
    );
  }

  /// The folders starred here and the last ones worked in, each once.
  List<String> get _places {
    final places = <String>[];
    for (final folder in [
      ...sftpFoldersOf(sftpFavoritesSetting, _machine),
      ...sftpFoldersOf(sftpRecentFoldersSetting, _machine),
    ]) {
      if (!places.any((known) => sameSftpPath(known, folder))) {
        places.add(folder);
      }
    }
    return places;
  }

  /// The server-side copy or move of [items] from [sourceDirectory] into
  /// [destination], on this list's machine: the clashes settled once for the
  /// lot, then the queue does the rest. Copy to / Move to land here after
  /// the folder picker, and so does a drop from a list on the same machine.
  Future<void> _transferInto(
    List<SftpName> items, {
    required String sourceDirectory,
    required String destination,
    required bool move,
  }) async {
    final entries = _entriesOf(items);
    final existing = await _namesIn(destination);
    if (existing == null || !mounted) return;

    var choice = ConflictChoice.keepBoth;
    if (!sameSftpPath(destination, sourceDirectory)) {
      final conflicts = transferConflicts(
        entries,
        existing,
        destination: destination,
      );
      if (conflicts.isNotEmpty) {
        final picked = await askTransferConflict(
          context,
          conflicts,
          total: entries.length,
          folder: destination,
        );
        if (picked == null || !mounted) return;
        choice = picked;
      }
    }
    await _runTransfers(
      sourceDirectory: sourceDirectory,
      entries: entries,
      destination: destination,
      choice: choice,
      move: move,
    );
  }

  Future<void> _duplicate(SftpName item) async {
    if (_sftp == null) return;
    await _runTransfers(
      sourceDirectory: _currentPath,
      entries: _entriesOf([item]),
      destination: _currentPath,
      choice: ConflictChoice.keepBoth,
      move: false,
    );
  }

  /// Read fresh rather than off [_items], which leaves out dotfiles when they
  /// are hidden - and a name picked to keep both must clash with none.
  Future<Set<String>?> _namesIn(String folder) async {
    try {
      final entries = await _sftp!.listDirectory(folder);
      return {for (final e in entries) e.filename};
    } catch (e) {
      if (mounted) {
        AppNotifications.error(
          context,
          resolveSftpError(e, Translations.of(context)),
        );
      }
      return null;
    }
  }

  /// A copy can be cancelled, and then leaves nothing of the entry it was at.
  /// A move cannot, short of leaving the files in two places; neither can
  /// anything on Windows, whose `Copy-Item` takes no word to stop. All of
  /// them can be taken off the queue before they start.
  ///
  /// The destination is listed and the names planned when the job starts,
  /// not when it is queued: a copy queued behind another into the same
  /// folder must not pick the name the first one is about to take.
  ///
  /// One failure does not strand the rest, as with delete - except when the
  /// account has no shell to run `cp`/`mv` on, since nothing after that can
  /// go either.
  Future<void> _runTransfers({
    required String sourceDirectory,
    required List<RemoteEntry> entries,
    required String destination,
    required ConflictChoice choice,
    required bool move,
  }) async {
    final t = Translations.of(context);
    final sftp = _sftp;
    if (sftp == null) return;

    TransferPlan? plan;
    Map<String, Object> failures = const {};
    try {
      await _queue.add<void>(
        kind: move ? TransferJobKind.move : TransferJobKind.copy,
        label: entries.length == 1
            ? entries.single.name
            : t.sftp.queue.items(count: entries.length),
        cancellable: !move && !isWindowsSftpPath(destination),
        run: (job) async {
          final listing = await sftp.listDirectory(destination);
          final planned = planTransfers(
            sourceDirectory: sourceDirectory,
            entries: entries,
            destination: destination,
            existing: {for (final e in listing) e.filename},
            choice: choice,
          );
          plan = planned;
          final failed = <String, Object>{};
          for (final (i, transfer) in planned.transfers.indexed) {
            final count = planned.transfers.length;
            void report([int? bytes, int? total]) => job.report(
              TransferProgress(
                label: transfer.entry.name,
                itemIndex: i + 1,
                itemCount: count,
                bytes: bytes ?? 0,
                totalBytes: total,
                fraction: total == null || total == 0
                    ? (count == 1 ? null : i / count)
                    : (i + bytes! / total) / count,
              ),
            );
            report();
            try {
              await sftp.transferEntry(
                transfer.from,
                transfer.to,
                move: move,
                replace: transfer.replaceExisting,
                cancel: move ? null : job.cancel,
                onBytes: move ? null : report,
              );
            } on TransferCancelled {
              rethrow;
            } catch (e) {
              failed[transfer.entry.name] = e;
              if (sftp.canRunCommands == false) break;
            }
          }
          if (failed.isNotEmpty) throw _TransferFailures(failed);
        },
      );
    } on _TransferFailures catch (e) {
      failures = e.failures;
    } on TransferCancelled {
      if (!mounted) return;
      AppNotifications.info(context, t.sftp.queue.cancelled);
      if (plan != null) await _loadDirectory(showSpinner: false);
      return;
    } catch (e) {
      if (mounted) AppNotifications.error(context, resolveSftpError(e, t));
      return;
    }
    if (mounted) await _loadDirectory(showSpinner: false);
    final ran = plan;
    if (!mounted || ran == null) return;
    if (ran.transfers.isEmpty) {
      AppNotifications.info(context, t.sftp.nothingTransferred);
      return;
    }

    if (failures.isEmpty) {
      final done = ran.transfers.length;
      final name = ran.transfers.first.to.split('/').last;
      var message = switch ((move, done)) {
        (true, 1) => t.sftp.movedName(name: name),
        (true, _) => t.sftp.movedCount(count: done),
        (false, 1) => t.sftp.copiedName(name: name),
        (false, _) => t.sftp.copiedCount(count: done),
      };
      if (ran.skipped > 0) {
        message = '$message  ·  ${t.sftp.skippedCount(count: ran.skipped)}';
      }
      AppNotifications.success(context, message);
    } else if (failures.length == 1) {
      final entry = failures.entries.single;
      AppNotifications.error(
        context,
        '${entry.key}: ${resolveSftpError(entry.value, t)}',
      );
    } else {
      final error = resolveSftpError(failures.values.first, t);
      AppNotifications.error(
        context,
        move
            ? t.sftp.moveFailedCount(count: failures.length, error: error)
            : t.sftp.copyFailedCount(count: failures.length, error: error),
      );
    }
  }

  Future<void> _createFolder() async {
    final t = Translations.of(context);
    final name = await showTextInputDialog(
      context,
      title: t.sftp.newFolderTitle,
      confirmLabel: t.sftp.create,
      hintText: t.sftp.folderNameHint,
    );
    if (name == null || name.isEmpty || _sftp == null) return;
    await _create(name, (sftp, path) => sftp.createDirectory(path));
  }

  /// Makes [name] in the folder on screen and brings the list to it. False
  /// when it could not be made, which has been said by then.
  Future<bool> _create(
    String name,
    Future<void> Function(SftpService sftp, String path) make,
  ) async {
    final sftp = _sftp!;
    final path = _joinPath(name);
    final folder = _currentPath;
    try {
      if (await sftp.exists(path)) {
        throw Exception('sftp.errors.alreadyExists');
      }
      await make(sftp, path);
    } catch (e) {
      if (mounted) {
        final t = Translations.of(context);
        AppNotifications.error(
          context,
          t.sftp.createFailed(error: resolveSftpError(e, t)),
        );
      }
      return false;
    }
    _noteWorkedIn(folder);
    if (mounted) await _loadDirectory();
    if (mounted) _bringTo(name);
    return true;
  }

  /// A new file opens at once: it was made to be written in.
  Future<void> _createFile() async {
    final t = Translations.of(context);
    final name = await showTextInputDialog(
      context,
      title: t.sftp.newFileTitle,
      confirmLabel: t.sftp.create,
      hintText: t.sftp.fileNameHint,
    );
    if (name == null || name.isEmpty || _sftp == null) return;
    final path = _joinPath(name);
    if (!await _create(name, (sftp, path) => sftp.createEmptyFile(path))) {
      return;
    }
    if (!mounted) return;
    _openEditor(
      SftpName(filename: name, longname: '', attr: SftpFileAttrs(size: 0)),
      path: path,
    );
  }

  /// Unpacks an archive into a folder of its own beside it, so a careless one
  /// does not spill over everything here.
  Future<void> _extract(SftpName item) async {
    final t = Translations.of(context);
    final directory = _currentPath;
    final archive = joinRemotePath(directory, item.filename);
    await _runBeside(
      kind: TransferJobKind.extract,
      label: item.filename,
      directory: directory,
      done: (folder) => t.sftp.extractedTo(folder: folder),
      run: (sftp, cancel) => sftp.extractArchive(archive, cancel: cancel),
    );
  }

  Future<void> _compressSelected() => _compress(_selectedItems);

  /// Packs [items] into one archive in the folder they are in. A name already
  /// taken gives way, and what it was called instead is said at the end.
  Future<void> _compress(List<SftpName> items) async {
    if (items.isEmpty) return;
    final t = Translations.of(context);
    final directory = _currentPath;
    final names = [for (final item in items) item.filename];
    final wanted = await showSftpCompressDialog(
      context,
      suggestedName: names.length == 1
          ? names.single
          : remotePathSegments(directory).lastOrNull?.replaceAll(':', '') ??
                t.sftp.compressName,
      initialFormat: isWindowsSftpPath(directory)
          ? ArchiveFormat.zip
          : ArchiveFormat.tarGz,
    );
    if (wanted == null || !mounted) return;
    _clearSelection();
    await _runBeside(
      kind: TransferJobKind.compress,
      label: wanted.name,
      directory: directory,
      done: (name) => t.sftp.compressedTo(name: name),
      run: (sftp, cancel) => sftp.createArchive(
        directory,
        names,
        wanted.name,
        format: wanted.format,
        cancel: cancel,
      ),
    );
  }

  /// Runs work the server does on its own, next to the transfers, and shows
  /// what it left in [directory], which [run] answers with the name of.
  Future<void> _runBeside({
    required TransferJobKind kind,
    required String label,
    required String directory,
    required String Function(String result) done,
    required Future<String> Function(SftpService sftp, CancelToken cancel) run,
  }) async {
    final t = Translations.of(context);
    Future<void> attempt() async {
      String? result;
      try {
        result = await _queue.add<String>(
          kind: kind,
          label: label,
          beside: true,
          cancellable: !isWindowsSftpPath(directory),
          retry: () => unawaited(attempt()),
          run: (job) => _onOwnConnection((sftp) => run(sftp, job.cancel)),
        );
        _noteWorkedIn(directory);
        if (mounted) AppNotifications.success(context, done(result));
      } on TransferCancelled {
        if (mounted) AppNotifications.info(context, t.sftp.queue.cancelled);
      } catch (error) {
        if (mounted) {
          AppNotifications.error(context, resolveSftpError(error, t));
        }
      }
      if (!mounted || _currentPath != directory) return;
      await _loadDirectory(showSpinner: false);
      if (result != null &&
          mounted &&
          _currentPath == directory &&
          !_searching) {
        _bringTo(result, select: _selected.isEmpty);
      }
    }

    await attempt();
  }

  /// Reads the first few KB and decides from the bytes - not from the name -
  /// whether the file is text the editor can safely round-trip. Results are
  /// cached per directory listing. A file this account may not read counts as
  /// text: the editor is where it can be opened as root.
  Future<TextProbe?> _probeText(SftpName item) async {
    final path = _joinPath(item.filename);
    final cached = _textProbes[path];
    if (cached != null) return cached;
    final sftp = _sftp;
    if (sftp == null) return null;

    setState(() => _probingPaths.add(path));
    try {
      const headSize = 8 * 1024;
      final head = await sftp.readFileHead(path, maxBytes: headSize);
      final probe = probeTextContent(
        head,
        truncated: item.attr.size != null && item.attr.size! > head.length,
      );
      _textProbes[path] = probe;
      return probe;
    } catch (e) {
      if (!mounted) return null;
      if (e.toString().contains('sftp.errors.permissionDenied')) {
        return const TextProbe.text();
      }
      AppNotifications.error(
        context,
        resolveSftpError(e, Translations.of(context)),
      );
      return null;
    } finally {
      if (mounted) setState(() => _probingPaths.remove(path));
    }
  }

  /// A pushed route carries no ambient theme with it, unlike a dialog or a
  /// sheet - what it shows is still part of the session, so it is wrapped back
  /// into the session's colours by hand.
  Future<void> _pushWindow(Widget screen) => pushAppWindow<void>(
    context,
    builder: (_) => TerminalSchemeTheme(child: screen),
  );

  /// The list is read again once the editor closes after a save, so the
  /// row shows the size and date the file has now.
  void _openEditor(SftpName item, {String? path, bool preview = false}) {
    final file = path ?? _joinPath(item.filename);
    var saved = false;
    _pushWindow(
      SftpEditorScreen(
        session: widget.session,
        fileItem: item,
        path: file,
        sftp: _sftp,
        startInPreview: preview,
        onSaved: () => saved = true,
        onShowEnd: () => _openEnd(item, path: file),
      ),
    ).then((_) {
      if (!saved) return;
      _noteWorkedIn(sftpParentPath(file));
      if (mounted) _loadDirectory(showSpinner: false);
    });
  }

  void _openEnd(SftpName item, {String? path}) {
    if (_sftp == null || !mounted) return;
    unawaited(
      _pushWindow(
        SftpTailScreen(
          sftp: _sftp!,
          path: path ?? _joinPath(item.filename),
          name: item.filename.split('/').last,
        ),
      ),
    );
  }

  void _openDocument(SftpName item, PreviewKind kind) {
    if (_sftp == null) return;
    unawaited(
      _pushWindow(
        SftpDocumentScreen(
          sftp: _sftp!,
          path: _joinPath(item.filename),
          name: item.filename.split('/').last,
          kind: kind,
          size: item.attr.size,
          onDownload: () => unawaited(_downloadFile(item)),
        ),
      ),
    );
  }

  void _openPreview(SftpName item) {
    switch (previewKindOf(item.filename)) {
      case PreviewKind.image:
        _openImage(item);
      case PreviewKind.markdown:
        _openEditor(item, preview: true);
      case final PreviewKind kind:
        _openDocument(item, kind);
      case null:
        break;
    }
  }

  /// When the file is not text, its actions menu still offers opening it,
  /// just not by default - this opens the same menu the row's own `⋮`
  /// button would.
  Future<void> _openFile(SftpName item) async {
    final kind = previewKindOf(item.filename);
    if (kind != null && kind != PreviewKind.markdown) {
      _openPreview(item);
      return;
    }
    final probe = await _probeText(item);
    if (!mounted) return;
    if (probe == null) return;
    if (probe.isText) {
      isTooLargeToEdit(item.attr.size) ? _openEnd(item) : _openEditor(item);
      return;
    }
    _menuOpenerFor(_joinPath(item.filename)).value = Object();
  }

  /// Whether the preview screen mutated anything is flagged on the way out
  /// rather than returned as a pop result: a route that has to report one
  /// needs `canPop: false`, which costs the predictive-back preview.
  /// Reloading once on return rather than on each delete keeps it to a
  /// single round trip.
  void _openImage(SftpName item) {
    if (_sftp == null) return;
    final siblings = _visible
        .where(
          (i) => i.filename != '..' && fileTypeOf(i.filename) == FileKind.image,
        )
        .toList();
    var mutated = false;
    pushAppWindow<void>(
      context,
      builder: (_) => TerminalSchemeTheme(
        child: SftpImagePreviewScreen(
          sftp: _sftp!,
          path: _joinPath(item.filename),
          filename: item.filename.split('/').last,
          fileSize: item.attr.size,
          modifyTime: item.attr.modifyTime,
          directoryPath: _currentPath,
          siblingImages: siblings,
          onMutated: () => mutated = true,
          transferQueue: _queue,
        ),
      ),
    ).then((_) {
      if (mutated && mounted) _loadDirectory(showSpinner: false);
    });
  }

  /// What [SftpFileActionsMenu] reports back once a row's action is picked.
  void _handleFileAction(SftpFileAction action, SftpName item) {
    final t = Translations.of(context);
    final path = _joinPath(item.filename);
    switch (action) {
      case SftpFileAction.openEditor:
        _openEditor(item);
      case SftpFileAction.preview:
        _openPreview(item);
      case SftpFileAction.showEnd:
        _openEnd(item);
      case SftpFileAction.showInFolder:
        unawaited(_showInFolder(item));
      case SftpFileAction.openTerminal:
        widget.onOpenTerminal?.call(path);
      case SftpFileAction.download:
        _downloadFile(item);
      case SftpFileAction.extract:
        unawaited(_extract(item));
      case SftpFileAction.copyPath:
        copyToClipboard(
          context,
          sftpPathToDisplay(path),
          message: t.sftp.pathCopied,
        );
      case SftpFileAction.rename:
        _renameItem(item);
      case SftpFileAction.copyTo:
        _transferTo([item], move: false);
      case SftpFileAction.moveTo:
        _transferTo([item], move: true);
      case SftpFileAction.duplicate:
        _duplicate(item);
      case SftpFileAction.compress:
        unawaited(_compress([item]));
      case SftpFileAction.favorite:
        _toggleFavorite(path);
      case SftpFileAction.details:
        unawaited(_showDetails(path, isFolder: _isFolder(item)));
      case SftpFileAction.delete:
        _deleteItem(item);
    }
  }

  void _handleFolderAction(SftpFolderAction action) {
    switch (action) {
      case SftpFolderAction.refresh:
        unawaited(_loadDirectory(showSpinner: false));
      case SftpFolderAction.sort:
        unawaited(_showSortMenu());
      case SftpFolderAction.showHidden:
        unawaited(_toggleShowHidden());
      case SftpFolderAction.favorite:
        _toggleFavorite(_currentPath);
      case SftpFolderAction.openTerminal:
        widget.onOpenTerminal?.call(_currentPath);
      case SftpFolderAction.diskUsage:
        if (_sftp case final sftp?) {
          unawaited(showSftpUsage(context, sftp: sftp, path: _currentPath));
        }
      case SftpFolderAction.details:
        unawaited(_showDetails(_currentPath, isFolder: true));
    }
  }

  /// A star is taken away however the folder's path was spelled when it got
  /// it.
  void _toggleFavorite(String path) {
    final starred = sftpFoldersOf(
      sftpFavoritesSetting,
      _machine,
    ).where((folder) => sameSftpPath(folder, path)).firstOrNull;
    unawaited(toggleSftpFavorite(_machine, starred ?? path));
  }

  Future<void> _showDetails(String path, {required bool isFolder}) async {
    final sftp = _sftp;
    if (sftp == null) return;
    final changed = await showSftpDetails(
      context,
      sftp: sftp,
      path: path,
      isFolder: isFolder,
    );
    if (changed && mounted) await _loadDirectory(showSpinner: false);
  }

  Future<void> _showSortMenu() async {
    final result = await showSftpSortSheet(
      context,
      field: _sortField,
      descending: _sortDescending,
    );
    if (result != null && mounted) await _setSort(result.$1, result.$2);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _background,
      child: Column(
        children: [
          if (_selectionMode)
            SftpSelectionBar(
              count: _selected.length,
              copyAvailable: _copyAvailable,
              onClear: _clearSelection,
              onCopy: () => _transferSelected(move: false),
              onMove: () => _transferSelected(move: true),
              onDelete: _deleteSelected,
              onSelectAll: _selectAll,
              onDownload: _downloadSelected,
              onCompress: _commands ? _compressSelected : null,
            )
          else if (_searching)
            SftpSearchBar(
              controller: _searchText,
              focusNode: _searchFocus,
              onChanged: _onSearchChanged,
              onSubmitted: () {
                if (isDesktopPlatform) _keysFocus.requestFocus();
                unawaited(_searchBelow());
              },
              onLeave: _leaveSearchField,
              onClose: _closeSearch,
            )
          else
            SftpPathBar(
              currentPath: _currentPath,
              refreshing: _isRefreshing,
              showHidden: _showHidden,
              locations: buildSftpQuickLocations(
                homePath: _homePath,
                currentPath: _currentPath,
                rootNames: _rootNames,
              ),
              favorites: sftpFoldersOf(sftpFavoritesSetting, _machine),
              recent: sftpFoldersOf(sftpRecentFoldersSetting, _machine),
              home: _homePath,
              terminalAvailable: widget.onOpenTerminal != null,
              onNavigateToSegment: _navigateToSegment,
              onNavigateToPath: _navigateToPath,
              onLocationsMenuOpened: () => unawaited(_loadQuickLocations()),
              onPathSubmitted: _navigateToTypedPath,
              onSearch: _openSearch,
              onAction: _handleFolderAction,
              onEditingChanged: (editing) =>
                  setState(() => _editingPath = editing),
              trailing: _sftp != null ? _buildAddButton() : null,
            ),
          if (_searching && !_selectionMode) ?_buildSearchStatus(),
          const AppDivider(),
          Expanded(
            child: Stack(
              children: [
                _buildDesktopInput(_buildList()),
                if (_editingPath)
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () =>
                          FocusManager.instance.primaryFocus?.unfocus(),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// What stands between the search field and the list: the way to look in the
  /// folders below as well, that it is being done, or what it found.
  Widget? _buildSearchStatus() {
    final t = Translations.of(context);
    final wanted = _searchText.text.trim();
    if (wanted.isEmpty) return null;
    final folder = remotePathSegments(_currentPath).lastOrNull ?? '/';
    if (_finding != null) {
      return SftpSearchStatus(
        label: t.sftp.searchingIn(folder: folder),
        busy: true,
        onCancel: _cancelSearchBelow,
      );
    }
    return switch (_found) {
      null => SftpSearchStatus(
        label: t.sftp.searchSubfolders,
        onTap: () => unawaited(_searchBelow()),
      ),
      (entries: [], more: _) => SftpSearchStatus(
        label: t.sftp.searchNothing(folder: folder, query: wanted),
      ),
      (:final entries, more: true) => SftpSearchStatus(
        label: t.sftp.searchMore(count: entries.length),
      ),
      (:final entries, more: false) => SftpSearchStatus(
        label: t.sftp.searchCount(count: entries.length),
      ),
    };
  }

  /// The "+" trigger, sitting in the path bar beside sort and hidden files
  /// rather than floating over the list - down there it covered the last row
  /// and the overflow button on it, since the list has no bottom padding.
  ///
  /// Still an [AppActionDropdown] rather than a button that opens a menu: it
  /// anchors its own menu to whatever tap lands on its `child`, and a real
  /// button's ink response would fight it for that gesture.
  Widget _buildAddButton() {
    final t = Translations.of(context);
    return AppActionDropdown<_AddAction>(
      width: 220,
      onSelected: (action) {
        switch (action) {
          case _AddAction.upload:
            _uploadFile();
          case _AddAction.uploadFolder:
            _uploadFolder();
          case _AddAction.uploadPhotos:
            _uploadFile(media: true);
          case _AddAction.newFolder:
            _createFolder();
          case _AddAction.newFile:
            _createFile();
        }
      },
      items: [
        DropdownItem(
          value: _AddAction.upload,
          intrinsicHeight: true,
          child: AppDropdownItem(
            icon: PhosphorIconsRegular.uploadSimple,
            label: t.sftp.uploadFiles,
          ),
        ),
        DropdownItem(
          value: _AddAction.uploadFolder,
          intrinsicHeight: true,
          child: AppDropdownItem(
            icon: PhosphorIconsRegular.folderSimplePlus,
            label: t.sftp.uploadFolder,
          ),
        ),
        if (platformHas(PlatformFeature.photoLibraryPicker))
          DropdownItem(
            value: _AddAction.uploadPhotos,
            intrinsicHeight: true,
            child: AppDropdownItem(
              icon: PhosphorIconsRegular.images,
              label: t.sftp.uploadPhotos,
            ),
          ),
        DropdownItem(
          value: _AddAction.newFolder,
          intrinsicHeight: true,
          child: AppDropdownItem(
            icon: PhosphorIconsRegular.folderPlus,
            label: t.sftp.newFolder,
            trailing: ShortcutHint.of(SftpShortcuts.newFolder),
          ),
        ),
        DropdownItem(
          value: _AddAction.newFile,
          intrinsicHeight: true,
          child: AppDropdownItem(
            icon: PhosphorIconsRegular.filePlus,
            label: t.sftp.newFile,
            trailing: ShortcutHint.of(SftpShortcuts.newFile),
          ),
        ),
      ],
      child: SizedBox.square(
        dimension: 40,
        child: Icon(
          PhosphorIconsRegular.plus,
          color: _accent,
          size: AppTheme.icon22,
        ),
      ),
    );
  }

  /// What [SftpPathBar] reports back once a typed or pasted path is
  /// submitted - still in display form, trimmed.
  void _navigateToTypedPath(String value) {
    final path = displayPathToSftp(value);
    if (path.isNotEmpty) {
      _history.add(_currentPath);
      _currentPath = path;
    }
    _loadDirectory();
  }

  /// A click anywhere in the list - between rows, under the last one -
  /// leaves the keys with the browser, as a file manager does. The screen
  /// around it drops the focus on a click of empty space, on the same
  /// pointer-up, so the focus is taken now and once more a frame later.
  void _keepKeysAfterClick(PointerUpEvent event) {
    if (event.kind != PointerDeviceKind.mouse) return;
    _keysFocus.requestFocus();
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted && !_keysFocus.hasFocus) _keysFocus.requestFocus();
      })
      ..scheduleFrame();
  }

  /// On a desktop the list takes keys and dropped files. A phone gets the
  /// list as it was: no keys to take, nothing dragged in from outside.
  Widget _buildDesktopInput(Widget list) {
    if (!isDesktopPlatform) return list;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerUp: _keepKeysAfterClick,
      child: Focus(
        focusNode: _keysFocus,
        onKeyEvent: _onBrowserKey,
        child: DragTarget<SftpDragPayload>(
          onWillAcceptWithDetails: (details) =>
              _acceptsDrop(details.data, _currentPath, listLevel: true),
          onAcceptWithDetails: (details) =>
              unawaited(_onDrop(details.data, _currentPath)),
          builder: (context, candidates, _) => _withDragHighlight(
            show: candidates.isNotEmpty,
            child: FileDropArea(
              label: Translations.of(
                context,
              ).sftp.dropToUpload(folder: sftpPathToDisplay(_currentPath)),
              accent: _accent,
              highlightKey: const ValueKey('sftpDropTarget'),
              onDrop: (files) => unawaited(
                _uploadDropped([for (final file in files) file.path]),
              ),
              child: list,
            ),
          ),
        ),
      ),
    );
  }

  /// The frame and the line of text over the list while rows dragged out of
  /// another list hover over it.
  Widget _withDragHighlight({required bool show, required Widget child}) {
    if (!show) return child;
    return Stack(
      children: [
        child,
        Positioned.fill(
          child: IgnorePointer(
            child: Container(
              key: const ValueKey('sftpDragTarget'),
              margin: const EdgeInsets.all(AppTheme.space8),
              decoration: BoxDecoration(
                color: _accent.withValues(alpha: 0.08),
                border: Border.all(color: _accent, width: 1.5),
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              ),
              alignment: Alignment.center,
              child: Text(
                Translations.of(
                  context,
                ).sftp.dropToCopyInto(folder: sftpPathToDisplay(_currentPath)),
                style: TextStyle(
                  color: _accent,
                  fontSize: AppTheme.font14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Pulling the list down refreshes it on a phone only. A desktop has no
  /// pull - a wheel at the top of a list is just a wheel at the top - and
  /// refreshes on [SftpShortcuts.refresh], the path bar's button or the
  /// Files menu.
  Widget _buildList() {
    final t = Translations.of(context);
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_error.isNotEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.space20),
          child: EmptyStatePanel(
            icon: PhosphorIconsRegular.warningCircle,
            title: _error,
            tone: EmptyStateTone.error,
            action: OutlinedButton(
              onPressed: () =>
                  unawaited(_sftp == null ? _initSftp() : _initAndLoad()),
              child: Text(t.common.retry),
            ),
          ),
        ),
      );
    }
    final rows = _visible;
    final nothing = !rows.any((item) => item.filename != '..');
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = isDesktopPlatform
            ? SftpColumns.forWidth(constraints.maxWidth)
            : null;
        final list = ListView.builder(
          controller: _listScroll,
          padding: EdgeInsets.zero,
          physics: columns == null
              ? const AlwaysScrollableScrollPhysics()
              : null,
          itemExtent: columns == null ? null : kSftpRowHeight,
          itemCount: rows.length,
          itemBuilder: (context, index) =>
              _buildItem(rows[index], columns: columns),
        );
        final body = columns != null
            ? list
            : RefreshIndicator(
                onRefresh: () => _loadDirectory(showSpinner: false),
                child: list,
              );
        return Column(
          children: [
            if (_isRefreshing)
              LinearProgressIndicator(
                minHeight: 2,
                color: _accent,
                backgroundColor: _surface.invisible,
              ),
            if (columns != null)
              SftpColumnHeader(
                columns: columns,
                field: _sortField,
                descending: _sortDescending,
                onSort: (field, descending) =>
                    unawaited(_setSort(field, descending)),
              ),
            Expanded(
              child: nothing && !_isRefreshing && _found == null
                  ? Stack(
                      children: [
                        body,
                        Positioned.fill(child: _buildNothing(t)),
                      ],
                    )
                  : body,
            ),
          ],
        );
      },
    );
  }

  /// Said over a list with no rows but the way up. The list stays under it,
  /// so it can still be pulled down and dropped on.
  Widget _buildNothing(Translations t) => IgnorePointer(
    child: Center(
      child: SingleChildScrollView(
        child: EmptyStatePanel(
          compact: true,
          icon: _searching
              ? PhosphorIconsRegular.magnifyingGlass
              : PhosphorIconsRegular.folderOpen,
          title: _searching
              ? t.sftp.searchNothingHere(query: _searchText.text.trim())
              : t.sftp.emptyFolder,
        ),
      ),
    ),
  );

  /// A phone opens a row on a tap and selects on a long press. A desktop
  /// selects on a click and opens on the second ([_onDesktopClick]), opens
  /// the row's menu on a right click, and lays the listing out as a table
  /// ([columns]) under a header that sorts it. Its rows carry no checkmark:
  /// the highlight says which are selected, and the `⋮` stays where it was.
  Widget _buildItem(SftpName item, {required SftpColumns? columns}) {
    final isUp = item.filename == '..';
    final path = _joinPath(item.filename);
    final desktop = isDesktopPlatform;
    final row = SftpFileRow(
      item: item,
      isFolder: _isFolder(item),
      columns: columns,
      isCursor: desktop && _cursor == item.filename,
      isSelected: _selected.contains(item.filename),
      selectionMode: !desktop && _selectionMode,
      isProbing: _probingPaths.contains(path),
      probe: _textProbes[path],
      runProbe: () => _probeText(item),
      opener: _menuOpenerFor(path),
      actions: isUp ? const [] : _rowActions(item, Translations.of(context)),
      isFlashing: _flashing == item.filename,
      onTap: () {
        _keysFocus.requestFocus();
        if (desktop) {
          _onDesktopClick(item);
          return;
        }
        if (_selectionMode && !isUp) {
          _toggleSelected(item.filename);
          return;
        }
        _navigateTo(item);
      },
      onLongPress: () {
        if (isUp || desktop || _found != null) return;
        _toggleSelected(item.filename);
      },
      onAction: (action) => _handleFileAction(action, item),
    );
    if (isUp || !desktop) return row;
    Widget result = GestureDetector(
      onSecondaryTapDown: (details) =>
          _onRowSecondaryTap(item, details.globalPosition),
      child: row,
    );
    if (_isFolder(item) && _found == null) {
      final folder = result;
      result = DragTarget<SftpDragPayload>(
        onWillAcceptWithDetails: (details) =>
            _acceptsDrop(details.data, path, listLevel: false),
        onAcceptWithDetails: (details) =>
            unawaited(_onDrop(details.data, path)),
        builder: (context, candidates, _) => candidates.isEmpty
            ? folder
            : Container(
                foregroundDecoration: BoxDecoration(
                  color: _accent.withValues(alpha: 0.08),
                  border: Border.all(color: _accent, width: 1.5),
                ),
                child: folder,
              ),
      );
    }
    final payload = _dragPayloadFor(item);
    if (payload == null) return result;
    return Draggable<SftpDragPayload>(
      data: payload,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: SftpDragFeedback(items: payload.items),
      onDragStarted: () {
        if (!_selected.contains(item.filename)) _selectOnly(item.filename);
      },
      child: result,
    );
  }
}

/// One entry to delete; a link is never a folder here, however it leads.
typedef _Doomed = ({String path, String name, bool isFolder});

/// What one job failed to do, by entry name. Reads as the
/// first error, which is what the transfer list shows for the job.
class _TransferFailures implements Exception {
  const _TransferFailures(this.failures);

  final Map<String, Object> failures;

  @override
  String toString() => failures.values.first.toString();
}
