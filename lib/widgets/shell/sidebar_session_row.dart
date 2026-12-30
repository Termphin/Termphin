import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/active_session.dart';
import '../../models/session_tab.dart';
import '../../providers/anonymize_provider.dart';
import '../../providers/ssh_session_manager_provider.dart';
import '../../services/app/identity_anonymizer.dart';
import '../../theme/theme.dart';
import '../terminal/session_tab_pill.dart';

/// An open session in the desktop sidebar: the same pill the terminal's strip
/// draws, so a session looks alike whether or not it is on screen. A click
/// brings the terminal back on it.
///
/// Its status is read off the session rather than its connection provider:
/// that is keyed by the profile object too, and watching it from here could
/// stand up a second notifier for a session the strip already owns.
class SidebarSessionRow extends ConsumerWidget {
  const SidebarSessionRow({
    super.key,
    required this.session,
    required this.collapsed,
    required this.onTap,
  });

  final ActiveSessionView session;
  final bool collapsed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final anonymize = ref.watch(anonymizeProvider);
    final profile = session.profile;
    final name = anonymize ? IdentityAnonymizer.name(profile.id) : profile.name;
    final manager = ref.read(sshSessionManagerProvider);
    final sessionName = session.multiplexer.isPersistent
        ? manager.muxNameFor(session.id)
        : null;
    final status = session.connecting
        ? context.colors.warning
        : session.dropped
        ? Theme.of(context).dividerColor
        : context.colors.success;
    final pill = SessionTabPill(
      key: ValueKey('sidebarSession-${session.id}'),
      sessionId: session.id,
      profile: profile,
      statusColor: status,
      sessionName: sessionName,
      displayName: name,
      collapsed: collapsed,
      unread: manager.hasUnreadNotice(session.id),
      onTap: onTap,
    );
    if (!collapsed) return pill;
    return Tooltip(
      message: sessionName != null
          ? '${SessionTab.displayName(sessionName)} - $name'
          : name,
      child: pill,
    );
  }
}
