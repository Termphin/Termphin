import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../models/saved_password.dart';
import '../../models/ssh_key.dart';
import '../../models/ssh_profile.dart';
import '../../providers/anonymize_provider.dart';
import '../../providers/profiles_provider.dart';
import '../../providers/saved_passwords_provider.dart';
import '../../providers/ssh_keys_provider.dart';
import '../../providers/ssh_session_manager_provider.dart';
import '../../services/app/identity_anonymizer.dart';
import '../../services/sftp/cancel_token.dart';
import '../../services/ssh/authorized_keys.dart';
import '../../services/storage/ssh_key_storage.dart';
import '../../theme/theme.dart';
import '../profiles/jump_host_sheet.dart';
import '../profiles/profile_avatar.dart';
import '../profiles/profile_pick_card.dart';
import '../terminal/password_picker_sheet.dart';
import '../ui/add_row_card.dart';
import '../ui/app_card.dart';
import '../ui/app_form_field.dart';
import '../ui/app_notifications.dart';
import '../ui/app_sheet.dart';
import '../ui/modal_actions.dart';
import '../ui/section_header.dart';
import '../ui/segmented_switch.dart';
import '../ui/settings_tile.dart';

typedef KeyCopy =
    Future<KeyCopyResult> Function(
      SshProfile signIn,
      SshKey key, {
      String? passphrase,
      CancelToken? cancel,
    });

/// The machine a key is for, as it stands, and the login it had before.
typedef KeyCopyTarget = ({SshProfile machine, SshProfile? login});

/// What "Copy key" runs. A provider so a test can stand in for the network.
final keyCopyProvider = Provider<KeyCopy>(
  (ref) => ref.watch(sshSessionManagerProvider).copyKeyToServer,
);

/// Puts [sshKey] on a machine, the way `ssh-copy-id` does.
///
/// [machine] is where, or null to have it picked here. A machine still being
/// edited is passed as the form has it, with [login] the login it had before
/// - what gets in while the key does not - and [passphrase] what unlocks
/// [sshKey], used only to see that it works.
Future<void> showCopyKeySheet(
  BuildContext context, {
  required SshKey sshKey,
  SshProfile? machine,
  SshProfile? login,
  String? passphrase,
}) => showAppSheet<void>(
  context: context,
  builder: (_) => CopyKeySheet(
    sshKey: sshKey,
    machine: machine,
    login: login,
    passphrase: passphrase,
  ),
);

/// What signs in for the copy.
enum _SignIn { own, password, otherKey }

class CopyKeySheet extends ConsumerStatefulWidget {
  const CopyKeySheet({
    super.key,
    required this.sshKey,
    this.machine,
    this.login,
    this.passphrase,
  });

  final SshKey sshKey;
  final SshProfile? machine;
  final SshProfile? login;
  final String? passphrase;

  @override
  ConsumerState<CopyKeySheet> createState() => _CopyKeySheetState();
}

class _CopyKeySheetState extends ConsumerState<CopyKeySheet> {
  final _passwordCtrl = TextEditingController();
  final _unlockCtrl = TextEditingController();

  late SshProfile? _machine = widget.machine;
  late _SignIn _signIn = _own == null ? _SignIn.password : _SignIn.own;

  List<SshKey> _otherKeys = const [];
  SshKey? _otherKey;
  SavedPassword? _savedPassword;
  bool _hidePassword = true;

  CancelToken? _cancel;
  ({KeyCopyResult? copied, String? error})? _result;

  @override
  void initState() {
    super.initState();
    _passwordCtrl.addListener(_edited);
    _unlockCtrl.addListener(_edited);
    unawaited(_loadKeys());
  }

