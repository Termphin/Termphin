import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../models/ssh_profile.dart';
import '../../providers/tunnels_provider.dart';
import '../../screens/tunnels/tunnel_form_screen.dart';
import '../../theme/theme.dart';
import '../tunnels/tunnel_card.dart';
import '../ui/add_row_card.dart';
import '../ui/empty_state.dart';
import '../ui/sheet_title.dart';

/// The tunnels of the machine a session is on: the same ones the tunnels tab
/// lists, with a new one filed there too.
///
/// Scrolls rather than sizing to content: a machine can have more tunnels
/// than fit a sheet, and a `Column` that just grows overflows off-screen.
class TunnelsPanel extends ConsumerWidget {
  const TunnelsPanel({super.key, required this.machine});

  final SshProfile machine;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Translations.of(context);
    final tunnels = [
      for (final tunnel in [
        ...ref.watch(tunnelsProvider),
        ...ref.watch(quickTunnelsProvider),
      ])
        if (tunnel.profileId == machine.id) tunnel,
    ];
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.space20,
          0,
          AppTheme.space20,
          AppTheme.space20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SheetTitle.bare(t.tunnels.title),
            if (tunnels.isEmpty)
              EmptyStateHint(
                icon: PhosphorIconsRegular.arrowsLeftRight,
                text: t.tunnels.machineEmpty,
                padding: const EdgeInsets.only(bottom: AppTheme.space16),
              ),
            for (final tunnel in tunnels)
              Padding(
                padding: const EdgeInsets.only(bottom: AppTheme.space10),
                child: TunnelCard(
                  tunnel: tunnel,
                  machine: machine,
                  showMachine: false,
                  onTap: () => unawaited(
                    showTunnelFormScreen(
                      context,
                      existing: tunnel,
                      machine: machine,
                    ),
                  ),
                ),
              ),
            if (tunnels.isNotEmpty) const SizedBox(height: AppTheme.space6),
            AddRowCard(
              label: t.tunnels.add,
              onTap: () => unawaited(_add(context, ref)),
            ),
          ],
        ),
      ),
    );
  }

  /// A tunnel added in a session is wanted now, so it goes on at once.
  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final tunnels = ref.read(tunnelsProvider.notifier);
    final added = await showTunnelFormScreen(context, machine: machine);
    if (added == null || added.profileId != machine.id) return;
    await tunnels.turnOn(added, machine);
  }
}
