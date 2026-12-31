import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../i18n/strings.g.dart';
import '../../models/active_session.dart';
import '../../models/profile_group.dart';
import '../../models/session_tab.dart';
import '../../models/snippet.dart';
import '../../models/ssh_key.dart';
import '../../models/ssh_profile.dart';
import '../../models/tunnel.dart';
import '../../providers/anonymize_provider.dart';
import '../../providers/groups_provider.dart';
import '../../providers/profiles_provider.dart';
import '../../providers/snippets_provider.dart';
import '../../providers/ssh_keys_provider.dart';
import '../../providers/ssh_session_manager_provider.dart';
import '../../providers/terminal_overlay_provider.dart';
import '../../providers/tunnels_provider.dart';
import '../../services/analytics/analytics_service.dart';
import '../../services/app/identity_anonymizer.dart';
import '../../services/search/global_search.dart';
import '../../services/ssh/ssh_link.dart';
import '../../services/ssh/ssh_session_manager.dart';
import '../../services/storage/group_storage.dart';
import '../../theme/theme.dart';
import '../../utils/display_host.dart';
import '../../utils/group_match.dart';
import '../../utils/platform_info.dart';
import '../../widgets/groups/group_dot.dart';
import '../../widgets/profiles/profile_avatar.dart';
import '../../widgets/profiles/profile_form_dialog.dart';
import '../../widgets/tunnels/tunnel_card.dart';
import '../../widgets/ui/app_card.dart';
import '../../widgets/ui/app_divider.dart';
import '../../widgets/ui/app_sheet.dart';
import '../../widgets/ui/empty_state.dart';
import '../../widgets/ui/large_title_scaffold.dart';
import '../../widgets/ui/section_header.dart';
import '../../widgets/ui/section_navigator.dart';
import '../../widgets/ui/tag_chip.dart';
import '../keys/key_form_screen.dart';
import '../snippets/snippet_run_screen.dart';
import '../snippets/snippet_runs_screen.dart';
import '../tunnels/tunnel_form_screen.dart';
import 'global_search_launcher.dart';

/// One search over everything: machines (name, address, username), their
/// sessions, groups, tunnels, snippets and keys. Opened from the box at the top of
/// each main screen, which flies up to become this screen's field.
///
/// A tap does what it does on the item's own screen - a machine connects,
/// a session opens, a snippet runs, a key opens for editing. A group does
/// not leave: it narrows the search to itself, shown as a chip under the
/// field. Enter takes the best match.
///
/// With [onPick] it only picks a machine out of [pickFrom] - the new-session
/// sheet opens it that way: no sessions, groups, snippets or keys, every
/// machine listed while nothing is typed, and a tap hands the machine back
/// instead of opening it. [header] says what the pick is for.
class GlobalSearchScreen extends ConsumerStatefulWidget {
  const GlobalSearchScreen({
    super.key,
    required this.heroTag,
    this.hint,
    this.pickFrom,
    this.onPick,
    this.header,
    this.typedAhead,
  });

  final Object heroTag;
  final String? hint;
  final List<SshProfile>? pickFrom;
  final ValueChanged<SshProfile>? onPick;
  final Widget? header;

  /// What was typed before the field could take the keys. It is in the field
  /// when the search opens, and what is added meanwhile follows it.
  final ValueListenable<String>? typedAhead;

  @override
  ConsumerState<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

/// What was typed into the search as an address to connect to, or null
/// for a plain search: a single word would parse as a host name, so only
/// something with a user, a dot or a port counts - `root@web`,
/// `10.0.0.5`, `web:2222`, a pasted `ssh` command.
@visibleForTesting
SshLink? quickConnectTarget(String query) {
  final text = query.trim();
  final target = parseSshTarget(text);
  if (target == null) return null;
  final looksLikeAddress =
      target.user != null ||
      text.contains('.') ||
      text.contains(':') ||
      text.startsWith('ssh ');
  return looksLikeAddress ? target : null;
}

class _GlobalSearchScreenState extends ConsumerState<GlobalSearchScreen> {
  late final SshSessionManager _manager = ref.read(sshSessionManagerProvider);

  late final _controller = TextEditingController();
  final _focusNode = FocusNode();
  String _query = '';