  @override
  void dispose() {
    _cancel?.cancel();
    _passwordCtrl.dispose();
    _unlockCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadKeys() async {
    final keys = await ref.read(sshKeyStorageProvider).loadKeys();
    if (!mounted) return;
    setState(() {
      _otherKeys = [
        for (final key in keys)
          if (key.id != widget.sshKey.id) key,
      ];
    });
  }

  void _edited() => setState(() => _result = null);

  /// The machine with the login it has, or null when it has none yet, or that
  /// login is the very key being copied and so cannot get in.
  SshProfile? get _own {
    final machine = _machine;
    if (machine == null) return null;
    final login = widget.login ?? machine;
    final usable = switch (login.authMethod) {
      AuthMethod.none => false,
      AuthMethod.password => true,
      AuthMethod.privateKey =>
        login.sshKeyId != widget.sshKey.id &&
            (login.sshKeyId != null || (login.privateKey ?? '').isNotEmpty),
    };
    if (!usable) return null;
    return _signedInWith(
      machine,
      method: login.authMethod,
      password: login.password,
      savedPasswordId: login.savedPasswordId,
      privateKey: login.privateKey,
      sshKeyId: login.sshKeyId,
      passphrase: login.passphrase,
    );
  }

  SshProfile _signedInWith(
    SshProfile machine, {
    required AuthMethod method,
    String? password,
    String? savedPasswordId,
    String? privateKey,
    String? sshKeyId,
    String? passphrase,
  }) => machine.copyWith(
    authMethod: method,
    password: password,
    clearPassword: password == null,
    savedPasswordId: savedPasswordId,
    clearSavedPasswordId: savedPasswordId == null,
    privateKey: privateKey,
    clearPrivateKey: privateKey == null,
    sshKeyId: sshKeyId,
    clearSshKeyId: sshKeyId == null,
    passphrase: passphrase,
    clearPassphrase: passphrase == null,
  );

  bool get _otherKeyLocked =>
      _otherKey != null &&
      SshKeyStorage.isEncryptedPem(_otherKey!.privateKeyPem);

  /// The machine as this copy signs in to it, or null while something is
  /// still to be filled in.
  SshProfile? get _signInProfile {
    final machine = _machine;
    if (machine == null) return null;
    switch (_signIn) {
      case _SignIn.own:
        return _own;
      case _SignIn.password:
        final password = _savedPassword?.secret ?? _passwordCtrl.text;
        if (password.isEmpty) return null;
        return _signedInWith(
          machine,
          method: AuthMethod.password,
          password: password,
        );
      case _SignIn.otherKey:
        final key = _otherKey;
        if (key == null || (_otherKeyLocked && _unlockCtrl.text.isEmpty)) {
          return null;
        }
        return _signedInWith(
          machine,
          method: AuthMethod.privateKey,
          sshKeyId: key.id,
          passphrase: _otherKeyLocked ? _unlockCtrl.text : null,
        );
    }
  }

  /// What unlocks the copied key for the check, where anything here knows.
  String? get _passphrase =>
      widget.passphrase ??
      (_machine?.sshKeyId == widget.sshKey.id ? _machine?.passphrase : null);

  Future<void> _pickMachine() async {
    final t = Translations.of(context);
    final candidates = [
      for (final profile in ref.read(profilesProvider))
        if (!profile.isLocal) profile,
    ];
    if (candidates.isEmpty) {
      AppNotifications.info(context, t.keys.copyToServerNoMachines);
      return;
    }
    final picked = await showAppSheet<String>(
      context: context,
      handle: false,
      builder: (ctx) => JumpHostSheetContent(
        title: t.keys.copyToServerPickMachine,
        allowDirect: false,
        candidates: candidates,
        group: widget.sshKey.group,
        selectedId: _machine?.id,
        onPick: (id) => Navigator.of(ctx).pop(id),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _machine = candidates.firstWhere((profile) => profile.id == picked);
      _signIn = _own == null ? _SignIn.password : _SignIn.own;
      _result = null;
    });
  }

  Future<void> _pickPassword(List<SavedPassword> saved) async {
    final picked = await pickSavedPassword(
      context,
      saved: saved,
      profileId: _machine?.id,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _savedPassword = picked;
      _result = null;
    });
  }

