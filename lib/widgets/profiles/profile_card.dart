import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../models/ssh_profile.dart';
import '../../providers/anonymize_provider.dart';
import '../../providers/groups_provider.dart';
import '../../providers/live_presence_provider.dart';
import '../../providers/sync_provider.dart';
import '../../services/app/identity_anonymizer.dart';
import '../../theme/theme.dart';
import '../ui/app_card.dart';
import '../ui/app_dropdown.dart';
import '../ui/selection_action_bar.dart';
import 'machine_pro_button.dart';
import 'profile_avatar.dart';

enum _ProfileCardAction { edit, withoutAgent, loadSessions, delete, hide }

/// A profile row with name, address and session status, plus an edit/load/
/// delete menu unless the row is in selection mode.
///
/// Its border skips the top edge shared with the session rows stitched
/// below it, unless selected, when it closes its own outline. The loading
/// spinner moves here because the menu the load was started from is already
/// closed, and its cancel action guards against a machine that never
/// answers. In selection mode the menu is replaced by blank space so a tap
/// only toggles the row.
class ProfileCard extends ConsumerWidget {
  const ProfileCard({
    super.key,
    required this.profile,
    required this.onTap,
    this.onEdit,
    this.onConnectWithoutAgent,
    this.onLoadSessions,
    this.onDelete,
    this.onHide,
    this.onCancelLoadSessions,
    this.isLoadingSessions = false,
    this.sessionsCheckedLabel,
    this.isActive = false,
    this.attachedBelow = false,
    this.onLongPress,
    this.selected = false,
    this.selectionMode = false,
  });

  final SshProfile profile;
  final VoidCallback onTap;
  final VoidCallback? onEdit;

  /// Opens a plain shell on the machine, without the agent, once; null
  /// hides the item - for a machine that never uses the agent anyway.
  final VoidCallback? onConnectWithoutAgent;
  final VoidCallback? onLoadSessions;
  final VoidCallback? onDelete;
  final VoidCallback? onHide;

  /// Stops this machine's load. Null while nothing is in flight.
  final VoidCallback? onCancelLoadSessions;
  final bool isLoadingSessions;

  /// When the server session list below was last refreshed, e.g. "Checked
  /// 3m ago" - null until the user has loaded sessions at least once, so a
  /// list that was never checked doesn't claim to be current.
  final String? sessionsCheckedLabel;
  final bool isActive;

  /// Session rows are stitched underneath, so the card keeps its bottom edge
  /// square and the two read as one block.
  final bool attachedBelow;
  final VoidCallback? onLongPress;
  final bool selected;

  /// Some row on the screen is selected, so this one only toggles.
  final bool selectionMode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final anonymize = ref.watch(anonymizeProvider);
    final groupColor = ref
        .watch(profileGroupsProvider)
        .where((group) => group.name == profile.group)
        .firstOrNull
        ?.colorHex;
    final displayName = anonymize
        ? IdentityAnonymizer.name(profile.id)
        : profile.name;
    final displayUsername = anonymize
        ? IdentityAnonymizer.username(profile.id)
        : profile.username;
    final displayHost = anonymize
        ? IdentityAnonymizer.host(profile.id)
        : profile.host;
    final t = Translations.of(context);
    final presence = ref.watch(livePresenceProvider)[profile.id];
    final online = presence?.online ?? false;
    final checking =
        !online && ref.watch(awaitedPresenceProvider).contains(profile.id);
    final awaitingKey =
        online && presence!.sessions == null && ref.watch(syncRunningProvider);
    final loading = isLoadingSessions || awaitingKey;

