import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../models/profile_group.dart';
import '../../models/ssh_profile.dart';
import '../../models/tunnel.dart';
import '../../providers/anonymize_provider.dart';
import '../../providers/groups_provider.dart';
import '../../providers/profiles_provider.dart';
import '../../providers/ssh_session_manager_provider.dart';
import '../../providers/tunnels_provider.dart';
import '../../services/app/app_commands.dart';
import '../../services/storage/group_storage.dart';
import '../../theme/theme.dart';
import '../../utils/group_match.dart';
import '../../widgets/groups/group_filter_chips.dart';
import '../../widgets/groups/group_picker_sheet.dart';
import '../../widgets/groups/group_section_header.dart';
import '../../widgets/tunnels/tunnel_card.dart';
import '../../widgets/ui/app_notifications.dart';
import '../../widgets/ui/confirm_dialog.dart';
import '../../widgets/ui/context_menu.dart';
import '../../widgets/ui/empty_state.dart';
import '../../widgets/ui/large_title_scaffold.dart';
import '../../widgets/ui/list_section_header.dart';
import '../../widgets/ui/selection_action_bar.dart';
import '../../widgets/window/app_menu.dart';
import '../search/global_search_launcher.dart';
import 'tunnel_form_screen.dart';
import 'tunnel_page_screen.dart';

/// Every saved tunnel by group, each with its own switch. Nothing here needs
/// a terminal: a tunnel turned on makes its own connection where no session
/// of the machine is open. Over them, those that open sessions have for
/// themselves.
class TunnelsScreen extends ConsumerStatefulWidget {
  const TunnelsScreen({super.key});

  @override
  ConsumerState<TunnelsScreen> createState() => _TunnelsScreenState();
}

class _TunnelsScreenState extends ConsumerState<TunnelsScreen> {
  String _selectedGroup = '';
  final Set<String> _selectedIds = {};
  late final VoidCallback _unregisterEscape;

  /// Esc on a desktop drops the selection, as a click on its X does.
  bool _clearSelectionOnEscape() {
    if (!mounted || _selectedIds.isEmpty) return false;
    setState(_selectedIds.clear);
    return true;
  }

  @override
  void initState() {
    super.initState();
    _unregisterEscape = AppCommands.instance.registerEscape(
      _clearSelectionOnEscape,
    );
  }

  @override
  void dispose() {
    _unregisterEscape();
    super.dispose();
  }

  void _toggleSelection(String id) => setState(() {
    if (!_selectedIds.remove(id)) _selectedIds.add(id);
  });

  /// Ctrl-click on a desktop picks the row, as a long press does.
  void _onTap(Tunnel tunnel) {
    if (_selectedIds.isNotEmpty || selectionModifierPressed) {
      _toggleSelection(tunnel.id);
    } else {
      unawaited(showTunnelFormScreen(context, existing: tunnel));
    }
  }

  /// The tunnel's right-click menu on a desktop.
  List<ContextMenuEntry?> _menu(Tunnel tunnel, SshProfile? machine) {
    final t = Translations.of(context);
    return [
      if (machine != null && tunnel.pageUrl != null)
        ContextMenuEntry(
          label: t.tunnels.open,
          icon: PhosphorIconsRegular.browser,
          onSelected: () => unawaited(_openPage(tunnel, machine)),
        ),
      ContextMenuEntry(
        label: t.contextMenu.edit,
        icon: PhosphorIconsRegular.pencilSimple,
        onSelected: () =>
            unawaited(showTunnelFormScreen(context, existing: tunnel)),
      ),
      ContextMenuEntry(
        label: t.contextMenu.select,
        icon: PhosphorIconsRegular.checkSquare,
        onSelected: () => _toggleSelection(tunnel.id),
      ),
      null,
      ContextMenuEntry(
        label: t.contextMenu.delete,
        icon: PhosphorIconsRegular.trash,
        destructive: true,
        onSelected: () => unawaited(_delete(tunnel)),
      ),
    ];
  }

  /// Opens the page of [tunnel], turning it on first where it is off.
  Future<void> _openPage(Tunnel tunnel, SshProfile machine) async {
    if (!ref.read(tunnelManagerProvider).reportOf(tunnel.id).isOn) {
      await ref.read(tunnelsProvider.notifier).turnOn(tunnel, machine);
    }
    if (!mounted || !ref.read(tunnelManagerProvider).reportOf(tunnel.id).isOn) {
      return;
    }
    await openTunnelPage(context, tunnel, machine);
  }

