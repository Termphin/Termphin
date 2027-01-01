import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../models/ssh_profile.dart';
import '../../models/tunnel.dart';
import '../../providers/anonymize_provider.dart';
import '../../providers/tunnels_provider.dart';
import '../../screens/tunnels/tunnel_page_screen.dart';
import '../../services/app/identity_anonymizer.dart';
import '../../services/ssh/tunnel_manager.dart';
import '../../theme/theme.dart';
import '../profiles/profile_avatar.dart';
import '../ui/app_card.dart';
import '../ui/app_notifications.dart';
import '../ui/selection_action_bar.dart';

/// Where [tunnel] leads, port first: `:3000 → localhost:3000`, with
/// `server` before a port that is opened over there.
String tunnelRoute(Translations t, Tunnel tunnel, {required bool anonymize}) {
  final target = hideTunnelHost(tunnel.target, tunnel, anonymize: anonymize);
  return tunnel.isLocal
      ? ':${tunnel.localPort} → $target'
      : t.tunnels.serverRoute(port: tunnel.remotePort, target: target);
}

/// What to call [tunnel]: its name, or its route when it was given none.
String tunnelTitle(Translations t, Tunnel tunnel, {required bool anonymize}) =>
    tunnel.name ?? tunnelRoute(t, tunnel, anonymize: anonymize);

/// [text] without the address [tunnel] leads to, while names are hidden.
/// This very device or server gives nobody away.
String hideTunnelHost(String text, Tunnel tunnel, {required bool anonymize}) {
  final host = tunnel.isLocal ? tunnel.remoteHost : tunnel.localHost;
  if (!anonymize || const {'localhost', '127.0.0.1', '::1'}.contains(host)) {
    return text;
  }
  return text.replaceAll(host, IdentityAnonymizer.host(tunnel.id));
}

/// One tunnel with its switch. What there is to do once it is on, or what
/// went wrong, is a row stitched underneath, the way a machine's sessions
/// are. One that is there for its session only says so there too, and can be
/// saved.
///
/// Among the tunnels of one [machine] only, [showMachine] is off: its
/// picture and name would repeat on every row.
class TunnelCard extends ConsumerWidget {
  const TunnelCard({
    super.key,
    required this.tunnel,
    required this.machine,
    required this.onTap,
    this.onLongPress,
    this.showMachine = true,
    this.selected = false,
    this.selectionMode = false,
  });

  final Tunnel tunnel;

  /// Null once it was deleted, on another device of the account.
  final SshProfile? machine;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool showMachine;
  final bool selected;
  final bool selectionMode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Translations.of(context);
    final colors = context.colors;
    final anonymize = ref.watch(anonymizeProvider);
    final report = ref.watch(tunnelReportProvider(tunnel.id));
    final machine = this.machine;
    final title = tunnelTitle(t, tunnel, anonymize: anonymize);
    final temporary = ref.watch(
      sessionTunnelsProvider.select(
        (tunnels) => tunnels.any((other) => other.id == tunnel.id),
      ),
    );
    final action = selectionMode
        ? null
        : _action(
            context,
            ref,
            t,
            report,
            anonymize: anonymize,
            last: !temporary,
          );
    final (line, lineColor) = switch (report.status) {
      TunnelStatus.starting => (t.tunnels.starting, colors.textSecondary),
      TunnelStatus.waiting => (t.tunnels.reconnecting, colors.warning),
      _ => (
        tunnel.name == null
            ? null
            : tunnelRoute(t, tunnel, anonymize: anonymize),
        colors.textTertiary,
      ),
    };