    return AppCard.segment(
      first: true,
      last: !attachedBelow,
      selected: selected,
      onTap: onTap,
      onLongPress: onLongPress,
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.space14,
        vertical: AppTheme.space14,
      ),
      child: Row(
        children: [
          SelectionCheck(
            selected: selected,
            size: 42,
            child: ProfileAvatar(
              iconName: profile.iconName,
              colorHex: profile.colorHex ?? groupColor,
              isActive: isActive,
              online: online,
              onlineLabel: t.session.serverOnline,
              checking: checking,
              checkingLabel: t.session.checkingStatus,
              size: 42,
            ),
          ),
          const SizedBox(width: AppTheme.space14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.colors.itemTitle,
                ),
                const SizedBox(height: AppTheme.space4),
                Text(
                  profile.isLocal || profile.port == 22
                      ? '$displayUsername@$displayHost'
                      : '$displayUsername@$displayHost:${profile.port}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.colors.uiStyle,
                ),
                if (loading) ...[
                  const SizedBox(height: AppTheme.space4),
                  Row(
                    children: [
                      SizedBox.square(
                        dimension: AppTheme.icon10,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.6,
                          color: context.colors.textTertiary,
                        ),
                      ),
                      const SizedBox(width: AppTheme.space6),
                      Flexible(
                        child: Text(
                          t.session.loadingServerSessions,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.colors.uiSmall.copyWith(
                            color: context.colors.textTertiary,
                          ),
                        ),
                      ),
                      if (isLoadingSessions &&
                          onCancelLoadSessions != null) ...[
                        const SizedBox(width: AppTheme.space6),
                        InkResponse(
                          key: const ValueKey('cancelLoadSessions'),
                          onTap: onCancelLoadSessions,
                          radius: 14,
                          child: Padding(
                            padding: const EdgeInsets.all(AppTheme.space2),
                            child: Text(
                              t.session.stopLoading,
                              style: context.colors.uiSmall.copyWith(
                                color: context.colors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ] else if (sessionsCheckedLabel != null) ...[
                  const SizedBox(height: AppTheme.space4),
                  Text(
                    sessionsCheckedLabel!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.colors.uiSmall.copyWith(
                      color: context.colors.textTertiary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppTheme.space8),
          if (!selectionMode) MachineProButton(profile: profile),
          if (selectionMode)
            const SizedBox(width: AppTheme.space40)
          else
            AppActionDropdown<_ProfileCardAction>(
              tooltip: t.profiles.moreActions,
              iconSize: AppTheme.icon20,
              iconColor: context.colors.textTertiary,
              buttonSize: 40,
              width: 220,
              items: profile.isLocal
                  ? [
                      if (onHide != null)
                        DropdownItem(
                          value: _ProfileCardAction.hide,
                          intrinsicHeight: true,
                          child: AppDropdownItem(
                            icon: PhosphorIconsRegular.eyeSlash,
                            label: t.profiles.hideThisComputer,
                          ),
                        ),
                    ]
                  : [
                      if (onEdit != null)
                        DropdownItem(
                          value: _ProfileCardAction.edit,
                          intrinsicHeight: true,
                          child: AppDropdownItem(
                            icon: PhosphorIconsRegular.pencilSimple,
                            label: t.common.edit,
                          ),
                        ),
                      if (onConnectWithoutAgent != null)
                        DropdownItem(
                          value: _ProfileCardAction.withoutAgent,
                          intrinsicHeight: true,
                          child: AppDropdownItem(
                            icon: PhosphorIconsRegular.lightning,
                            label: t.profiles.connectWithoutAgent,
                          ),
                        ),
                      if (onLoadSessions != null)
                        DropdownItem(
                          value: _ProfileCardAction.loadSessions,
                          intrinsicHeight: true,
                          enabled: !isLoadingSessions,
                          child: isLoadingSessions
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const SizedBox.square(
                                      dimension: AppTheme.icon16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                    const SizedBox(width: AppTheme.space10),
                                    Text(t.session.loadSessions),
                                  ],
                                )
                              : AppDropdownItem(
                                  icon: PhosphorIconsRegular.cloudArrowDown,
                                  label: t.session.loadSessions,
                                ),
                        ),
                      if (onDelete != null)
                        DropdownItem(
                          value: _ProfileCardAction.delete,
                          intrinsicHeight: true,
                          child: AppDropdownItem(
                            icon: PhosphorIconsRegular.trash,
                            label: t.common.delete,
                            color: context.colors.error,
                          ),
                        ),
                    ],
              onSelected: (action) {
                switch (action) {
                  case _ProfileCardAction.edit:
                    onEdit?.call();
                  case _ProfileCardAction.withoutAgent:
                    onConnectWithoutAgent?.call();
                  case _ProfileCardAction.loadSessions:
                    onLoadSessions?.call();
                  case _ProfileCardAction.delete:
                    onDelete?.call();
                  case _ProfileCardAction.hide:
                    onHide?.call();
                }
              },
            ),
        ],
      ),
    );
  }
}