  Future<void> _copy() async {
    final signIn = _signInProfile;
    if (signIn == null || _cancel != null) return;
    final t = Translations.of(context);
    final cancel = CancelToken();
    setState(() {
      _cancel = cancel;
      _result = null;
    });
    ({KeyCopyResult? copied, String? error})? result;
    try {
      final copied = await ref.read(keyCopyProvider)(
        signIn,
        widget.sshKey,
        passphrase: _passphrase,
        cancel: cancel,
      );
      result = (copied: copied, error: null);
    } on TransferCancelled {
      result = null;
    } on KeyCopyException catch (error) {
      result = (
        copied: null,
        error: switch (error.failure) {
          KeyCopyFailure.windows => t.keys.copyToServerWindows,
          KeyCopyFailure.invalidKey => t.keys.copyToServerInvalid,
          KeyCopyFailure.failed => [
            t.keys.copyToServerFailed,
            if (error.detail.isNotEmpty) error.detail,
          ].join('\n'),
        },
      );
    } on TimeoutException {
      result = (copied: null, error: t.keys.copyToServerFailed);
    } catch (error) {
      result = (copied: null, error: error.toString());
    }
    if (!mounted) return;
    setState(() {
      _cancel = null;
      _result = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final colors = context.colors;
    final copying = _cancel != null;
    final done = _result?.copied != null;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppTheme.space20,
        AppTheme.space14,
        AppTheme.space20,
        AppTheme.space20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t.keys.copyToServer,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppTheme.space8),
          Text(
            t.keys.copyToServerAbout(name: widget.sshKey.name),
            style: colors.uiStyle,
          ),
          const SizedBox(height: AppTheme.space20),
          IgnorePointer(
            ignoring: copying,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionHeader(t.keys.copyToServerMachine),
                const SizedBox(height: AppTheme.space10),
                _buildMachine(t),
                if (_machine != null) ...[
                  const SizedBox(height: AppTheme.space20),
                  SectionHeader(t.keys.copyToServerSignIn),
                  const SizedBox(height: AppTheme.space10),
                  _buildSignIn(t),
                ],
              ],
            ),
          ),
          if (_result case final result?) ...[
            const SizedBox(height: AppTheme.space16),
            _ResultRow(copied: result.copied, error: result.error),
          ],
          const SizedBox(height: AppTheme.space20),
          ModalActions(
            primary: FilledButton.icon(
              onPressed: done
                  ? () => Navigator.of(context).pop()
                  : copying || _signInProfile == null
                  ? null
                  : _copy,
              icon: copying
                  ? const SizedBox(
                      width: AppTheme.icon16,
                      height: AppTheme.icon16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      done
                          ? PhosphorIconsRegular.check
                          : PhosphorIconsRegular.key,
                      size: AppTheme.icon18,
                    ),
              label: Text(
                done
                    ? t.common.done
                    : copying
                    ? t.keys.copyToServerCopying
                    : t.keys.copyToServerAction,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMachine(Translations t) {
    final machine = _machine;
    if (machine == null) {
      return AddRowCard(
        label: t.keys.copyToServerPickMachine,
        icon: PhosphorIconsRegular.hardDrives,
        onTap: _pickMachine,
      );
    }
    final anonymize = ref.watch(anonymizeProvider);
    return ProfilePickCard(
      leading: ProfileAvatar(
        iconName: machine.iconName,
        colorHex: machine.colorHex,
        size: 42,
      ),
      title: anonymize ? IdentityAnonymizer.name(machine.id) : machine.name,
      subtitle: jumpHostAddress(machine, anonymize: anonymize),
      selected: false,
      onTap: widget.machine == null ? _pickMachine : null,
    );
  }

  Widget _buildSignIn(Translations t) {
    final segments = [
      if (_own != null)
        SwitchSegment(value: _SignIn.own, label: t.keys.copyToServerOwn),
      SwitchSegment(
        value: _SignIn.password,
        label: t.keys.copyToServerPassword,
      ),
      if (_otherKeys.isNotEmpty)
        SwitchSegment(
          value: _SignIn.otherKey,
          label: t.keys.copyToServerOtherKey,
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (segments.length > 1) ...[
          SegmentedSwitch<_SignIn>(
            segments: segments,
            selected: _signIn,
            onChanged: (signIn) => setState(() {
              _signIn = signIn;
              _result = null;
            }),
          ),
          const SizedBox(height: AppTheme.space12),
        ],
        ...switch (_signIn) {
          _SignIn.own => const [],
          _SignIn.password => _buildPassword(t),
          _SignIn.otherKey => _buildOtherKeys(t),
        },
        Text(
          _signIn == _SignIn.own
              ? t.keys.copyToServerOwnNote
              : t.keys.copyToServerOnceNote,
          style: context.colors.uiSmall,
        ),
      ],
    );
  }

  List<Widget> _buildPassword(Translations t) {
    final saved = ref.watch(savedPasswordsProvider).value ?? const [];
    final picked = _savedPassword;
    if (picked != null) {
      return [
        AppCard(
          child: SettingsTile(
            icon: PhosphorIconsRegular.password,
            title: picked.name,
            onTap: () => unawaited(_pickPassword(saved)),
            trailingWidget: IconButton(
              tooltip: t.passwords.unlink,
              icon: Icon(
                PhosphorIconsRegular.x,
                size: AppTheme.icon18,
                color: context.colors.textTertiary,
              ),
              onPressed: () => setState(() {
                _savedPassword = null;
                _result = null;
              }),
            ),
          ),
        ),
        const SizedBox(height: AppTheme.space10),
      ];
    }
    return [
      _secretField(t, _passwordCtrl, t.profileForm.password),
      const SizedBox(height: AppTheme.space8),
      if (saved.isNotEmpty) ...[
        AddRowCard(
          label: t.passwords.useSaved,
          icon: PhosphorIconsRegular.password,
          onTap: () => unawaited(_pickPassword(saved)),
        ),
        const SizedBox(height: AppTheme.space10),
      ],
    ];
  }

  List<Widget> _buildOtherKeys(Translations t) => [
    for (final key in _otherKeys) ...[
      ProfilePickCard(
        leading: Icon(
          PhosphorIconsRegular.key,
          size: AppTheme.icon20,
          color: context.colors.textSecondary,
        ),
        title: key.name,
        subtitle: key.keyType.label,
        selected: key.id == _otherKey?.id,
        showUnselectedIndicator: true,
        onTap: () => setState(() {
          if (key.id != _otherKey?.id) _unlockCtrl.clear();
          _otherKey = key;
          _result = null;
        }),
      ),
      const SizedBox(height: AppTheme.space8),
    ],
    if (_otherKeyLocked) ...[
      _secretField(
        t,
        _unlockCtrl,
        t.keys.copyToServerUnlock(name: _otherKey!.name),
      ),
      const SizedBox(height: AppTheme.space10),
    ],
  ];

  Widget _secretField(
    Translations t,
    TextEditingController controller,
    String label,
  ) => AppFormField(
    controller: controller,
    label: label,
    icon: PhosphorIconsFill.lock,
    obscure: _hidePassword,
    action: TextInputAction.done,
    onSubmitted: (_) => unawaited(_copy()),
    suffix: IconButton(
      tooltip: _hidePassword ? t.common.showPassword : t.common.hidePassword,
      icon: Icon(
        _hidePassword ? PhosphorIconsFill.eyeSlash : PhosphorIconsFill.eye,
        size: AppTheme.icon20,
        color: context.colors.textTertiary,
      ),
      onPressed: () => setState(() => _hidePassword = !_hidePassword),
    ),
  );
}

/// How the copy went: whether the key is there now and whether it gets in,
/// or why it could not be copied.
class _ResultRow extends StatelessWidget {
  const _ResultRow({required this.copied, required this.error});

  final KeyCopyResult? copied;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final colors = context.colors;
    final copied = this.copied;
    final (icon, color, text) = copied == null
        ? (PhosphorIconsFill.warningCircle, colors.error, error ?? '')
        : (
            copied.check == KeyCheck.refused
                ? PhosphorIconsRegular.warning
                : PhosphorIconsRegular.checkCircle,
            copied.check == KeyCheck.refused ? colors.warning : colors.success,
            [
              switch (copied.outcome) {
                KeyCopyOutcome.added => t.keys.copyToServerAdded,
                KeyCopyOutcome.alreadyThere => t.keys.copyToServerPresent,
              },
              switch (copied.check) {
                KeyCheck.works => t.keys.copyToServerWorks,
                KeyCheck.refused => t.keys.copyToServerRefused,
                KeyCheck.unknown => t.keys.copyToServerUnknown,
              },
            ].join(' '),
          );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: AppTheme.icon18, color: color),
        const SizedBox(width: AppTheme.space8),
        Expanded(
          child: Text(text, style: colors.uiSmall.copyWith(color: color)),
        ),
      ],
    );
  }
}
