import 'dart:async';
import 'dart:math';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/strings.g.dart';
import '../../models/ssh_certificate.dart';
import '../../providers/ssh_certificates_provider.dart';
import '../../services/ssh/ssh_certificate_details.dart';
import '../../theme/theme.dart';

/// [time] as a day and an hour, in this device's own time.
String certificateTime(DateTime time) {
  final local = time.toLocal();
  return '${DateFormat.yMMMd().format(local)}, ${DateFormat.Hm().format(local)}';
}

/// How long [details] still has, in its largest whole unit and never less
/// than a minute, or null when it never expires or is not in date.
String? certificateTimeLeft(Translations t, SshCertificateDetails details) {
  final before = details.validBefore;
  if (before == null) return null;
  final left = before.difference(clock.now());
  if (left.isNegative) return null;
  if (left.inDays > 0) return t.certificates.daysLeft(n: left.inDays);
  if (left.inHours > 0) return t.certificates.hoursLeft(n: left.inHours);
  return t.certificates.minutesLeft(n: max(1, left.inMinutes));
}

/// The colour of a certificate that needs attention, null for one that does
/// not.
Color? certificateTone(BuildContext context, CertificateValidity validity) =>
    switch (validity) {
      CertificateValidity.expired => context.colors.error,
      CertificateValidity.expiringSoon => context.colors.warning,
      CertificateValidity.notYet || CertificateValidity.valid => null,
    };

/// Builds what depends on the time [details] has left, again as it passes:
/// the moment the certificate starts or ends, and twice a minute until then.
class CertificateClock extends StatefulWidget {
  const CertificateClock({
    super.key,
    required this.details,
    required this.builder,
  });

  final SshCertificateDetails? details;
  final WidgetBuilder builder;

  @override
  State<CertificateClock> createState() => _CertificateClockState();
}

class _CertificateClockState extends State<CertificateClock> {
  /// Short enough to catch up soon after the device slept, when timers stand
  /// still.
  static const _step = Duration(seconds: 30);

  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(CertificateClock oldWidget) {
    super.didUpdateWidget(oldWidget);
    _schedule();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _schedule() {
    _timer?.cancel();
    final now = clock.now();
    final next = [
      widget.details?.validAfter,
      widget.details?.validBefore,
    ].nonNulls.where(now.isBefore).firstOrNull;
    if (next == null) return;
    final left = next.difference(now);
    _timer = Timer(left < _step ? left : _step, () {
      setState(_schedule);
    });
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

/// Where the certificate of a key stands, in a few words for a row that
/// lists the key. Takes no room for a key without one.
class CertificateStatus extends ConsumerWidget {
  const CertificateStatus({super.key, required this.keyId, this.prefix});

  final String keyId;

  /// Goes before it on the same line, and stands alone without one.
  final String? prefix;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Translations.of(context);
    final details = longestCertificate(
      ref.watch(keyCertificatesProvider(keyId)),
    );
    final prefix = this.prefix;
    if (details == null && prefix == null) return const SizedBox.shrink();
    return CertificateClock(
      details: details,
      builder: (context) => Text.rich(
        TextSpan(
          text: prefix,
          children: [
            if (details != null) ...[
              if (prefix != null) const TextSpan(text: '  ·  '),
              _describe(context, t, details),
            ],
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: context.colors.textTertiary,
          fontSize: AppTheme.font12,
        ),
      ),
    );
  }

  TextSpan _describe(
    BuildContext context,
    Translations t,
    SshCertificateDetails details,
  ) {
    final validity = details.validityAt(clock.now());
    final left = certificateTimeLeft(t, details);
    return TextSpan(
      text: switch (validity) {
        CertificateValidity.expired => t.certificates.statusExpired,
        CertificateValidity.notYet => t.certificates.statusNotYet,
        _ when left == null => t.certificates.title,
        _ => t.certificates.statusLeft(left: left),
      },
      style: TextStyle(color: certificateTone(context, validity)),
    );
  }
}
