import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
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
import '../../providers/ssh_certificates_provider.dart';
import '../../providers/ssh_keys_provider.dart';
import '../../services/app/identity_anonymizer.dart';
import '../../services/ssh/ssh_certificate_details.dart';
import '../../services/storage/group_storage.dart';
import '../../services/storage/ssh_key_storage.dart';
import '../../theme/theme.dart';
import '../../widgets/groups/group_picker_field.dart';
import '../../widgets/keys/certificate_section.dart';
import '../../widgets/keys/certificate_sheet.dart';
import '../../widgets/keys/copy_key_sheet.dart';
import '../../widgets/profiles/profile_avatar.dart';
import '../../widgets/profiles/profile_pick_card.dart';
import '../../widgets/settings/pin_check_dialog.dart';
import '../../widgets/settings/saved_passwords_lock_banner.dart';
import '../../widgets/ssh/public_key_dialog.dart';
import '../../widgets/ui/app_card.dart';
import '../../widgets/ui/app_choice_row.dart';
import '../../widgets/ui/app_divider.dart';
import '../../widgets/ui/app_field_card.dart';
import '../../widgets/ui/app_form_field.dart';
import '../../widgets/ui/app_notifications.dart';
import '../../widgets/ui/app_sheet.dart';
import '../../widgets/ui/form_save_action.dart';
import '../../widgets/ui/large_title_scaffold.dart';
import '../../widgets/ui/reveal_button.dart';
import '../../widgets/ui/section_header.dart';
import '../../widgets/ui/unsaved_changes_guard.dart';

/// Opens the create/edit screen for [existing] (or a new key if null).
///
/// Completes with the key a create or import made, so a caller that asked
/// for one - the machine form - can pick it straight away. The same form
/// makes a saved password when that type is picked; that completes with
/// null here.
///
/// [copyTo] is the machine a new key is for, where the caller knows it, and
/// the login that machine had before: what "Copy key to server" starts from.
Future<SshKey?> showKeyFormScreen(
  BuildContext context, {
  String? initialGroup,
  String? initialName,
  SshKey? existing,
  KeyCopyTarget? copyTo,
}) async {
  final made = await pushAppForm<Object>(
    context,
    builder: (_) => KeyFormScreen(
      initialGroup: initialGroup,
      initialName: initialName,
      existing: existing,
      copyTo: copyTo,
    ),
  );
  return made is SshKey ? made : null;
}

/// Opens the form on a new saved password, set for the machine
/// [presetProfileId] when given - as the terminal does when a prompt finds
/// nothing saved yet. Completes with the password made.
Future<SavedPassword?> showPasswordFormScreen(
  BuildContext context, {
  String? presetProfileId,
}) async {
  final made = await pushAppForm<Object>(
    context,
    builder: (_) =>
        KeyFormScreen(password: true, presetProfileId: presetProfileId),
  );
  return made is SavedPassword ? made : null;
}

/// Opens [password] for editing, once the device's lock has confirmed it is
/// the owner: the form shows the secret, which typing it already guards.
Future<void> openSavedPassword(
  BuildContext context,
  SavedPassword password,
) async {
  if (!await confirmSavedPasswordUse(context)) return;
  if (!context.mounted) return;
  await pushAppForm<Object>(
    context,
    builder: (_) => KeyFormScreen(existingPassword: password),
  );
}

class KeyFormScreen extends ConsumerStatefulWidget {
  const KeyFormScreen({
    super.key,
    this.initialGroup,
    this.initialName,
    this.existing,
    this.existingPassword,
    this.password = false,
    this.presetProfileId,
    this.copyTo,
  });

  final String? initialGroup;
  final String? initialName;
  final SshKey? existing;

  /// A saved password to edit, instead of a key.
  final SavedPassword? existingPassword;

  /// Opens on the password type rather than a key.
  final bool password;

  /// The machine a new password starts set for.
  final String? presetProfileId;

  /// See [showKeyFormScreen].
  final KeyCopyTarget? copyTo;

  @override
  ConsumerState<KeyFormScreen> createState() => _KeyFormScreenState();
}

enum _KeyFormType { ed25519, rsa2048, rsa4096, import, password }

