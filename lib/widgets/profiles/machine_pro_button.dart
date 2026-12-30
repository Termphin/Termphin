import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../models/pro_source.dart';
import '../../models/ssh_profile.dart';
import '../../providers/account_provider.dart';
import '../../providers/anonymize_provider.dart';
import '../../providers/profiles_provider.dart';
import '../../providers/relay_keys_provider.dart';
import '../../providers/ssh_session_manager_provider.dart';
import '../../screens/pro/pro_paywall_screen.dart';
import '../../services/app/identity_anonymizer.dart';
import '../../services/pro/pro_service.dart';
import '../../services/push/machine_switches.dart';
import '../../services/push/push_service.dart';
import '../../services/realtime/live_presence.dart';
import '../../services/settings/pro_settings.dart';
import '../../theme/theme.dart';
import '../ui/app_badge.dart';
import '../ui/app_dropdown.dart';
import '../ui/app_notifications.dart';
import '../ui/pulsing_dot.dart';

/// Flips one of a machine's switches the way the user asked from its card,
/// then says how it went: set up now, or on the next connect when the quick
/// one did not reach the machine. Shared by the card's bell and the lists in
/// Termphin Pro.
///
/// Notifications also go into the machine's own setting from before the
/// bell (`serverNotifications`), which syncs: a device still on an earlier
/// version decides by it whether the server stays quiet, so it does not
/// switch them back on.
Future<void> switchMachine(
  BuildContext context,
  WidgetRef ref,
  SshProfile profile,
  MachineSwitchChange change,
) async {
  final p = Translations.of(context).serversPanel;
  final name = ref.read(anonymizeProvider)
      ? IdentityAnonymizer.name(profile.id)
      : relayLabelFor(profile);
  final notify = change.notify;
  if (notify != null && !profile.isLocal) {
    await ref
        .read(profilesProvider.notifier)
        .setServerNotifications(profile.id, notify);
  }
  final done = await PushService.instance.setMachine(
    profile,
    change,
    manager: ref.read(sshSessionManagerProvider),
  );
  if (!context.mounted) return;
  if (done &&
      PushService.instance.machinesWithoutCurl.value.contains(
        relayProfileIdFor(profile),
      )) {
    AppNotifications.error(context, p.noCurl(name: name));
  } else if (done) {
    AppNotifications.success(context, p.setUp(name: name));
  } else {
    AppNotifications.info(context, p.notReached(name: name));
  }
}

/// The bell beside a machine's menu: what Termphin Pro does for it -
/// notifications, live status - as checkboxes in a menu of its own. Ticking
/// keeps the menu open, so both can be chosen at once; Apply sets up what
/// changed together, over one quick connection, or on its next connect when
/// that one does not get through. Lit while either is on. Nothing without
/// Pro or signed out.
/// A row of the bell's menu: one of the two checkboxes, or Apply.
enum MachineMenuRow { notifications, live, apply }

/// The rows of the bell's menu without Pro.
enum _OfferRow { notifications, live, hide }

class MachineProButton extends ConsumerStatefulWidget {
  const MachineProButton({
    super.key,
    required this.profile,
    @visibleForTesting this.pro,
  });

  final SshProfile profile;

  /// Stands in for [ProService.active] in tests.
  final ValueListenable<bool>? pro;

  @override
  ConsumerState<MachineProButton> createState() => _MachineProButtonState();
}

class _MachineProButtonState extends ConsumerState<MachineProButton> {
  bool _busy = false;

  /// Whether the account's keys may still be on their way. A list that never
  /// comes, offline, leaves the bell as if nothing were on, not waiting.
  bool _patient = true;
  Timer? _patience;

  /// What the open menu has ticked; set to what the machine does each time
  /// it opens.
  final _wanted = ValueNotifier<MachineSwitches>(MachineSwitches.off);

  @override
  void initState() {
    super.initState();
    _patience = Timer(LivePresence.patience, () {
      if (mounted) setState(() => _patient = false);
    });
  }

  @override
  void dispose() {
    _patience?.cancel();
    _wanted.dispose();
    super.dispose();
  }

