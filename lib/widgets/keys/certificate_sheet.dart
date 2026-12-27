import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../models/ssh_key.dart';
import '../../providers/ssh_certificates_provider.dart';
import '../../providers/ssh_keys_provider.dart';
import '../../services/ssh/ssh_certificate_details.dart';
import '../../theme/theme.dart';
import '../ui/app_field_card.dart';
import '../ui/app_form_field.dart';
import '../ui/app_notifications.dart';
import '../ui/app_sheet.dart';
import '../ui/modal_actions.dart';
import '../ui/sheet_title.dart';
import 'certificate_section.dart';

/// A certificate the sheet took, and the stored key it was added to. The key
/// is null for one that waits for a key still being imported.
typedef CertificatePick = ({SshCertificateDetails details, SshKey? key});

/// Asks for a certificate and adds it to the key it was made for.
///
/// Which key that is needs no asking: a certificate holds the public half of
/// its key. [sshKey] limits it to the key the sheet was opened from.
///
/// With [forImport], one that matches no stored key is handed back rather
/// than refused, for the caller to add once its key is in.
Future<CertificatePick?> showCertificateSheet(
  BuildContext context, {
  SshKey? sshKey,
  bool forImport = false,
}) => showAppSheet<CertificatePick>(
  context: context,
  builder: (_) => _CertificateSheet(sshKey: sshKey, forImport: forImport),
);

class _CertificateSheet extends ConsumerStatefulWidget {
  const _CertificateSheet({required this.sshKey, required this.forImport});

  final SshKey? sshKey;
  final bool forImport;

  @override
  ConsumerState<_CertificateSheet> createState() => _CertificateSheetState();
}

class _CertificateSheetState extends ConsumerState<_CertificateSheet> {
  /// A certificate is one line of a kilobyte or two.
  static const _maxFileBytes = 64 * 1024;

  final _text = TextEditingController();
  List<SshKey>? _keys;
  SshCertificateDetails? _details;
  CertificateProblem? _problem;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadKeys());
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _loadKeys() async {
    final only = widget.sshKey;
    final keys = only != null
        ? [only]
        : await ref.read(sshKeyStorageProvider).loadKeys();
    if (mounted) setState(() => _keys = keys);
  }

  void _read(String text) => setState(() {
    _details = null;
    _problem = null;
    if (text.trim().isEmpty) return;
    try {
      _details = SshCertificateDetails.parse(text);
    } on CertificateFormatException catch (error) {
      _problem = error.problem;
    }
  });

  void _fill(String text) {
    _text.text = text.trim();
    _read(text);
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final text = data?.text ?? '';
    if (text.trim().isEmpty) {
      AppNotifications.info(
        context,
        Translations.of(context).certificates.clipboardEmpty,
      );
      return;
    }
    _fill(text);
  }

  Future<void> _pickFile() async {
    final t = Translations.of(context);
    try {
      final picked = await FilePicker.pickFiles(type: FileType.any);
      if (picked.isEmpty) return;
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in picked.single.readAsByteStream()) {
        bytes.add(chunk);
        if (bytes.length > _maxFileBytes) throw const FormatException();
      }
      final text = utf8.decode(bytes.takeBytes());
      if (mounted) _fill(text);
    } on FormatException {
      if (!mounted) return;
      AppNotifications.error(context, t.certificates.problemUnreadable);
    } catch (error) {
      if (!mounted) return;
      AppNotifications.error(
        context,
        t.keys.keyFileReadFailed(error: '$error'),
      );
    }
  }

  SshKey? get _match {
    final details = _details;
    if (details == null) return null;
    return _keys
        ?.where((key) => details.certifies(key.publicKeyOpenSSH))
        .firstOrNull;
  }

  Future<void> _add() async {
    final details = _details;
    if (details == null || _saving) return;
    final t = Translations.of(context);
    final key = _match;
    if (key != null) {
      setState(() => _saving = true);
      await ref.read(sshCertificatesProvider.notifier).add(key.id, details);
      if (!mounted) return;
      AppNotifications.success(context, t.certificates.added(name: key.name));
    }
    Navigator.of(context).pop((details: details, key: key));
  }

  String _problemText(Translations t, CertificateProblem problem) =>
      switch (problem) {
        CertificateProblem.unreadable => t.certificates.problemUnreadable,
        CertificateProblem.privateKey => t.certificates.problemPrivateKey,
        CertificateProblem.publicKey => t.certificates.problemPublicKey,
        CertificateProblem.hostCertificate => t.certificates.problemHost,
        CertificateProblem.unsupportedKey => t.certificates.problemUnsupported,
      };

  /// What adding [details] to [key] will do, or why it cannot be added.
  String _outcome(Translations t, SshCertificateDetails details, SshKey? key) {
    if (key == null) {
      if (widget.forImport) return t.certificates.waitsForKey;
      return widget.sshKey == null
          ? t.certificates.noKey
          : t.certificates.otherKey;
    }
    final existing = [
      for (final certificate in ref.watch(keyCertificatesProvider(key.id)))
        ?certificate.details,
    ];
    if (existing.isEmpty) return t.certificates.forKey(name: key.name);
    return existing.any((other) => other.authority == details.authority)
        ? t.certificates.replaces(name: key.name)
        : t.certificates.besides(name: key.name);
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final colors = context.colors;
    final details = _details;
    final problem = _problem;
    final match = _match;
    final usable = match != null || (details != null && widget.forImport);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppTheme.space20,
        0,
        AppTheme.space20,
        AppTheme.space20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetTitle.bare(
            t.certificates.title,
            subtitle: t.certificates.sheetAbout,
          ),
          const SizedBox(height: AppTheme.space6),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const ValueKey('certificatePaste'),
                  onPressed: _paste,
                  icon: const Icon(
                    PhosphorIconsRegular.clipboardText,
                    size: AppTheme.icon18,
                  ),
                  label: Text(t.common.paste),
                ),
              ),
              const SizedBox(width: AppTheme.space10),
              Expanded(
                child: OutlinedButton.icon(
                  key: const ValueKey('certificateFile'),
                  onPressed: _pickFile,
                  icon: const Icon(
                    PhosphorIconsRegular.fileArrowUp,
                    size: AppTheme.icon18,
                  ),
                  label: Text(t.certificates.chooseFile),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.space12),
          AppFieldCard(
            children: [
              AppFormField(
                key: const ValueKey('certificateField'),
                controller: _text,
                label: t.certificates.title,
                hint: t.certificates.fieldHint,
                minLines: 3,
                maxLines: 5,
                monospace: true,
                keyboardType: TextInputType.multiline,
                action: TextInputAction.newline,
                onChanged: _read,
              ),
            ],
          ),
          if (problem != null) ...[
            const SizedBox(height: AppTheme.space12),
            Text(
              _problemText(t, problem),
              style: colors.uiSmall.copyWith(color: colors.error),
            ),
          ],
          if (details != null && _keys != null) ...[
            const SizedBox(height: AppTheme.space12),
            Text(
              _outcome(t, details, match),
              style: colors.uiSmall.copyWith(
                color: usable ? colors.textSecondary : colors.error,
              ),
            ),
            const SizedBox(height: AppTheme.space10),
            CertificateCard(details: details, elevated: true),
          ],
          const SizedBox(height: AppTheme.space20),
          ModalActions(
            primary: FilledButton(
              key: const ValueKey('certificateAdd'),
              onPressed: usable && !_saving ? _add : null,
              child: Text(t.certificates.add),
            ),
          ),
        ],
      ),
    );
  }
}
