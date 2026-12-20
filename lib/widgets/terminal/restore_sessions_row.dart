import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../providers/live_presence_provider.dart';
import '../../services/realtime/presence_state.dart';
import '../../theme/theme.dart';
import '../ui/app_card.dart';

/// How many sessions on the machine [profileId] a restart stopped, as its
/// agent last reported them - the ones marked "Restores when opened".
int restorableSessionCount(
  Map<String, ServerPresence> presence,
  String profileId,
) =>
    presence[profileId]?.sessions
        ?.where((session) => session.restorable)
        .length ??
    0;

/// Stitched under a machine whose restart stopped some of its sessions, to
/// start them all again there at once without opening or attaching any:
/// they come back in their own directories and wait on the server. Nothing
/// when no session is waiting to be restored.
class RestoreSessionsRow extends ConsumerWidget {
  const RestoreSessionsRow({
    super.key,
    required this.profileId,
    required this.busy,
    required this.onTap,
  });

  final String profileId;

  /// A restore is under way: a spinner instead of the icon, and no tap.
  final bool busy;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = restorableSessionCount(
      ref.watch(livePresenceProvider),
      profileId,
    );
    if (count == 0) return const SizedBox.shrink();
    final t = Translations.of(context);
    final colors = context.colors;
    return AppCard.segment(
      key: const ValueKey('restoreSessionsRow'),
      first: false,
      last: false,
      onTap: busy ? null : onTap,
      padding: const EdgeInsets.fromLTRB(
        AppTheme.space16,
        AppTheme.space10,
        AppTheme.space16,
        AppTheme.space10,
      ),
      child: Row(
        children: [
          SizedBox.square(
            dimension: AppTheme.icon16,
            child: busy
                ? CircularProgressIndicator(
                    strokeWidth: 1.8,
                    color: colors.primary,
                  )
                : Icon(
                    PhosphorIconsRegular.arrowCounterClockwise,
                    size: AppTheme.icon16,
                    color: colors.primary,
                  ),
          ),
          const SizedBox(width: AppTheme.space12),
          Text(
            t.session.restoreAll(count: count),
            style: colors.uiStyle.copyWith(
              fontSize: AppTheme.font13,
              fontWeight: FontWeight.w600,
              color: colors.primary,
            ),
          ),
        ],
      ),
    );
  }
}
