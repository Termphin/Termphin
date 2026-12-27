import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../models/ssh_certificate.dart';
import '../../models/ssh_key.dart';
import '../../providers/anonymize_provider.dart';
import '../../providers/ssh_certificates_provider.dart';
import '../../services/app/identity_anonymizer.dart';
import '../../services/ssh/ssh_certificate_details.dart';
import '../../theme/theme.dart';
import '../ui/app_card.dart';
import '../ui/app_choice_row.dart';
import '../ui/app_divider.dart';
import '../ui/confirm_dialog.dart';
import '../ui/section_header.dart';
import 'certificate_sheet.dart';
import 'certificate_status.dart';

/// The certificates of [sshKey] on its own screen: what each one says, with
/// a way to replace and remove it, or a row that adds the first.
///
/// Changes are stored at once rather than with the form's Save: a
/// certificate is a record of its own, not a field of the key.
class CertificateSection extends ConsumerWidget {
  const CertificateSection({super.key, required this.sshKey});

  final SshKey sshKey;

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    SshCertificate certificate,
  ) async {
    final t = Translations.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: t.certificates.removeTitle,
      message: t.certificates.removeConfirm,
      confirmLabel: t.common.remove,
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    await ref.read(sshCertificatesProvider.notifier).remove(certificate.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Translations.of(context);
    void open() => unawaited(showCertificateSheet(context, sshKey: sshKey));
    final certificates = [
      for (final certificate in ref.watch(keyCertificatesProvider(sshKey.id)))
        if (certificate.details case final details?) (certificate, details),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(t.certificates.title),
        const SizedBox(height: AppTheme.space10),
        if (certificates.isEmpty)
          AddCertificateCard(hint: t.certificates.addHint, onTap: open)
        else
          for (final (index, (certificate, details)) in certificates.indexed)
            Padding(
              padding: EdgeInsets.only(top: index == 0 ? 0 : AppTheme.space10),
              child: CertificateCard(
                details: details,
                onReplace: open,
                onRemove: () => unawaited(_remove(context, ref, certificate)),
              ),
            ),
      ],
    );
  }
}

/// The row that opens the sheet for a new certificate.
class AddCertificateCard extends StatelessWidget {
  const AddCertificateCard({
    super.key,
    required this.hint,
    required this.onTap,
  });

  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppCard.fields(
    children: [
      AppChoiceRow(
        key: const ValueKey('addCertificate'),
        icon: PhosphorIconsRegular.certificate,
        label: Translations.of(context).certificates.add,
        hint: hint,
        trailing: Icon(
          PhosphorIconsRegular.caretRight,
          size: AppTheme.icon16,
          color: context.colors.textTertiary,
        ),
        onTap: onTap,
      ),
    ],
  );
}

/// What a certificate says, and what can be done with it.
class CertificateCard extends ConsumerWidget {
  const CertificateCard({
    super.key,
    required this.details,
    this.onReplace,
    this.onRemove,
    this.elevated = false,
  });

  final SshCertificateDetails details;
  final VoidCallback? onReplace;
  final VoidCallback? onRemove;
  final bool elevated;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final anonymize = ref.watch(anonymizeProvider);
    return CertificateClock(
      details: details,
      builder: (context) => _card(context, anonymize),
    );
  }

  Widget _card(BuildContext context, bool anonymize) {
    final t = Translations.of(context);
    final seed = details.publicKey;
    final validity = details.validityAt(clock.now());
    final before = details.validBefore;
    return AppCard.fields(
      elevated: elevated,
      children: [
        if (details.name.isNotEmpty) ...[
          _Detail(
            label: t.certificates.name,
            value: anonymize ? IdentityAnonymizer.name(seed) : details.name,
          ),
          const AppDivider(),
        ],
        _Detail(
          label: t.certificates.principals,
          value: details.principals.isEmpty
              ? t.certificates.anyone
              : anonymize
              ? IdentityAnonymizer.username(seed)
              : details.principals.join(', '),
        ),
        const AppDivider(),
        switch (validity) {
          CertificateValidity.notYet => _Detail(
            label: t.certificates.validFrom,
            value: certificateTime(details.validAfter!),
          ),
          CertificateValidity.expired => _Detail(
            label: t.certificates.expired,
            value: certificateTime(before!),
            tone: certificateTone(context, validity),
          ),
          _ => _Detail(
            label: t.certificates.validUntil,
            value: before == null
                ? t.certificates.noEnd
                : certificateTime(before),
            note: certificateTimeLeft(t, details),
            tone: certificateTone(context, validity),
          ),
        },
        if (onReplace != null) ...[
          const AppDivider(),
          AppChoiceRow(
            key: const ValueKey('replaceCertificate'),
            icon: PhosphorIconsRegular.arrowsClockwise,
            label: t.certificates.replace,
            onTap: onReplace,
          ),
        ],
        if (onRemove != null) ...[
          const AppDivider(),
          AppChoiceRow(
            key: const ValueKey('removeCertificate'),
            icon: PhosphorIconsRegular.trash,
            label: t.certificates.remove,
            destructive: true,
            onTap: onRemove,
          ),
        ],
      ],
    );
  }
}

/// A label with what it stands for at the other end of the row. [tone]
/// colours the [note], or the value where there is none.
class _Detail extends StatelessWidget {
  const _Detail({
    required this.label,
    required this.value,
    this.note,
    this.tone,
  });

  final String label;
  final String value;
  final String? note;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final note = this.note;
    return Padding(
      padding: const EdgeInsets.all(AppTheme.space14),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: AppTheme.font14,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(width: AppTheme.space16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  value,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: AppTheme.font14,
                    fontWeight: FontWeight.w500,
                    color: note == null
                        ? tone ?? colors.textPrimary
                        : colors.textPrimary,
                  ),
                ),
                if (note != null)
                  Text(
                    note,
                    style: colors.uiSmall.copyWith(
                      color: tone ?? colors.textTertiary,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