  void _picked(MachineMenuRow row, MachineSwitches current) {
    final wanted = _wanted.value;
    switch (row) {
      case MachineMenuRow.notifications:
        _wanted.value = wanted.copyWith(notify: !wanted.notify);
      case MachineMenuRow.live:
        _wanted.value = wanted.copyWith(live: !wanted.live);
      case MachineMenuRow.apply:
        final change = changeTo(current, wanted);
        if (change != null) unawaited(_apply(change));
    }
  }

  Future<void> _apply(MachineSwitchChange change) async {
    setState(() => _busy = true);
    try {
      await switchMachine(context, ref, widget.profile, change);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(accountProvider) == null) return _offer();
    final loaded = ref.watch(relayKeysProvider);
    final keys = loaded.asData?.value ?? const [];
    final checking = _patient && !loaded.hasValue && !loaded.hasError;
    return ValueListenableBuilder<bool>(
      valueListenable: widget.pro ?? ProService.instance.active,
      builder: (context, pro, _) {
        if (!pro) {
          return ValueListenableBuilder<bool>(
            valueListenable: ProService.instance.settled,
            builder: (context, settled, _) =>
                settled ? _offer() : const SizedBox.shrink(),
          );
        }
        return ValueListenableBuilder<Map<String, MachineSwitchChange>>(
          valueListenable: PushService.instance.pendingMachines,
          builder: (context, pending, _) {
            final current = machineSwitchesFor(
              relayProfileIdFor(widget.profile),
              pending: pending,
              keys: keys,
              legacyNotify: widget.profile.serverNotifications,
            );
            return checking && !current.any
                ? _checkingBell(context)
                : ValueListenableBuilder<Set<String>>(
                    valueListenable: PushService.instance.machinesWithoutCurl,
                    builder: (context, without, _) => _button(
                      context,
                      current,
                      noCurl:
                          current.any &&
                          without.contains(relayProfileIdFor(widget.profile)),
                    ),
                  );
          },
        );
      },
    );
  }

  Widget _check(
    IconData icon,
    String label,
    bool Function(MachineSwitches) on,
  ) => ValueListenableBuilder<MachineSwitches>(
    valueListenable: _wanted,
    builder: (context, wanted, _) => AppDropdownItem(
      icon: icon,
      label: label,
      trailing: Icon(
        on(wanted)
            ? PhosphorIconsRegular.checkSquare
            : PhosphorIconsRegular.square,
        key: ValueKey('machineCheck-$label-${on(wanted)}'),
        size: AppTheme.icon22,
        color: on(wanted)
            ? context.colors.primary
            : context.colors.textTertiary,
      ),
    ),
  );

