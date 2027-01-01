import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../models/port_forwarding_rule.dart';
import '../../models/ssh_profile.dart';
import '../../models/tunnel.dart';
import '../../providers/anonymize_provider.dart';
import '../../providers/profiles_provider.dart';
import '../../providers/tunnels_provider.dart';
import '../../services/analytics/analytics_service.dart';
import '../../services/app/identity_anonymizer.dart';
import '../../services/storage/group_storage.dart';
import '../../theme/theme.dart';
import '../../utils/platform_info.dart';
import '../../widgets/groups/group_picker_field.dart';
import '../../widgets/profiles/jump_host_sheet.dart';
import '../../widgets/profiles/profile_avatar.dart';
import '../../widgets/tunnels/tunnel_card.dart';
import '../../widgets/ui/app_card.dart';
import '../../widgets/ui/app_choice_row.dart';
import '../../widgets/ui/app_divider.dart';
import '../../widgets/ui/app_field_card.dart';
import '../../widgets/ui/app_form_field.dart';
import '../../widgets/ui/app_notifications.dart';
import '../../widgets/ui/app_sheet.dart';
import '../../widgets/ui/confirm_dialog.dart';
import '../../widgets/ui/form_save_action.dart';
import '../../widgets/ui/info_note.dart';
import '../../widgets/ui/large_title_scaffold.dart';
import '../../widgets/ui/section_header.dart';
import '../../widgets/ui/settings_tile.dart';
import '../../widgets/ui/unsaved_changes_guard.dart';
import 'tunnel_page_screen.dart';

/// Opens the form for [existing], or for a new tunnel when null, and answers
/// with the tunnel that was saved.
Future<Tunnel?> showTunnelFormScreen(
  BuildContext context, {
  Tunnel? existing,
  String? initialGroup,
  SshProfile? machine,
}) => pushAppForm<Tunnel>(
  context,
  builder: (_) => TunnelFormScreen(
    existing: existing,
    initialGroup: initialGroup,
    machine: machine,
  ),
);

/// The port on this device to offer for a service on [port]. Those below
/// 1024 are the system's on most devices.
int suggestedLocalPort(int port) => port < 1024 ? port + 8000 : port;

/// The form of a tunnel, laid out as the form of a machine.
class TunnelFormScreen extends ConsumerStatefulWidget {
  const TunnelFormScreen({
    super.key,
    this.existing,
    this.initialGroup,
    this.machine,
  });

  final Tunnel? existing;
  final String? initialGroup;

  /// The machine of the session this was opened from. A new tunnel, or one
  /// of [sessionTunnelsProvider], is then there for the session only unless
  /// the user keeps it.
  final SshProfile? machine;

  @override
  ConsumerState<TunnelFormScreen> createState() => _TunnelFormScreenState();
}

/// The port on this device, and whether the service is a web page, follow
/// the service's port until the user sets them, so the common case is one
/// number typed.
class _TunnelFormScreenState extends ConsumerState<TunnelFormScreen> {
  late final TextEditingController _name;
  late final TextEditingController _localPort;
  late final TextEditingController _host;
  late final TextEditingController _remotePort;
  late String _group;
  late ForwardType _type;
  late bool _page;
  late bool _https;
  late bool _startsWithMachine;
  String? _machineId;
  bool _localPortTouched = false;
  bool _pageTouched = false;
  bool _httpsTouched = false;
  bool _saving = false;
  late final String _initialSnapshot;

  /// Whether the tunnel belongs to a session, which settles its machine.
  late final bool _ofSession;

  /// Whether one of a session is saved all the same. A quick connection has
  /// no saved machine to keep it with.
  bool _keep = false;

  bool get _temporary => _ofSession && !_keep;

  bool get _isLocal => _type == ForwardType.local;