  Future<void> _delete(Tunnel tunnel) async {
    final t = Translations.of(context);
    final name = tunnelTitle(t, tunnel, anonymize: ref.read(anonymizeProvider));
    final confirmed = await showConfirmDialog(
      context,
      title: t.tunnels.deleteTitle,
      message: t.tunnels.deleteConfirm(name: name),
      confirmLabel: t.common.delete,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await ref.read(tunnelsProvider.notifier).delete([tunnel.id]);
    if (!mounted) return;
    setState(() => _selectedIds.remove(tunnel.id));
    AppNotifications.success(context, t.tunnels.deleted(name: name));
  }

  Future<void> _moveSelected() async {
    final all = ref.read(tunnelsProvider);
    final moved = all.where((s) => _selectedIds.contains(s.id)).toList();
    if (moved.isEmpty) return;

    final profileGroups = ref.read(profileGroupsProvider);
    final groupsList = [...profileGroups];
    if (!groupsList.any(
      (g) => isSameGroup(g.name, GroupStorage.defaultGroup),
    )) {
      groupsList.insert(0, const ProfileGroup(name: GroupStorage.defaultGroup));
    }

    final allSameGroup = moved.every(
      (s) => isSameGroup(s.group, moved.first.group),
    );
    final currentGroup = allSameGroup
        ? resolveGroupName(moved.first.group, groupsList.map((g) => g.name)) ??
              moved.first.group
        : null;

    final targetGroup = await showGroupPickerSheet(
      context,
      groups: groupsList,
      current: currentGroup,
    );
    if (targetGroup == null || !mounted) return;

    final count = moved.length;
    await ref
        .read(tunnelsProvider.notifier)
        .moveToGroup(_selectedIds, targetGroup);

    if (!mounted) return;
    setState(() {
      _selectedIds.clear();
    });

    final t = Translations.of(context);
    final groupName = isSameGroup(targetGroup, GroupStorage.defaultGroup)
        ? t.groups.general
        : targetGroup;
    AppNotifications.success(
      context,
      t.selection.moved(n: count, count: count, group: groupName),
    );
  }

  Future<void> _deleteSelected() async {
    final count = _selectedIds.length;
    if (count == 0) return;

    final t = Translations.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: t.selection.deleteTitle(n: count, count: count),
      message: t.selection.deleteConfirm,
      confirmLabel: t.common.delete,
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    await ref.read(tunnelsProvider.notifier).delete(_selectedIds);

    if (!mounted) return;
    setState(() {
      _selectedIds.clear();
    });

    AppNotifications.success(
      context,
      t.selection.deleted(n: count, count: count),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final tunnels = ref.watch(tunnelsProvider);
    final saved = {for (final tunnel in tunnels) tunnel.id};
    final temporary = [
      for (final tunnel in ref.watch(sessionTunnelsProvider))
        if (!saved.contains(tunnel.id)) tunnel,
    ];
    final machines = {
      for (final profile in ref.watch(profilesProvider)) profile.id: profile,
    };
    final groups = [...ref.watch(profileGroupsProvider)];
    if (!groups.any((g) => isSameGroup(g.name, GroupStorage.defaultGroup))) {
      groups.insert(0, const ProfileGroup(name: GroupStorage.defaultGroup));
    }
    final byGroup = <String, List<Tunnel>>{};
    for (final tunnel in tunnels) {
      final group =
          resolveGroupName(tunnel.group, groups.map((g) => g.name)) ??
          GroupStorage.defaultGroup;
      (byGroup[group] ??= []).add(tunnel);
    }
    final populated = [
      for (final group in groups)
        if (byGroup.containsKey(group.name)) group,
    ];
    final shown = [
      for (final group in populated)
        if (_selectedGroup.isEmpty || isSameGroup(group.name, _selectedGroup))
          group,
    ];
    final visibleIds = [
      for (final group in shown)
        for (final tunnel in byGroup[group.name]!) tunnel.id,
    ];

    return SectionMenus(
      menus: (t) => [
        AppMenu(t.window.menuTunnels, [
          [
            AppMenuItem(
              label: t.tunnels.newTitle,
              icon: PhosphorIconsRegular.plus,
              onSelected: () => showTunnelFormScreen(context),
            ),
          ],
        ]),
      ],
      child: LargeTitleScaffold(
        title: t.tunnels.title,
        resizeToAvoidBottomInset: false,
        bodyBuilder: (context, controller, gutter) => SelectionActionHost(
          bar: _selectedIds.isEmpty
              ? null
              : SelectionActionBar(
                  count: _selectedIds.length,
                  onMove: _moveSelected,
                  onDelete: _deleteSelected,
                  onClear: () => setState(_selectedIds.clear),
                  onSelectAll: _selectedIds.containsAll(visibleIds)
                      ? null
                      : () => setState(() => _selectedIds.addAll(visibleIds)),
                ),
          child: CustomScrollView(
            controller: controller,
            slivers: [
              SliverPadding(
                padding: gutter,
                sliver: SliverMainAxisGroup(
                  slivers: [
                    SliverToBoxAdapter(
                      child: LargeTitleHeader(title: t.tunnels.title),
                    ),
                    if (tunnels.isEmpty && temporary.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: _empty(t),
                      )
                    else ...[
                      const SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          AppTheme.space16,
                          AppTheme.space16,
                          AppTheme.space16,
                          AppTheme.space12,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: GlobalSearchLauncher(
                            heroTag: 'globalSearch-tunnels',
                          ),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: GroupFilterChips(
                          groups: populated,
                          selected: _selectedGroup,
                          onChanged: (group) =>
                              setState(() => _selectedGroup = group),
                        ),
                      ),
                      if (temporary.isNotEmpty && _selectedGroup.isEmpty)
                        ..._temporarySection(t, temporary, machines),
                      for (final (i, group) in shown.indexed)
                        ..._section(
                          t,
                          group,
                          byGroup[group.name]!,
                          machines,
                          first: i == 0 && temporary.isEmpty,
                        ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _empty(Translations t) => EmptyStatePanel(
    icon: PhosphorIconsRegular.arrowsLeftRight,
    title: t.tunnels.emptyTitle,
    subtitle: t.tunnels.emptySubtitle,
    action: Tooltip(
      message: t.tunnels.newTitle,
      child: FilledButton.icon(
        onPressed: () => showTunnelFormScreen(context),
        icon: const Icon(PhosphorIconsRegular.plus, size: AppTheme.icon18),
        label: Text(t.tunnels.newTitle),
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(0, 46),
          padding: const EdgeInsets.symmetric(horizontal: AppTheme.space16),
        ),
      ),
    ),
  );

  /// The tunnels that go with their sessions. They cannot be picked: there is
  /// no group to move them to.
  List<Widget> _temporarySection(
    Translations t,
    List<Tunnel> tunnels,
    Map<String, SshProfile> machines,
  ) {
    final sessions = ref.read(sshSessionManagerProvider).tabs;
    return [
      SliverToBoxAdapter(
        child: ListSectionHeader(
          title: t.tunnels.temporary,
          count: tunnels.length,
          padding: const EdgeInsets.fromLTRB(
            AppTheme.space16,
            AppTheme.space4,
            AppTheme.space16,
            AppTheme.space4,
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.space16,
          AppTheme.space4,
          AppTheme.space16,
          AppTheme.space12,
        ),
        sliver: SliverList.separated(
          itemCount: tunnels.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppTheme.space10),
          itemBuilder: (context, index) {
            final tunnel = tunnels[index];
            final machine =
                machines[tunnel.profileId] ??
                sessions
                    .where((session) => session.profile.id == tunnel.profileId)
                    .firstOrNull
                    ?.profile;
            return TunnelCard(
              key: ValueKey('tunnel:${tunnel.id}'),
              tunnel: tunnel,
              machine: machine,
              onTap: () => unawaited(
                showTunnelFormScreen(
                  context,
                  existing: tunnel,
                  machine: machine,
                ),
              ),
            );
          },
        ),
      ),
    ];
  }

  List<Widget> _section(
    Translations t,
    ProfileGroup group,
    List<Tunnel> tunnels,
    Map<String, SshProfile> machines, {
    required bool first,
  }) => [
    GroupSectionHeader.sliver(
      group: group,
      count: tunnels.length,
      onAdd: () => showTunnelFormScreen(context, initialGroup: group.name),
      addTooltip: t.tunnels.newTitle,
      padding: EdgeInsets.fromLTRB(
        AppTheme.space16,
        first ? AppTheme.space4 : AppTheme.space16,
        AppTheme.space16,
        AppTheme.space4,
      ),
    ),
    SliverPadding(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.space16,
        AppTheme.space4,
        AppTheme.space16,
        AppTheme.space12,
      ),
      sliver: SliverList.separated(
        itemCount: tunnels.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppTheme.space10),
        itemBuilder: (context, index) {
          final tunnel = tunnels[index];
          final machine = machines[tunnel.profileId];
          return ContextMenuRegion(
            entries: () => _menu(tunnel, machine),
            child: TunnelCard(
              key: ValueKey('tunnel:${tunnel.id}'),
              tunnel: tunnel,
              machine: machine,
              selected: _selectedIds.contains(tunnel.id),
              selectionMode: _selectedIds.isNotEmpty,
              onTap: () => _onTap(tunnel),
              onLongPress: () {
                HapticFeedback.lightImpact();
                _toggleSelection(tunnel.id);
              },
            ),
          );
        },
      ),
    ),
  ];
}