  /// How much of [GlobalSearchScreen.typedAhead] is in the field.
  int _takenAhead = 0;
  ProfileGroup? _scope;
  List<SshKey> _keys = const [];
  Animation<double>? _routeAnimation;

  /// Every result in the order drawn, and the one of them Enter opens -
  /// moved with the arrow keys, null for where it starts ([_selected]), as
  /// after every change to the list.
  List<Object> _items = const [];
  int? _cursor;

  /// The address typed, when it is one; first in [_items].
  SshLink? _quick;
  final _cursorKey = GlobalKey();

  /// A phone's soft keyboard has no arrows, so the cursor is only drawn on a
  /// desktop or once a hardware keyboard has moved it.
  bool _arrowed = false;

  /// Set when a result takes the user to the terminal. The box then does not
  /// fly back to the list: the list is not what they are looking at.
  bool _leavingForTerminal = false;

  bool get _picking => widget.onPick != null;

  @override
  void initState() {
    super.initState();
    widget.typedAhead?.addListener(_takeTypedAhead);
    _takeTypedAhead();
    if (!_picking) unawaited(_loadKeys());
  }

  /// Waits for the route's hero flight to land before opening the keyboard:
  /// opening it mid-flight resizes the page under the hero and the flight
  /// ends somewhere else. A desktop opens the search as a palette, with no
  /// flight and no keyboard to resize anything, so the field takes the keys
  /// at once - typed while the palette fades in, they would land elsewhere. The animation is read after the first frame, since
  /// before the route is installed it is a stand-in that already reads as
  /// completed.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_routeAnimation != null) return;
    final animation = ModalRoute.of(context)?.animation;
    _routeAnimation = animation;
    if (animation == null || isDesktopPlatform) {
      _focusNode.requestFocus();
      return;
    }
    animation.addStatusListener(_focusWhenLanded);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && animation.isCompleted) {
        _focusWhenLanded(AnimationStatus.completed);
      }
    });
  }

  /// Requests focus one frame after the hero flight lands: the field only
  /// exists from the frame after the flight, since until then the hero holds
  /// an empty placeholder where it goes.
  void _focusWhenLanded(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _routeAnimation?.removeStatusListener(_focusWhenLanded);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  /// Puts the keys typed on the way here behind what the field holds.
  void _takeTypedAhead() {
    final typed = widget.typedAhead?.value ?? '';
    if (typed.length <= _takenAhead) return;
    final text = _controller.text + typed.substring(_takenAhead);
    _takenAhead = typed.length;
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    if (!mounted) return;
    setState(() {
      _query = text;
      _cursor = null;
    });
  }

  @override
  void dispose() {
    widget.typedAhead?.removeListener(_takeTypedAhead);
    _routeAnimation?.removeStatusListener(_focusWhenLanded);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _loadKeys() async {
    final keys = await ref.read(sshKeyStorageProvider).loadKeys();
    if (mounted) setState(() => _keys = keys);
  }

  void _setQuery(String value) => setState(() {
    _query = value;
    _cursor = null;
  });

  void _clear() {
    _controller.clear();
    _setQuery('');
    _focusNode.requestFocus();
  }

  void _enterGroup(ProfileGroup group) {
    _controller.clear();
    setState(() {
      _query = '';
      _scope = group;
      _cursor = null;
    });
    _focusNode.requestFocus();
  }

  void _leaveGroup() {
    setState(() {
      _scope = null;
      _cursor = null;
    });
    _focusNode.requestFocus();
  }

  void _openMachine(SshProfile profile) {
    if (_picking) {
      _leaveForTerminal();
      widget.onPick!(profile);
      return;
    }
    final overlay = ref.read(terminalOverlayProvider.notifier);
    _leaveForTerminal();
    overlay.openProfile(profile);
  }

  void _openSession(ActiveSessionView session) {
    final overlay = ref.read(terminalOverlayProvider.notifier);
    _leaveForTerminal();
    overlay.show(session.id, session.profile, scope: SiblingScope.none);
  }

  /// Heroes are paired on the frame after the pop, so turning this one off
  /// in the same call is in time to keep it on the ground.
  void _leaveForTerminal() {
    setState(() => _leavingForTerminal = true);
    Navigator.of(context).pop();
  }

  Future<void> _runSnippet(Snippet snippet) async {
    final batchId = await showSnippetRunScreen(context, snippet);
    if (batchId == null || !mounted) return;
    unawaited(AnalyticsService.instance.screen(AnalyticsScreen.snippetRuns));
    await pushAppPage<void>(
      context,
      window: true,
      title: Translations.of(context).snippets.runsTitle,
      builder: (_) => const SnippetRunsScreen(),
    );
  }

  Future<void> _editKey(SshKey key) async {
    await showKeyFormScreen(context, existing: key);
    if (!mounted) return;
    ref.read(sshKeysRevisionProvider.notifier).bump();
    await _loadKeys();
  }

  /// Starts on the first thing found: a machine that is saved has its key or
  /// password, so it goes before connecting to the address as typed. That is
  /// where Enter starts when nothing else was found.
  int get _selected {
    final found = _items.indexWhere((item) => !identical(item, _quick));
    return math.min(_cursor ?? math.max(found, 0), _items.length - 1);
  }

  void _openSelected() {
    if (_items.isNotEmpty) _open(_items[_selected]);
  }

  /// Up and down move the cursor through the results while the field keeps
  /// the focus, so typing and picking never take turns.
  KeyEventResult _onFieldKey(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final step = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowDown => 1,
      LogicalKeyboardKey.arrowUp => -1,
      _ => 0,
    };
    if (step == 0) return KeyEventResult.ignored;
    if (_items.isEmpty) return KeyEventResult.handled;
    setState(() {
      _arrowed = true;
      _cursor = (_selected + step) % _items.length;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _cursorKey.currentContext;
      if (row == null || !row.mounted) return;
      unawaited(
        Scrollable.ensureVisible(
          row,
          duration: AppTheme.interactiveDuration,
          alignmentPolicy: step > 0
              ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
              : ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        ),
      );
    });
    return KeyEventResult.handled;
  }

  void _open(Object item) {
    switch (item) {
      case final SshLink target:
        _quickConnectOrSave(target);
      case final SshProfile p:
        _openMachine(p);
      case final ActiveSessionView s:
        _openSession(s);
      case final GroupHit g:
        _enterGroup(g.group);
      case final Snippet s:
        unawaited(_runSnippet(s));
      case final Tunnel tunnel:
        unawaited(showTunnelFormScreen(context, existing: tunnel));
      case final SshKey k:
        unawaited(_editKey(k));
    }
  }

  /// Connects to the address typed; one without a user can only be saved.
  void _quickConnectOrSave(SshLink target) {
    final user = target.user;
    if (user == null) {
      unawaited(_saveAsMachine(target));
      return;
    }
    _openMachine(
      quickConnectProfile(
        id: const Uuid().v4(),
        host: target.host,
        port: target.port,
        username: user,
      ),
    );
  }

  Future<void> _saveAsMachine(SshLink target) async {
    await pushAppForm<void>(
      context,
      builder: (_) => ProfileFormDialog(prefill: target),
    );
    if (!mounted) return;
    _focusNode.unfocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  /// Shown as a palette on a desktop, the screen has no back arrow: it is
  /// left with Esc or a click beside it, with nothing to go back from.
  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final colors = context.colors;
    final profiles = ref.watch(profilesProvider);
    final groups = ref.watch(profileGroupsProvider);
    final snippets = ref.watch(snippetsProvider);
    final tunnels = ref.watch(tunnelsProvider);

    return Scaffold(
      backgroundColor: colors.backgroundPrimary,
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: _manager,
          builder: (context, _) {
            final manager = _manager;
            final pool = widget.pickFrom ?? profiles;
            var results = globalSearch(
              query: _query,
              profiles: pool,
              groups: groups,
              sessions: _picking ? const [] : manager.tabs,
              snippets: _picking ? const [] : snippets,
              tunnels: _picking ? const [] : tunnels,
              keys: _picking ? const [] : _keys,
              generalLabel: t.groups.general,
              scope: _scope?.name,
              recentLimit: _picking ? pool.length : 5,
            );
            if (_picking) {
              results = GlobalSearchResults(machines: results.machines);
            }
            _quick = quickConnectTarget(_query);
            _items = [
              ?_quick,
              for (final section in results.sections)
                ...results.itemsOf(section),
            ];
            final browsing = _query.trim().isEmpty && _scope == null;

            return ContentGutter(
              builder: (context, gutter) => Column(
                children: [
                  Padding(
                    padding: gutter.add(
                      const EdgeInsets.fromLTRB(
                        AppTheme.space4,
                        AppTheme.space8,
                        AppTheme.space16,
                        AppTheme.space8,
                      ),
                    ),
                    child: Row(
                      children: [
                        if (!AppModalScope.isDialog(context))
                          IconButton(
                            tooltip: t.globalSearch.back,
                            icon: const Icon(PhosphorIconsRegular.arrowLeft),
                            color: colors.textSecondary,
                            onPressed: () => Navigator.of(context).pop(),
                          )
                        else
                          const SizedBox(width: AppTheme.space12),
                        Expanded(child: _field(t, results)),
                      ],
                    ),
                  ),
                  if (widget.header case final header?)
                    Padding(
                      padding: gutter.add(
                        const EdgeInsets.fromLTRB(
                          AppTheme.space16,
                          0,
                          AppTheme.space16,
                          AppTheme.space12,
                        ),
                      ),
                      child: header,
                    ),
                  if (_scope != null)
                    Padding(
                      padding: gutter.add(
                        const EdgeInsets.fromLTRB(
                          AppTheme.space16,
                          0,
                          AppTheme.space16,
                          AppTheme.space8,
                        ),
                      ),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: _ScopeChip(
                          group: _scope!,
                          label: t.globalSearch.inGroup(
                            group: _groupLabel(t, _scope!.name),
                          ),
                          tooltip: t.globalSearch.leaveGroup,
                          onClear: _leaveGroup,
                        ),
                      ),
                    ),
                  Expanded(
                    child: _Entrance(
                      animation: _routeAnimation,
                      child: _results(t, results, browsing, gutter),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _field(Translations t, GlobalSearchResults results) {
    final colors = context.colors;
    return HeroMode(
      enabled: !_leavingForTerminal,
      child: Hero(
        tag: widget.heroTag,
        flightShuttleBuilder: searchBoxFlight(_hint(t)),
        child: SearchBox(
          focused: 1,
          child: Row(
            children: [
              Expanded(
                child: Focus(
                  canRequestFocus: false,
                  skipTraversal: true,
                  onKeyEvent: _onFieldKey,
                  child: TextField(
                    key: const ValueKey('globalSearchField'),
                    selectAllOnFocus: false,
                    controller: _controller,
                    focusNode: _focusNode,
                    onChanged: _setQuery,
                    onSubmitted: (_) => _openSelected(),
                    textInputAction: TextInputAction.search,
                    autocorrect: false,
                    enableSuggestions: false,
                    style: TextStyle(
                      fontFamily: AppTheme.uiFamily,
                      fontSize: AppTheme.font15,
                      color: colors.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: _hint(t),
                      hintStyle: TextStyle(
                        fontFamily: AppTheme.uiFamily,
                        fontSize: AppTheme.font14,
                        color: colors.textSecondary,
                      ),
                      isDense: true,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ),
              if (_query.isNotEmpty)
                IconButton(
                  tooltip: t.globalSearch.clear,
                  onPressed: _clear,
                  icon: Icon(
                    PhosphorIconsRegular.x,
                    size: AppTheme.icon16,
                    color: colors.textTertiary,
                  ),
                )
              else
                const SizedBox(width: AppTheme.space12),
            ],
          ),
        ),
      ),
    );
  }

  Widget _results(
    Translations t,
    GlobalSearchResults results,
    bool browsing,
    EdgeInsets gutter,
  ) {
    final terms = _query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((term) => term.isNotEmpty)
        .toList();
    final manager = _manager;
    final current = _items.isEmpty || !(isDesktopPlatform || _arrowed)
        ? null
        : _items[_selected];
    Widget row(Object item, Widget child) {
      final selected = identical(item, current);
      return _Cursor(
        key: selected ? _cursorKey : null,
        selected: selected,
        child: child,
      );
    }

    Widget? section(SearchSection kind) => switch (kind) {
      SearchSection.sessions when results.sessions.isNotEmpty => _Section(
        title: browsing ? t.globalSearch.openSessions : t.globalSearch.sessions,
        children: [
          for (final s in results.sessions)
            row(
              s,
              _SessionResult(
                session: s,
                terms: terms,
                onTap: () => _openSession(s),
              ),
            ),
        ],
      ),
      SearchSection.machines when results.machines.isNotEmpty => _Section(
        title: browsing && !_picking
            ? t.globalSearch.recentMachines
            : t.globalSearch.machines,
        children: [
          for (final p in results.machines)
            row(
              p,
              _MachineResult(
                profile: p,
                groupLabel: _groupLabel(t, p.group),
                live: manager.getSessionsForProfile(p.id).isNotEmpty,
                terms: terms,
                onTap: () => _openMachine(p),
              ),
            ),
        ],
      ),
      SearchSection.groups when results.groups.isNotEmpty => _Section(
        title: t.globalSearch.groups,
        children: [
          for (final g in results.groups)
            row(
              g,
              _GroupResult(
                hit: g,
                label: _groupLabel(t, g.group.name),
                terms: terms,
                onTap: () => _enterGroup(g.group),
              ),
            ),
        ],
      ),
      SearchSection.tunnels when results.tunnels.isNotEmpty => _Section(
        title: t.globalSearch.tunnels,
        children: [
          for (final tunnel in results.tunnels)
            row(
              tunnel,
              _TunnelResult(
                tunnel: tunnel,
                terms: terms,
                onTap: () =>
                    unawaited(showTunnelFormScreen(context, existing: tunnel)),
              ),
            ),
        ],
      ),
      SearchSection.snippets when results.snippets.isNotEmpty => _Section(
        title: t.globalSearch.snippets,
        children: [
          for (final s in results.snippets)
            row(
              s,
              _SnippetResult(
                snippet: s,
                terms: terms,
                onTap: () => _runSnippet(s),
              ),
            ),
        ],
      ),
      SearchSection.keys when results.keys.isNotEmpty => _Section(
        title: t.globalSearch.keys,
        children: [
          for (final k in results.keys)
            row(
              k,
              _KeyResult(
                sshKey: k,
                groupLabel: _groupLabel(t, k.group),
                terms: terms,
                onTap: () => _editKey(k),
              ),
            ),
        ],
      ),
      _ => null,
    };
    final quick = _quickConnect(t, row);
    final sections = [
      ?quick,
      for (final kind in results.sections) ?section(kind),
    ];

    if (sections.isEmpty) {
      return ListView(
        padding: gutter,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          EmptyStateHint(
            icon: PhosphorIconsRegular.magnifyingGlass,
            text: browsing
                ? (_picking ? t.terminal.noDevices : t.globalSearch.emptyHint)
                : t.globalSearch.noResults(query: _query.trim()),
          ),
        ],
      );
    }

    return ListView(
      padding: gutter.add(
        EdgeInsets.fromLTRB(
          AppTheme.space16,
          AppTheme.space4,
          AppTheme.space16,
          AppTheme.space24 + MediaQuery.paddingOf(context).bottom,
        ),
      ),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        for (final (i, section) in sections.indexed) ...[
          if (i > 0) const SizedBox(height: AppTheme.space20),
          section,
        ],
        if (browsing && !_picking) ...[
          const SizedBox(height: AppTheme.space16),
          Text(
            t.globalSearch.emptyHint,
            style: context.colors.uiSmall.copyWith(
              color: context.colors.textTertiary,
            ),
          ),
        ],
      ],
    );
  }

  /// What was typed, read as an SSH address: connect to it once, without
  /// saving it or putting the agent on it, or save it as a machine. Null
  /// when it is not an address. Connecting needs a user, so a bare host
  /// only offers saving.
  Widget? _quickConnect(Translations t, Widget Function(Object, Widget) row) {
    final target = _quick;
    if (target == null) return null;
    final user = target.user;
    final colors = context.colors;
    final save = _ResultRow(
      key: const ValueKey('quickConnectSave'),
      leading: Icon(PhosphorIconsRegular.plus, color: colors.textSecondary),
      title: t.globalSearch.quickConnectSave,
      subtitle: t.globalSearch.quickConnectSaveHint,
      terms: const [],
      onTap: () => unawaited(_saveAsMachine(target)),
    );
    return _Section(
      title: t.globalSearch.quickConnect,
      children: [
        if (user != null)
          row(
            target,
            _ResultRow(
              key: const ValueKey('quickConnect'),
              leading: Icon(
                PhosphorIconsRegular.lightning,
                color: colors.primary,
              ),
              title: t.globalSearch.quickConnectTo(
                target: target.port == 22
                    ? '$user@${target.host}'
                    : '$user@${displayHost(target.host)}:${target.port}',
              ),
              subtitle: t.globalSearch.quickConnectHint,
              terms: const [],
              onTap: () => _quickConnectOrSave(target),
            ),
          ),
        if (user == null) row(target, save) else save,
      ],
    );
  }

  String _hint(Translations t) => widget.hint ?? t.globalSearch.hint;

  String _groupLabel(Translations t, String group) {
    final known = [for (final g in ref.read(profileGroupsProvider)) g.name];
    final resolved =
        resolveGroupName(group, known) ?? GroupStorage.defaultGroup;
    return isSameGroup(resolved, GroupStorage.defaultGroup)
        ? t.groups.general
        : resolved;
  }
}

/// Results rise into place once the box has landed, rather than sliding up
/// with the page under a hero that is still in the air.
class _Entrance extends StatelessWidget {
  const _Entrance({required this.animation, required this.child});

  final Animation<double>? animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final parent = animation;
    if (parent == null) return child;
    final curved = CurvedAnimation(
      parent: parent,
      curve: const Interval(0.35, 1, curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.03),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            left: AppTheme.space4,
            bottom: AppTheme.space8,
          ),
          child: SectionHeader(title),
        ),
        AppCard.fields(
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0) const AppDivider(indent: 64),
              child,
            ],
          ],
        ),
      ],
    );
  }
}

class _ScopeChip extends StatelessWidget {
  const _ScopeChip({
    required this.group,
    required this.label,
    required this.tooltip,
    required this.onClear,
  });

  final ProfileGroup group;
  final String label;
  final String tooltip;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return TagChip(
      key: const ValueKey('globalSearchScope'),
      label: label,
      selected: true,
      leading: GroupDot(colorHex: group.colorHex, size: 8),
      trailing: IconButton(
        tooltip: tooltip,
        visualDensity: VisualDensity.compact,
        onPressed: onClear,
        icon: Icon(
          PhosphorIconsRegular.x,
          size: AppTheme.icon14,
          color: colors.primary,
        ),
      ),
    );
  }
}