  @override
  void initState() {
    super.initState();
    unawaited(AnalyticsService.instance.screen(AnalyticsScreen.tunnelForm));
    final tunnel = widget.existing;
    _ofSession =
        widget.machine != null &&
        (tunnel == null ||
            ref
                .read(sessionTunnelsProvider)
                .any((other) => other.id == tunnel.id));
    _name = TextEditingController(text: tunnel?.name ?? '');
    _type = tunnel?.type ?? ForwardType.local;
    _localPort = TextEditingController(text: '${tunnel?.localPort ?? ''}');
    _remotePort = TextEditingController(text: '${tunnel?.remotePort ?? ''}');
    _host = TextEditingController(
      text: tunnel == null
          ? 'localhost'
          : _isLocal
          ? tunnel.remoteHost
          : tunnel.localHost,
    );
    _group =
        tunnel?.group ??
        widget.initialGroup ??
        widget.machine?.group ??
        GroupStorage.defaultGroup;
    _page = tunnel?.page != null;
    _https = tunnel?.page == TunnelPage.https;
    _startsWithMachine = tunnel?.startsWithMachine ?? false;
    _localPortTouched = _pageTouched = _httpsTouched = tunnel != null;
    _machineId =
        tunnel?.profileId ??
        widget.machine?.id ??
        _machines.map((profile) => profile.id).singleOrNull;
    _initialSnapshot = _snapshot();
  }

  @override
  void dispose() {
    _name.dispose();
    _localPort.dispose();
    _host.dispose();
    _remotePort.dispose();
    super.dispose();
  }

  List<SshProfile> get _machines => [
    for (final profile in ref.read(profilesProvider))
      if (!profile.isLocal) profile,
  ];

  SshProfile? get _machine => _ofSession
      ? widget.machine
      : _machines.where((profile) => profile.id == _machineId).firstOrNull;

  String _snapshot() => jsonEncode([
    _name.text,
    _localPort.text,
    _host.text,
    _remotePort.text,
    _group,
    _type.name,
    _page,
    _https,
    _startsWithMachine,
    _keep,
    _machineId,
  ]);

  bool get _dirty => !_saving && _snapshot() != _initialSnapshot;

  static int? _port(TextEditingController field) {
    final port = int.tryParse(field.text.trim());
    return port == null || port < 1 || port > 65535 ? null : port;
  }

  String? _portError(Translations t, TextEditingController field) =>
      field.text.trim().isEmpty || _port(field) != null
      ? null
      : t.tunnels.portInvalid;

  bool get _canSave =>
      !_saving &&
      _machine != null &&
      _host.text.trim().isNotEmpty &&
      !_host.text.trim().contains(RegExp(r'\s')) &&
      _port(_localPort) != null &&
      _port(_remotePort) != null;

  /// The service's port was typed: fills in what usually goes with it.
  void _servicePortChanged(String _) => setState(() {
    if (!_isLocal) return;
    final port = _port(_remotePort);
    if (!_localPortTouched) {
      _localPort.text = port == null ? '' : '${suggestedLocalPort(port)}';
    }
    if (port == null) return;
    final page = likelyPageOn(port);
    if (!_pageTouched) _page = page != null;
    if (!_httpsTouched) _https = page == TunnelPage.https;
  });