  Widget _applyRow(MachineSwitches current) =>
      ValueListenableBuilder<MachineSwitches>(
        valueListenable: _wanted,
        builder: (context, wanted, _) {
          final colors = context.colors;
          final ready = wanted != current;
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: AppTheme.space6),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: ready ? colors.primary : colors.surfaceOffset,
                borderRadius: BorderRadius.circular(AppTheme.radiusSm),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppTheme.space10),
                child: Center(
                  child: Text(
                    Translations.of(context).common.apply,
                    style: TextStyle(
                      fontSize: AppTheme.font14,
                      fontWeight: FontWeight.w600,
                      color: ready ? colors.onPrimary : colors.textTertiary,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );

  /// The bell before it is known what the machine does: it breathes, and
  /// has no menu that would show everything off.
  Widget _checkingBell(BuildContext context) => SizedBox.square(
    key: ValueKey('machineProChecking-${widget.profile.id}'),
    dimension: AppTheme.space40,
    child: Center(
      child: Pulsing(
        child: Icon(
          PhosphorIconsRegular.bellSimple,
          size: AppTheme.icon18,
          color: context.colors.textTertiary,
        ),
      ),
    ),
  );

  /// The bell without Pro: the same menu, whose rows say they are part of
  /// Pro and open the paywall. Nothing says so before it is tapped, and its
  /// last row takes the bell off every machine.
  Widget _offer() => ValueListenableBuilder<bool>(
    valueListenable: showProBellSetting,
    builder: (context, shown, _) =>
        shown ? _offerButton(context) : const SizedBox.shrink(),
  );

  Widget _offerButton(BuildContext context) {
    final t = Translations.of(context);
    Widget row(IconData icon, String label) => AppDropdownItem(
      icon: icon,
      label: label,
      trailing: AppBadge(t.account.pro.badge, tone: BadgeTone.pro),
    );
    return AppActionDropdown<_OfferRow>(
      key: ValueKey('machineOffer-${widget.profile.id}'),
      tooltip: t.serversPanel.buttonTooltip,
      icon: PhosphorIconsRegular.bellSimple,
      iconSize: AppTheme.icon18,
      iconColor: context.colors.textTertiary,
      buttonSize: AppTheme.space40,
      width: 240,
      items: [
        DropdownItem(
          value: _OfferRow.notifications,
          intrinsicHeight: true,
          child: row(
            PhosphorIconsRegular.bellRinging,
            t.serversPanel.notifications,
          ),
        ),
        DropdownItem(
          value: _OfferRow.live,
          intrinsicHeight: true,
          child: row(PhosphorIconsRegular.pulse, t.serversPanel.live),
        ),
        DropdownItem(
          value: _OfferRow.hide,
          intrinsicHeight: true,
          child: AppDropdownItem(
            icon: PhosphorIconsRegular.eyeSlash,
            label: t.serversPanel.hideBell,
          ),
        ),
      ],
      onSelected: (row) => unawaited(switch (row) {
        _OfferRow.notifications || _OfferRow.live => ProPaywallScreen.show(
          context,
          source: ProSource.machineBell,
        ),
        _OfferRow.hide => showProBellSetting.set(false),
      }),
    );
  }

  /// Why nothing arrives from this machine, under what is switched on.
  Widget _noCurlRow(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppTheme.space6),
    child: Text(
      Translations.of(context).serversPanel.noCurlHint,
      style: TextStyle(fontSize: AppTheme.font13, color: context.colors.error),
    ),
  );

  /// [noCurl]: the server has nothing to send with; see
  /// [PushService.machinesWithoutCurl].
  Widget _button(
    BuildContext context,
    MachineSwitches current, {
    bool noCurl = false,
  }) {
    final p = Translations.of(context).serversPanel;
    final colors = context.colors;
    if (_busy) {
      return const SizedBox(
        width: AppTheme.space40,
        height: AppTheme.space40,
        child: Center(
          child: SizedBox.square(
            dimension: AppTheme.icon16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    return AppActionDropdown<MachineMenuRow>(
      key: ValueKey('machinePro-${widget.profile.id}'),
      tooltip: p.buttonTooltip,
      icon: current.any
          ? PhosphorIconsFill.bellSimple
          : PhosphorIconsRegular.bellSimple,
      iconSize: AppTheme.icon18,
      iconColor: current.any ? colors.primary : colors.textTertiary,
      buttonSize: AppTheme.space40,
      width: 240,
      onMenuStateChange: (open) {
        if (open) _wanted.value = current;
      },
      items: [
        DropdownItem(
          value: MachineMenuRow.notifications,
          intrinsicHeight: true,
          closeOnTap: false,
          child: _check(
            PhosphorIconsRegular.bellRinging,
            p.notifications,
            (wanted) => wanted.notify,
          ),
        ),
        DropdownItem(
          value: MachineMenuRow.live,
          intrinsicHeight: true,
          closeOnTap: false,
          child: _check(
            PhosphorIconsRegular.pulse,
            p.live,
            (wanted) => wanted.live,
          ),
        ),
        if (noCurl)
          DropdownItem(
            intrinsicHeight: true,
            enabled: false,
            child: _noCurlRow(context),
          ),
        DropdownItem(
          value: MachineMenuRow.apply,
          intrinsicHeight: true,
          child: _applyRow(current),
        ),
      ],
      onSelected: (row) => _picked(row, current),
    );
  }
}