    final card = AppCard.segment(
      first: true,
      last: action == null && !temporary,
      selected: selected,
      onTap: onTap,
      onLongPress: onLongPress,
      padding: const EdgeInsets.fromLTRB(
        AppTheme.space14,
        AppTheme.space14,
        AppTheme.space12,
        AppTheme.space14,
      ),
      child: Row(
        children: [
          if (selectionMode) ...[
            SelectionCheck(selected: selected, size: 22),
            const SizedBox(width: AppTheme.space12),
          ],
          if (showMachine) ...[
            ProfileAvatar(
              iconName: machine?.iconName,
              colorHex: machine?.colorHex,
              online: report.status == TunnelStatus.active,
              size: 42,
            ),
            const SizedBox(width: AppTheme.space14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: colors.itemTitle,
                ),
                if (showMachine && machine != null) ...[
                  const SizedBox(height: AppTheme.space4),
                  Text(
                    anonymize
                        ? IdentityAnonymizer.name(machine.id)
                        : machine.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: colors.uiStyle,
                  ),
                ],
                if (line != null) ...[
                  const SizedBox(height: AppTheme.space2),
                  Text(
                    line,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: colors.monoSmall.copyWith(color: lineColor),
                  ),
                ],
              ],
            ),
          ),
          if (!selectionMode) ...[
            const SizedBox(width: AppTheme.space8),
            Semantics(
              label: title,
              child: Switch(
                value: report.isOn,
                onChanged: machine == null
                    ? null
                    : (on) => _toggle(ref, machine, on: on),
              ),
            ),
          ],
        ],
      ),
    );
    if (action == null && !temporary) return card;
    final canKeep = temporary && !(machine?.isQuick ?? true);
    return Column(
      children: [
        card,
        ?action,
        if (temporary)
          _ActionRow(
            icon: PhosphorIconsRegular.timer,
            text: t.tunnels.untilClosed,
            action: canKeep ? t.common.save : null,
            onTap: canKeep ? () => unawaited(_keep(context, ref, title)) : null,
          ),
      ],
    );
  }

  Future<void> _keep(BuildContext context, WidgetRef ref, String title) async {
    await ref.read(tunnelsProvider.notifier).keep(tunnel);
    if (!context.mounted) return;
    AppNotifications.success(
      context,
      Translations.of(context).tunnels.kept(name: title),
    );
  }

  void _toggle(WidgetRef ref, SshProfile machine, {required bool on}) {
    final tunnels = ref.read(tunnelsProvider.notifier);
    if (on) {
      unawaited(tunnels.turnOn(tunnel, machine));
    } else {
      tunnels.turnOff(tunnel.id);
    }
  }

  Widget? _action(
    BuildContext context,
    WidgetRef ref,
    Translations t,
    TunnelReport report, {
    required bool anonymize,
    required bool last,
  }) {
    final machine = this.machine;
    if (machine == null) {
      return _ActionRow(
        text: t.tunnels.machineGone,
        problem: true,
        last: last,
        action: t.tunnels.chooseMachine,
        onTap: onTap,
      );
    }
    final url = tunnel.pageUrl;
    final active = report.status == TunnelStatus.active;
    final problem = report.problem;
    void open() => unawaited(openTunnelPage(context, tunnel, machine));
    if (problem != null) {
      final text = hideTunnelHost(problem, tunnel, anonymize: anonymize);
      if (active) {
        return _ActionRow(
          text: text,
          problem: true,
          last: last,
          action: url == null ? null : t.tunnels.open,
          onTap: url == null ? null : open,
        );
      }
      return _ActionRow(
        text: text,
        problem: true,
        last: last,
        action: report.needsSignIn ? t.tunnels.signIn : t.tunnels.tryAgain,
        onTap: () => _toggle(ref, machine, on: true),
      );
    }
    if (!active || url == null) return null;
    return _ActionRow(
      text: 'localhost:${tunnel.localPort}',
      last: last,
      action: t.tunnels.open,
      onTap: open,
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.text,
    required this.action,
    required this.onTap,
    this.problem = false,
    this.last = true,
    this.icon,
  });

  final String text;
  final String? action;
  final VoidCallback? onTap;
  final bool problem;
  final bool last;

  /// Instead of a web page's.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return AppCard.segment(
      first: false,
      last: last,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.space14,
        vertical: AppTheme.space12,
      ),
      child: Row(
        children: [
          Icon(
            problem
                ? PhosphorIconsRegular.warningCircle
                : icon ?? PhosphorIconsRegular.browser,
            size: AppTheme.icon18,
            color: problem ? colors.warning : colors.textSecondary,
          ),
          const SizedBox(width: AppTheme.space12),
          Expanded(
            child: Text(
              text,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: colors.uiStyle.copyWith(color: colors.textPrimary),
            ),
          ),
          if (action case final action?) ...[
            const SizedBox(width: AppTheme.space12),
            Text(
              action,
              style: colors.uiStyle.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