  Future<void> _pickMachine() async {
    final t = Translations.of(context);
    final machines = _machines;
    if (machines.isEmpty) {
      AppNotifications.info(context, t.tunnels.noMachines);
      return;
    }
    final picked = await showAppSheet<String>(
      context: context,
      handle: false,
      builder: (ctx) => JumpHostSheetContent(
        title: t.tunnels.chooseMachine,
        allowDirect: false,
        candidates: machines,
        group: _group,
        selectedId: _machineId,
        onPick: (id) => Navigator.of(ctx).pop(id),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => _machineId = picked);
  }

  Future<void> _save() async {
    if (!_canSave) return;
    setState(() => _saving = true);
    final notifier = ref.read(tunnelsProvider.notifier);
    final existing = widget.existing;
    final now = DateTime.now();
    final name = _name.text.trim();
    final host = _host.text.trim();
    final tunnel = Tunnel(
      id: existing?.id ?? notifier.newId(),
      profileId: _machine!.id,
      type: _type,
      localPort: _port(_localPort)!,
      remotePort: _port(_remotePort)!,
      remoteHost: _isLocal ? host : 'localhost',
      localHost: _isLocal ? 'localhost' : host,
      name: name.isEmpty ? null : name,
      group: _group,
      page: !_isLocal || !_page
          ? null
          : _https
          ? TunnelPage.https
          : TunnelPage.http,
      startsWithMachine: _startsWithMachine && !_temporary,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    if (_temporary) {
      ref.read(sessionTunnelsProvider.notifier).put(tunnel);
    } else {
      await notifier.save(tunnel);
    }
    if (!mounted) return;
    Navigator.of(context).pop(tunnel);
  }

  /// The delete the list offers, here as well.
  Future<void> _delete() async {
    final t = Translations.of(context);
    final tunnel = widget.existing!;
    final confirmed = await showConfirmDialog(
      context,
      title: t.tunnels.deleteTitle,
      message: t.tunnels.deleteConfirm(
        name: tunnelTitle(t, tunnel, anonymize: ref.read(anonymizeProvider)),
      ),
      confirmLabel: t.common.delete,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _saving = true);
    await ref.read(tunnelsProvider.notifier).delete([tunnel.id]);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final colors = context.colors;
    ref.watch(profilesProvider);
    final machine = _machine;
    final anonymize = ref.watch(anonymizeProvider);
    final machineName = machine == null
        ? null
        : anonymize
        ? IdentityAnonymizer.name(machine.id)
        : machine.name;
    const gap = SizedBox(height: AppTheme.space10);
    const section = SizedBox(height: AppTheme.space24);
    final options = _options(t, machineName);

    return UnsavedChangesGuard(
      dirty: () => _dirty,
      changes: Listenable.merge([_name, _localPort, _host, _remotePort]),
      child: Scaffold(
        backgroundColor: colors.backgroundPrimary,
        appBar: AppBar(
          elevation: 0,
          scrolledUnderElevation: 0,
          title: AppWindowTitle(
            child: Text(
              widget.existing == null
                  ? t.tunnels.newTitle
                  : t.tunnels.editTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          leading: IconButton(
            tooltip: t.common.close,
            icon: const Icon(PhosphorIconsRegular.x),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          actions: [
            ListenableBuilder(
              listenable: Listenable.merge([_localPort, _host, _remotePort]),
              builder: (context, _) => FormSaveAction(
                saving: _saving,
                label: _temporary && widget.existing == null
                    ? t.tunnels.turnOn
                    : null,
                onPressed: _canSave ? _save : null,
              ),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: ContentGutter(
            builder: (context, gutter) => ListView(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.space20,
                AppTheme.space16,
                AppTheme.space20,
                AppTheme.space40,
              ).add(gutter),
              children: [
                AppFieldCard(
                  children: [
                    AppFormField(
                      key: const ValueKey('tunnelNameField'),
                      controller: _name,
                      label: t.common.name,
                      autofocus: widget.existing == null,
                    ),
                    if (!_ofSession)
                      GroupPickerField(
                        group: _group,
                        onChanged: (group) => setState(() => _group = group),
                      ),
                  ],
                ),
                section,
                SectionHeader(t.tunnels.machine),
                gap,
                AppCard(
                  child: machine == null
                      ? SettingsTile(
                          key: const ValueKey('tunnelMachine'),
                          icon: PhosphorIconsRegular.terminal,
                          title: t.tunnels.chooseMachine,
                          onTap: _pickMachine,
                        )
                      : SettingsTile(
                          key: const ValueKey('tunnelMachine'),
                          leading: ProfileAvatar(
                            iconName: machine.iconName,
                            colorHex: machine.colorHex,
                            size: 36,
                          ),
                          title: machineName!,
                          subtitle: jumpHostAddress(
                            machine,
                            anonymize: anonymize,
                          ),
                          trailing: _ofSession
                              ? SettingsTileTrailing.none
                              : SettingsTileTrailing.chevron,
                          onTap: _ofSession ? null : _pickMachine,
                        ),
                ),
                section,
                SectionHeader(t.tunnels.direction),
                gap,
                AppCard.fields(
                  children: [
                    AppChoiceRow(
                      icon: PhosphorIconsRegular.arrowLineDown,
                      label: t.tunnels.fromServer,
                      hint: t.tunnels.fromServerHint,
                      selected: _isLocal,
                      onTap: () => setState(() => _type = ForwardType.local),
                    ),
                    const AppDivider(),
                    AppChoiceRow(
                      icon: PhosphorIconsRegular.arrowLineUp,
                      label: t.tunnels.toServer,
                      hint: t.tunnels.toServerHint,
                      selected: !_isLocal,
                      onTap: () => setState(() => _type = ForwardType.remote),
                    ),
                  ],
                ),
                section,
                SectionHeader(
                  _isLocal ? t.tunnels.serviceOnServer : t.tunnels.serviceHere,
                ),
                gap,
                _ports(t),
                if (options.isNotEmpty) ...[
                  section,
                  SectionHeader(t.tunnels.options),
                  gap,
                  AppCard.fields(children: options),
                ],
                if (_isLocal &&
                    !_page &&
                    platformHas(PlatformFeature.backgroundSuspension)) ...[
                  const SizedBox(height: AppTheme.space16),
                  InfoNote(t.tunnels.suspendNote),
                ],
                if (widget.existing != null) ...[
                  section,
                  OutlinedButton.icon(
                    onPressed: _saving ? null : _delete,
                    icon: const Icon(
                      PhosphorIconsRegular.trash,
                      size: AppTheme.icon18,
                    ),
                    label: Text(t.common.delete),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.error,
                      side: BorderSide(color: colors.error),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The service's address and port, then the port that is opened for it on
  /// the other side.
  Widget _ports(Translations t) {
    final service = _isLocal ? _remotePort : _localPort;
    final opened = _isLocal ? _localPort : _remotePort;
    return AppFieldCard(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppFormField(
                key: const ValueKey('tunnelHostField'),
                controller: _host,
                label: t.profileForm.host,
                keyboardType: TextInputType.url,
              ),
            ),
            SizedBox(
              width: 92,
              child: _portField(
                t,
                key: const ValueKey('tunnelServicePortField'),
                controller: service,
                label: t.profileForm.port,
                error: _portError(t, service) == null ? null : t.common.invalid,
                onChanged: _isLocal
                    ? _servicePortChanged
                    : (_) => setState(() {}),
              ),
            ),
          ],
        ),
        _portField(
          t,
          key: const ValueKey('tunnelOpenPortField'),
          controller: opened,
          label: _isLocal ? t.tunnels.portHere : t.tunnels.portOnServer,
          error: _portError(t, opened),
          onChanged: (_) => setState(() {
            if (_isLocal) _localPortTouched = true;
          }),
        ),
      ],
    );
  }

  Widget _portField(
    Translations t, {
    required Key key,
    required TextEditingController controller,
    required String label,
    required String? error,
    required ValueChanged<String> onChanged,
  }) => AppFormField(
    key: key,
    controller: controller,
    label: label,
    keyboardType: TextInputType.number,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    error: error,
    onChanged: onChanged,
  );

  List<Widget> _options(Translations t, String? machineName) => [
    if (_isLocal) ...[
      SettingsSwitchTile(
        key: const ValueKey('tunnelWebPage'),
        title: t.tunnels.webPage,
        subtitle: tunnelPagesOpenInApp
            ? t.tunnels.webPageHintApp
            : t.tunnels.webPageHintBrowser,
        value: _page,
        onChanged: (value) => setState(() {
          _page = value;
          _pageTouched = true;
        }),
      ),
      if (_page) ...[
        const AppDivider(),
        SettingsSwitchTile(
          key: const ValueKey('tunnelHttps'),
          title: t.tunnels.https,
          subtitle: t.tunnels.httpsHint,
          value: _https,
          onChanged: (value) => setState(() {
            _https = value;
            _httpsTouched = true;
          }),
        ),
      ],
    ],
    if (_ofSession && !widget.machine!.isQuick) ...[
      if (_isLocal) const AppDivider(),
      SettingsSwitchTile(
        key: const ValueKey('tunnelKeep'),
        title: t.tunnels.keep,
        subtitle: t.tunnels.keepHint,
        value: _keep,
        onChanged: (value) => setState(() => _keep = value),
      ),
    ],
    if (!_temporary) ...[
      if (_isLocal || _ofSession) const AppDivider(),
      SettingsSwitchTile(
        key: const ValueKey('tunnelStartsWithMachine'),
        title: t.tunnels.startWithMachine,
        subtitle: machineName == null
            ? t.tunnels.startWithMachineHintAny
            : t.tunnels.startWithMachineHint(machine: machineName),
        value: _startsWithMachine,
        onChanged: (value) => setState(() => _startsWithMachine = value),
      ),
    ],
  ];
}