/// Marks the result row Enter opens, for [_ResultRow] to draw.
class _Cursor extends InheritedWidget {
  const _Cursor({super.key, required this.selected, required super.child});

  final bool selected;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Cursor>()?.selected ?? false;

  @override
  bool updateShouldNotify(_Cursor old) => selected != old.selected;
}

/// One row of results: something round on the left, a title with the typed
/// words picked out, a line under it, and an optional trailing hint.
class _ResultRow extends StatelessWidget {
  const _ResultRow({
    super.key,
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.terms,
    required this.onTap,
    this.trailing,
    this.subtitleMono = false,
  });

  final Widget leading;
  final String title;
  final String subtitle;
  final List<String> terms;
  final VoidCallback onTap;
  final Widget? trailing;
  final bool subtitleMono;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final subtitleStyle = (subtitleMono ? colors.monoSmall : colors.uiSmall)
        .copyWith(color: colors.textTertiary);
    return InkWell(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppTheme.interactiveDuration,
        color: _Cursor.of(context)
            ? colors.primaryHighlight
            : colors.primaryHighlight.invisible,
        padding: const EdgeInsets.fromLTRB(
          AppTheme.space14,
          AppTheme.space10,
          AppTheme.space12,
          AppTheme.space10,
        ),
        child: Row(
          children: [
            SizedBox(width: 36, child: Center(child: leading)),
            const SizedBox(width: AppTheme.space14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    _highlighted(
                      title,
                      terms,
                      colors.itemTitle.copyWith(fontSize: AppTheme.font15),
                      colors.primary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: AppTheme.space2),
                    Text.rich(
                      _highlighted(
                        subtitle,
                        terms,
                        subtitleStyle,
                        colors.primary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: AppTheme.space8),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

/// [text] with every occurrence of a typed word drawn in [accent].
TextSpan _highlighted(
  String text,
  List<String> terms,
  TextStyle style,
  Color accent,
) {
  if (terms.isEmpty || text.isEmpty) return TextSpan(text: text, style: style);
  final lower = text.toLowerCase();
  final marked = List<bool>.filled(text.length, false);
  for (final term in terms) {
    var from = 0;
    while (true) {
      final at = lower.indexOf(term, from);
      if (at < 0) break;
      for (var i = at; i < at + term.length && i < text.length; i++) {
        marked[i] = true;
      }
      from = at + term.length;
    }
  }
  final spans = <TextSpan>[];
  var start = 0;
  for (var i = 1; i <= text.length; i++) {
    if (i == text.length || marked[i] != marked[start]) {
      spans.add(
        TextSpan(
          text: text.substring(start, i),
          style: marked[start]
              ? style.copyWith(color: accent, fontWeight: FontWeight.w700)
              : null,
        ),
      );
      start = i;
    }
  }
  return TextSpan(style: style, children: spans);
}

class _MachineResult extends ConsumerWidget {
  const _MachineResult({
    required this.profile,
    required this.groupLabel,
    required this.live,
    required this.terms,
    required this.onTap,
  });

  final SshProfile profile;
  final String groupLabel;
  final bool live;
  final List<String> terms;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final anonymize = ref.watch(anonymizeProvider);
    final name = anonymize ? IdentityAnonymizer.name(profile.id) : profile.name;
    final user = anonymize
        ? IdentityAnonymizer.username(profile.id)
        : profile.username;
    final host = anonymize ? IdentityAnonymizer.host(profile.id) : profile.host;
    return _ResultRow(
      leading: ProfileAvatar(
        iconName: profile.iconName,
        colorHex: profile.colorHex,
        isActive: live,
        size: 36,
      ),
      title: name,
      subtitle: profile.isLocal
          ? '$user@$host · $groupLabel'
          : '$user@$host:${profile.port} · $groupLabel',
      terms: terms,
      onTap: onTap,
      trailing: Icon(
        PhosphorIconsRegular.caretRight,
        size: AppTheme.icon16,
        color: context.colors.textTertiary,
      ),
    );
  }
}

class _SessionResult extends ConsumerWidget {
  const _SessionResult({
    required this.session,
    required this.terms,
    required this.onTap,
  });

  final ActiveSessionView session;
  final List<String> terms;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Translations.of(context);
    final colors = context.colors;
    final anonymize = ref.watch(anonymizeProvider);
    final profile = session.profile;
    final machine = anonymize
        ? IdentityAnonymizer.name(profile.id)
        : profile.name;
    final address = anonymize
        ? '${IdentityAnonymizer.username(profile.id)}@${IdentityAnonymizer.host(profile.id)}'
        : '${profile.username}@${profile.host}';
    final muxName = session.muxName;
    final connecting = session.connecting && !session.dropped;
    final connected = !session.dropped && !connecting;
    final resumable = session.multiplexer.isPersistent;
    final accent = connecting
        ? colors.primary
        : connected
        ? colors.success
        : resumable
        ? colors.warning
        : colors.textTertiary;

    return _ResultRow(
      leading: _IconAvatar(
        icon: PhosphorIconsRegular.terminalWindow,
        color: accent,
      ),
      title: muxName != null ? SessionTab.displayName(muxName) : address,
      subtitle: muxName != null ? '$machine · $address' : machine,
      terms: terms,
      onTap: onTap,
      trailing: Text(
        connecting
            ? t.connection.connecting
            : connected
            ? session.uptimeFormatted
            : resumable
            ? t.session.detached
            : t.connection.disconnected,
        style: colors.uiSmall.copyWith(
          color: accent,
          fontWeight: connected ? FontWeight.w400 : FontWeight.w600,
        ),
      ),
    );
  }
}

class _GroupResult extends StatelessWidget {
  const _GroupResult({
    required this.hit,
    required this.label,
    required this.terms,
    required this.onTap,
  });

  final GroupHit hit;
  final String label;
  final List<String> terms;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final contents = [
      if (hit.machines > 0) t.globalSearch.machineCount(n: hit.machines),
      if (hit.tunnels > 0) t.globalSearch.tunnelCount(n: hit.tunnels),
      if (hit.snippets > 0) t.globalSearch.snippetCount(n: hit.snippets),
      if (hit.keys > 0) t.globalSearch.keyCount(n: hit.keys),
    ];
    return _ResultRow(
      leading: _IconAvatar(
        icon: PhosphorIconsRegular.folderSimple,
        color: hit.group.colorHex == null
            ? context.colors.textTertiary
            : ProfileAvatarColor.forHex(hit.group.colorHex).color,
      ),
      title: label,
      subtitle: contents.isEmpty
          ? t.globalSearch.emptyGroup
          : contents.join(' · '),
      terms: terms,
      onTap: onTap,
      trailing: Icon(
        PhosphorIconsRegular.funnelSimple,
        size: AppTheme.icon16,
        color: context.colors.textTertiary,
      ),
    );
  }
}

class _TunnelResult extends ConsumerWidget {
  const _TunnelResult({
    required this.tunnel,
    required this.terms,
    required this.onTap,
  });

  final Tunnel tunnel;
  final List<String> terms;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Translations.of(context);
    final anonymize = ref.watch(anonymizeProvider);
    final machine = ref
        .watch(profilesProvider)
        .where((profile) => profile.id == tunnel.profileId)
        .firstOrNull;
    final route = tunnelRoute(t, tunnel, anonymize: anonymize);
    return _ResultRow(
      leading: _IconAvatar(
        icon: PhosphorIconsRegular.arrowsLeftRight,
        color: ProfileAvatarColor.colors.first.color,
      ),
      title: tunnelTitle(t, tunnel, anonymize: anonymize),
      subtitle: [
        if (machine != null)
          anonymize ? IdentityAnonymizer.name(machine.id) : machine.name,
        if (tunnel.name != null) route,
      ].join(' · '),
      terms: terms,
      onTap: onTap,
      trailing: Icon(
        PhosphorIconsRegular.pencilSimple,
        size: AppTheme.icon16,
        color: context.colors.textTertiary,
      ),
    );
  }
}

class _SnippetResult extends StatelessWidget {
  const _SnippetResult({
    required this.snippet,
    required this.terms,
    required this.onTap,
  });

  final Snippet snippet;
  final List<String> terms;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _ResultRow(
      leading: _IconAvatar(
        icon: PhosphorIconsRegular.codeBlock,
        color: ProfileAvatarColor.colors.first.color,
      ),
      title: snippet.name,
      subtitle: snippet.command.split('\n').first,
      subtitleMono: true,
      terms: terms,
      onTap: onTap,
      trailing: Icon(
        PhosphorIconsRegular.play,
        size: AppTheme.icon16,
        color: context.colors.textTertiary,
      ),
    );
  }
}

class _KeyResult extends StatelessWidget {
  const _KeyResult({
    required this.sshKey,
    required this.groupLabel,
    required this.terms,
    required this.onTap,
  });

  final SshKey sshKey;
  final String groupLabel;
  final List<String> terms;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return _ResultRow(
      leading: _IconAvatar(
        icon: PhosphorIconsRegular.key,
        color: ProfileAvatarColor.colors.first.color,
      ),
      title: sshKey.name,
      subtitle: '${sshKey.typeLabel} · $groupLabel',
      terms: terms,
      onTap: onTap,
      trailing: Icon(
        PhosphorIconsRegular.pencilSimple,
        size: AppTheme.icon16,
        color: colors.textTertiary,
      ),
    );
  }
}

/// The leading glyph of anything that is not a machine: the icon alone, in
/// its colour. Only machines carry the round avatar, so they stay the ones
/// that read as places to connect to.
class _IconAvatar extends StatelessWidget {
  const _IconAvatar({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      Icon(icon, size: AppTheme.icon22, color: color);
}
