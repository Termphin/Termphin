import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/strings.g.dart';
import '../../models/session_tab.dart';
import '../../models/ssh_profile.dart';
import '../../providers/anonymize_provider.dart';
import '../../providers/ssh_connection_provider.dart';
import '../../providers/ssh_session_manager_provider.dart';
import '../../services/app/identity_anonymizer.dart';
import '../../theme/theme.dart';
import '../ui/app_card.dart';
import '../ui/app_choice_row.dart';
import '../ui/app_divider.dart';
import 'session_tab_pill.dart';

/// Every open tab as a row, for switching between more of them than a
/// phone's strip can show: the session's name, the machine under it, and the
/// avatar ringed in its connection status as in the strip.
///
/// Opens scrolled to the tab on screen, [activeId]. [menuFor] draws a row's
/// ⋮ button.
class SessionSwitchList extends StatefulWidget {
  const SessionSwitchList({
    super.key,
    required this.sessions,
    required this.activeId,
    required this.onPicked,
    required this.menuFor,
  });

  final List<(String, SshProfile)> sessions;
  final String? activeId;
  final ValueChanged<String> onPicked;
  final Widget Function((String, SshProfile) session) menuFor;

  @override
  State<SessionSwitchList> createState() => _SessionSwitchListState();
}

class _SessionSwitchListState extends State<SessionSwitchList> {
  final _active = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _active.currentContext;
      if (row != null) Scrollable.ensureVisible(row, alignment: 0.5);
    });
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(
      AppTheme.space16,
      AppTheme.space12,
      AppTheme.space16,
      AppTheme.space16,
    ),
    child: AppCard.fields(
      elevated: true,
      children: [
        for (final (i, session) in widget.sessions.indexed) ...[
          if (i > 0) const AppDivider(),
          _SessionRow(
            key: session.$1 == widget.activeId ? _active : null,
            session: session,
            active: session.$1 == widget.activeId,
            onTap: () => widget.onPicked(session.$1),
            menu: widget.menuFor(session),
          ),
        ],
      ],
    ),
  );
}

/// The status in words, for a session whose ring is not green; a connected
/// one needs none.
String? _statusText(Translations t, ConnectionStatus status) =>
    switch (status) {
      ConnectionStatus.connected => null,
      ConnectionStatus.connecting ||
      ConnectionStatus.reconnecting => t.connection.connecting,
      ConnectionStatus.disconnected ||
      ConnectionStatus.error => t.connection.disconnected,
    };

class _SessionRow extends ConsumerWidget {
  const _SessionRow({
    super.key,
    required this.session,
    required this.active,
    required this.onTap,
    required this.menu,
  });

  final (String, SshProfile) session;
  final bool active;
  final VoidCallback onTap;
  final Widget menu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (id, profile) = session;
    final manager = ref.watch(sshSessionManagerProvider);
    final state = ref.watch(sshConnectionProvider(session));
    final machine = ref.watch(anonymizeProvider)
        ? IdentityAnonymizer.name(profile.id)
        : profile.name;
    return ListenableBuilder(
      listenable: manager,
      builder: (context, _) {
        final name = state.multiplexer.isPersistent
            ? manager.muxNameFor(id)
            : null;
        final status = _statusText(Translations.of(context), state.status);
        return AppChoiceRow(
          key: ValueKey('sessionSwitch-$id'),
          leading: SessionStatusAvatar(
            profile: profile,
            statusColor: sessionStatusColor(context, state.status),
            unread: manager.hasUnreadNotice(id),
            ground: context.colors.surfaceElevated,
          ),
          label: name == null ? machine : SessionTab.displayName(name),
          hint: switch ([if (name != null) machine, ?status]) {
            [] => null,
            final parts => parts.join(' - '),
          },
          selected: active ? true : null,
          onTap: onTap,
          menu: menu,
        );
      },
    );
  }
}