class _KeyFormScreenState extends ConsumerState<KeyFormScreen> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _pemCtrl;
  late final TextEditingController _passphraseCtrl;
  late final TextEditingController _secretCtrl;
  late final Set<String> _profileIds;
  bool _obscureSecret = true;
  late String _group;
  _KeyFormType _selectedType = _KeyFormType.ed25519;
  String? _selectedFileName;
  bool _readingFile = false;
  bool _isSaving = false;

  /// Whether the pasted key needs a passphrase, read off the key itself rather
  /// than asked for on every import.
  bool _pemIsEncrypted = false;

  /// A certificate picked for the key being imported, added once it is in.
  SshCertificateDetails? _certificate;

  bool get _isEditing =>
      widget.existing != null || widget.existingPassword != null;

  bool get _isPassword => _selectedType == _KeyFormType.password;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameCtrl = TextEditingController(
      text: existing?.name ?? widget.initialName ?? '',
    );
    _pemCtrl = TextEditingController();
    _passphraseCtrl = TextEditingController();
    final password = widget.existingPassword;
    _secretCtrl = TextEditingController(text: password?.secret ?? '');
    _profileIds = {
      ...?password?.profileIds,
      if (password == null && widget.presetProfileId != null)
        widget.presetProfileId!,
    };
    if (password != null) _nameCtrl.text = password.name;
    if (password != null || widget.password) {
      _selectedType = _KeyFormType.password;
    }
    _group =
        existing?.group ??
        password?.group ??
        widget.initialGroup ??
        GroupStorage.defaultGroup;
    _initialSnapshot = _snapshot();
  }

  /// What the form held when it opened, to tell whether leaving it would
  /// lose anything.
  late final String _initialSnapshot;

  /// Every field, typed or picked, as one comparable value.
  String _snapshot() => jsonEncode([
    _nameCtrl.text,
    _pemCtrl.text,
    _passphraseCtrl.text,
    _group,
    _selectedType.name,
    _selectedFileName,
    _certificate?.line,
    _secretCtrl.text,
    _profileIds.toList()..sort(),
  ]);

  bool get _dirty => !_isSaving && _snapshot() != _initialSnapshot;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _pemCtrl.dispose();
    _passphraseCtrl.dispose();
    _secretCtrl.dispose();
    super.dispose();
  }

  /// Whether the form holds enough to save: for an import, that also means a
  /// passphrase if the pasted key is encrypted, since an encrypted key cannot
  /// be read at all without one and saving would only repeat the failure the
  /// user just saw.
  bool get _canSave {
    if (_isSaving) return false;
    final nameTrimmed = _nameCtrl.text.trim();
    if (nameTrimmed.isEmpty) return false;

    if (_isPassword) return _secretCtrl.text.isNotEmpty;

    if (_isEditing) return true;

    if (_selectedType == _KeyFormType.import) {
      if (_pemCtrl.text.trim().isEmpty) return false;
      if (_pemIsEncrypted && _passphraseCtrl.text.isEmpty) return false;
      return true;
    }

    return true;
  }

  void _onPemChanged(String value) {
    final encrypted = SshKeyStorage.isEncryptedPem(value.trim());
    if (encrypted == _pemIsEncrypted) return;
    setState(() => _pemIsEncrypted = encrypted);
  }

  /// Reads a key file into [_pemCtrl], rejecting it past 1 MiB. A file whose
  /// length is unknown passes the first check; the streamed read below
  /// enforces the cap regardless.
  Future<void> _pickKeyFile() async {
    final t = Translations.of(context);
    setState(() => _readingFile = true);
    try {
      final result = await FilePicker.pickFiles(type: FileType.any);
      if (result.isEmpty) return;
      final file = result.single;
      if ((await file.length() ?? 0) > 1024 * 1024) {
        throw _KeyFileReadException(t.keys.keyFileTooLarge);
      }
      final stream = file.readAsByteStream();
      final builder = BytesBuilder(copy: false);
      await for (final chunk in stream) {
        if (builder.length + chunk.length > 1024 * 1024) {
          throw _KeyFileReadException(t.keys.keyFileTooLarge);
        }
        builder.add(chunk);
      }
      final pem = utf8.decode(builder.takeBytes()).trim();
      if (pem.isEmpty) {
        throw _KeyFileReadException(t.keys.keyFileEmpty);
      }
      if (!mounted) return;
      setState(() {
        _selectedFileName = file.name;
        _pemCtrl.text = pem;
        _pemIsEncrypted = SshKeyStorage.isEncryptedPem(pem);
        if (_nameCtrl.text.trim().isEmpty) {
          _nameCtrl.text = file.name.replaceFirst(
            RegExp(r'\.(pem|key)$', caseSensitive: false),
            '',
          );
        }
      });
    } on _KeyFileReadException catch (error) {
      if (!mounted) return;
      AppNotifications.error(context, error.message);
    } catch (error) {
      if (!mounted) return;
      AppNotifications.error(
        context,
        t.keys.keyFileReadFailed(error: '$error'),
      );
    } finally {
      if (mounted) {
        setState(() => _readingFile = false);
      }
    }
  }

  bool get _isImport => _selectedType == _KeyFormType.import;

  bool get _untyped => [
    _nameCtrl,
    _pemCtrl,
    _passphraseCtrl,
    _secretCtrl,
  ].every((field) => field.text.isEmpty);

  /// Takes a certificate from the new-key form: for a key already stored, or
  /// for the one being imported. A form nothing was typed into has done its
  /// job once the certificate found its key, so it closes.
  Future<void> _addCertificate() async {
    final picked = await showCertificateSheet(context, forImport: _isImport);
    if (picked == null || !mounted) return;
    if (picked.key == null) {
      setState(() => _certificate = picked.details);
    } else if (_untyped) {
      Navigator.of(context).pop();
    }
  }

  /// Adds the certificate picked for the key just imported, if it is its own.
  Future<bool> _attachCertificate(SshKey key) async {
    final certificate = _certificate;
    if (certificate == null) return true;
    if (!certificate.certifies(key.publicKeyOpenSSH)) return false;
    await ref.read(sshCertificatesProvider.notifier).add(key.id, certificate);
    return true;
  }

  /// Generates or imports the key depending on [_selectedType]. An import
  /// that turns out to be encrypted only reveals that once the key has been
  /// read, so this is also where the passphrase field first appears.
  Future<void> _save() async {
    if (!_canSave) return;
    setState(() => _isSaving = true);
    final storage = ref.read(sshKeyStorageProvider);
    final t = Translations.of(context);

    try {
      if (_isPassword) {
        final notifier = ref.read(savedPasswordsProvider.notifier);
        final existing = widget.existingPassword;
        final SavedPassword saved;
        if (existing == null) {
          saved = await notifier.add(
            name: _nameCtrl.text.trim(),
            secret: _secretCtrl.text,
            profileIds: _profileIds.toList(),
            group: _group,
          );
        } else {
          saved = existing.copyWith(
            name: _nameCtrl.text.trim(),
            secret: _secretCtrl.text,
            profileIds: _profileIds.toList(),
            group: _group,
          );
          await notifier.edit(saved);
        }
        if (!mounted) return;
        Navigator.of(context).pop(saved);
        return;
      }

      if (_isEditing) {
        final updated = widget.existing!.copyWith(
          name: _nameCtrl.text.trim(),
          group: _group,
          updatedAt: DateTime.now(),
        );
        await storage.updateKey(updated);
        if (!mounted) return;
        Navigator.of(context).pop();
        return;
      }

      final SshKey key;
      switch (_selectedType) {
        case _KeyFormType.ed25519:
          key = await storage.generateEd25519(
            _nameCtrl.text.trim(),
            group: _group,
          );
        case _KeyFormType.rsa2048:
          key = await storage.generateRsa(
            _nameCtrl.text.trim(),
            2048,
            group: _group,
          );
        case _KeyFormType.rsa4096:
          key = await storage.generateRsa(
            _nameCtrl.text.trim(),
            4096,
            group: _group,
          );
        case _KeyFormType.password:
          throw StateError('a password is saved above');
        case _KeyFormType.import:
          key = await storage.importFromPem(
            _nameCtrl.text.trim(),
            _pemCtrl.text.trim(),
            group: _group,
            passphrase: _passphraseCtrl.text,
          );
      }

      if (!mounted) return;

      if (_selectedType == _KeyFormType.import) {
        final attached = await _attachCertificate(key);
        if (!mounted) return;
        if (attached) {
          AppNotifications.success(
            context,
            t.keys.importSuccess(name: key.name),
          );
        } else {
          AppNotifications.error(context, t.certificates.importOtherKey);
        }
        Navigator.of(context).pop(key);
      } else {
        setState(() => _isSaving = false);
        final target = widget.copyTo;
        final copy = await showPublicKeyDialog(
          context,
          key,
          offerCopy:
              target != null ||
              ref.read(profilesProvider).any((profile) => !profile.isLocal),
        );
        if (copy && mounted) {
          await showCopyKeySheet(
            context,
            sshKey: key,
            machine: target?.machine,
            login: target?.login,
          );
        }
        if (!mounted) return;
        Navigator.of(context).pop(key);
      }
    } on KeyImportException catch (error) {
      if (!mounted) return;
      setState(() => _pemIsEncrypted = true);
      switch (error.reason) {
        case KeyImportFailure.wrongPassphrase:
          _passphraseCtrl.clear();
          AppNotifications.error(context, t.keys.importWrongPassphrase);
        case KeyImportFailure.passphraseRequired:
          AppNotifications.error(context, t.keys.importPassphraseRequired);
      }
    } catch (error) {
      if (!mounted) return;
      final message = _selectedType == _KeyFormType.import
          ? t.keys.importFailed(error: '$error')
          : t.keys.generateFailed(error: '$error');
      AppNotifications.error(context, message);
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  String _keyTypeLabel(Translations t, SshKeyType type) => switch (type) {
    SshKeyType.ed25519 => t.keys.keyTypeEd25519,
    SshKeyType.rsa2048 => t.keys.keyTypeRsa2048,
    SshKeyType.rsa4096 => t.keys.keyTypeRsa4096,
  };

  String _keyTypeSubtitle(Translations t, SshKeyType type) => switch (type) {
    SshKeyType.ed25519 => t.keys.keyTypeEd25519Subtitle,
    SshKeyType.rsa2048 => t.keys.keyTypeRsa2048Subtitle,
    SshKeyType.rsa4096 => t.keys.keyTypeRsa4096Subtitle,
  };

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);

    return UnsavedChangesGuard(
      dirty: () => _dirty,
      changes: Listenable.merge([
        _nameCtrl,
        _pemCtrl,
        _passphraseCtrl,
        _secretCtrl,
      ]),
      child: Scaffold(
        backgroundColor: context.colors.backgroundPrimary,
        appBar: AppBar(
          elevation: 0,
          scrolledUnderElevation: 0,
          title: AppWindowTitle(
            child: Text(
              _isPassword
                  ? (_isEditing ? t.passwords.editTitle : t.passwords.newTitle)
                  : (_isEditing ? t.keys.editKeyTitle : t.keys.newKeyTitle),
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
              listenable: Listenable.merge([
                _nameCtrl,
                _pemCtrl,
                _passphraseCtrl,
                _secretCtrl,
              ]),
              builder: (context, _) => FormSaveAction(
                saving: _isSaving,
                onPressed: _canSave ? _save : null,
              ),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: ContentGutter(
            builder: (context, gutter) => ListView(
              padding: EdgeInsets.fromLTRB(
                AppTheme.space20,
                _isEditing ? AppTheme.space8 : AppTheme.space16,
                AppTheme.space20,
                AppTheme.space40,
              ).add(gutter),
              children: [
                AppFieldCard(
                  children: [
                    AppFormField(
                      key: const ValueKey('keyNameField'),
                      controller: _nameCtrl,
                      label: _isPassword
                          ? t.passwords.nameLabel
                          : t.keys.keyNameLabel,
                      hint: _isPassword
                          ? t.passwords.nameHint
                          : t.keys.keyNameHint,
                      action: TextInputAction.next,
                      autofocus: !_isEditing,
                    ),
                    GroupPickerField(
                      group: _group,
                      onChanged: (group) => setState(() => _group = group),
                    ),
                  ],
                ),
                const SizedBox(height: AppTheme.space24),
                SectionHeader(t.keys.keyTypeLabel),
                const SizedBox(height: AppTheme.space10),
                if (widget.existingPassword != null)
                  AppCard.fields(
                    children: [
                      AppChoiceRow(
                        label: t.passwords.typeLabel,
                        hint: t.passwords.typeSubtitle,
                        selected: true,
                        onTap: null,
                      ),
                    ],
                  )
                else if (_isEditing) ...[
                  AppCard.fields(
                    children: [
                      AppChoiceRow(
                        label: _keyTypeLabel(t, widget.existing!.keyType),
                        hint: _keyTypeSubtitle(t, widget.existing!.keyType),
                        selected: true,
                        onTap: null,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTheme.space24),
                  CertificateSection(sshKey: widget.existing!),
                ] else ...[
                  AppCard.fields(
                    children: [
                      AppChoiceRow(
                        key: const ValueKey('keyTypeOption:ed25519'),
                        label: t.keys.keyTypeEd25519,
                        hint: t.keys.keyTypeEd25519Subtitle,
                        selected: _selectedType == _KeyFormType.ed25519,
                        onTap: () => setState(
                          () => _selectedType = _KeyFormType.ed25519,
                        ),
                      ),
                      const AppDivider(),
                      AppChoiceRow(
                        key: const ValueKey('keyTypeOption:rsa2048'),
                        label: t.keys.keyTypeRsa2048,
                        hint: t.keys.keyTypeRsa2048Subtitle,
                        selected: _selectedType == _KeyFormType.rsa2048,
                        onTap: () => setState(
                          () => _selectedType = _KeyFormType.rsa2048,
                        ),
                      ),
                      const AppDivider(),
                      AppChoiceRow(
                        key: const ValueKey('keyTypeOption:rsa4096'),
                        label: t.keys.keyTypeRsa4096,
                        hint: t.keys.keyTypeRsa4096Subtitle,
                        selected: _selectedType == _KeyFormType.rsa4096,
                        onTap: () => setState(
                          () => _selectedType = _KeyFormType.rsa4096,
                        ),
                      ),
                      const AppDivider(),
                      AppChoiceRow(
                        key: const ValueKey('keyTypeOption:import'),
                        label: t.keys.keyTypeImport,
                        hint: t.keys.keyTypeImportSubtitle,
                        selected: _selectedType == _KeyFormType.import,
                        onTap: () =>
                            setState(() => _selectedType = _KeyFormType.import),
                      ),
                      const AppDivider(),
                      AppChoiceRow(
                        key: const ValueKey('keyTypeOption:password'),
                        label: t.passwords.typeLabel,
                        hint: t.passwords.typeSubtitle,
                        selected: _isPassword,
                        onTap: () => setState(
                          () => _selectedType = _KeyFormType.password,
                        ),
                      ),
                    ],
                  ),
                  if (_selectedType == _KeyFormType.import) ...[
                    const SizedBox(height: AppTheme.space16),
                    OutlinedButton.icon(
                      onPressed: _readingFile ? null : _pickKeyFile,
                      icon: _readingFile
                          ? const SizedBox.square(
                              dimension: AppTheme.icon16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(
                              PhosphorIconsFill.fileArrowUp,
                              size: AppTheme.icon18,
                            ),
                      label: Text(t.keys.selectPrivateKeyFile),
                    ),
                    if (_selectedFileName != null) ...[
                      const SizedBox(height: AppTheme.space8),
                      Text(
                        t.keys.selectedFile(name: _selectedFileName!),
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: context.colors.success,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppTheme.space12),
                    AppFieldCard(
                      children: [
                        AppFormField(
                          key: const ValueKey('keyPemField'),
                          controller: _pemCtrl,
                          label: t.keys.privateKeyLabel,
                          hint: t.keys.privateKeyHint,
                          minLines: 6,
                          maxLines: 14,
                          monospace: true,
                          keyboardType: TextInputType.multiline,
                          action: TextInputAction.newline,
                          onChanged: _onPemChanged,
                        ),
                      ],
                    ),
                    if (_pemIsEncrypted) ...[
                      const SizedBox(height: AppTheme.space12),
                      AppFieldCard(
                        children: [
                          AppFormField(
                            key: const ValueKey('keyPassphraseField'),
                            controller: _passphraseCtrl,
                            label: t.keys.keyPassphraseLabel,
                            hint: t.keys.keyPassphraseHint,
                            obscure: true,
                            action: TextInputAction.done,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppTheme.space6),
                      Text(
                        t.keys.keyPassphraseNote,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: context.colors.textTertiary,
                        ),
                      ),
                    ],
                  ],
                  if (!_isPassword) ..._certificateFields(t),
                  if (_isSaving && !_isPassword) ...[
                    const SizedBox(height: AppTheme.space20),
                    AppCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTheme.space16,
                        vertical: AppTheme.space12,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox.square(
                            dimension: AppTheme.icon16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: context.colors.primary,
                            ),
                          ),
                          const SizedBox(width: AppTheme.space10),
                          Text(
                            t.keys.generating,
                            style: TextStyle(
                              color: context.colors.textSecondary,
                              fontSize: AppTheme.font14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
                if (_isPassword) ..._passwordFields(context, t),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The certificate of the key being imported, or the way to add one to a
  /// key that is already here.
  List<Widget> _certificateFields(Translations t) {
    final certificate = _isImport ? _certificate : null;
    return [
      const SizedBox(height: AppTheme.space24),
      SectionHeader(t.certificates.title),
      const SizedBox(height: AppTheme.space10),
      if (certificate == null)
        AddCertificateCard(
          hint: _isImport
              ? t.certificates.addHint
              : t.certificates.addHintStored,
          onTap: _addCertificate,
        )
      else
        CertificateCard(
          details: certificate,
          onReplace: _addCertificate,
          onRemove: () => setState(() => _certificate = null),
        ),
    ];
  }

  /// The secret and the machines it is set for, under the type picker.
  List<Widget> _passwordFields(BuildContext context, Translations t) {
    final anonymize = ref.watch(anonymizeProvider);
    final machines = [
      for (final profile in ref.watch(profilesProvider))
        if (!profile.isLocal) profile,
    ];
    return [
      const SavedPasswordsLockBanner(
        padding: EdgeInsets.only(top: AppTheme.space16),
      ),
      const SizedBox(height: AppTheme.space16),
      AppFieldCard(
        children: [
          AppFormField(
            key: const ValueKey('passwordSecret'),
            controller: _secretCtrl,
            label: t.passwords.secretLabel,
            obscure: _obscureSecret,
            monospace: true,
            action: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            suffix: RevealButton(
              hidden: _obscureSecret,
              onPressed: () => setState(() => _obscureSecret = !_obscureSecret),
            ),
          ),
        ],
      ),
      const SizedBox(height: AppTheme.space24),
      SectionHeader(t.passwords.machinesTitle),
      const SizedBox(height: AppTheme.space10),
      if (machines.isEmpty)
        Text(
          t.passwords.noMachines,
          style: Theme.of(context).textTheme.bodySmall,
        )
      else
        for (final machine in machines)
          Padding(
            padding: const EdgeInsets.only(bottom: AppTheme.space10),
            child: ProfilePickCard(
              key: ValueKey('passwordMachine-${machine.id}'),
              leading: ProfileAvatar(
                iconName: machine.iconName,
                colorHex: machine.colorHex,
                size: 42,
              ),
              title: anonymize
                  ? IdentityAnonymizer.name(machine.id)
                  : machine.name,
              subtitle: anonymize
                  ? '${IdentityAnonymizer.username(machine.id)}@'
                        '${IdentityAnonymizer.host(machine.id)}'
                  : '${machine.username}@${machine.host}',
              selected: _profileIds.contains(machine.id),
              showUnselectedIndicator: true,
              onTap: () => setState(() {
                if (!_profileIds.remove(machine.id)) {
                  _profileIds.add(machine.id);
                }
              }),
            ),
          ),
    ];
  }
}

class _KeyFileReadException implements Exception {
  const _KeyFileReadException(this.message);

  final String message;
}
