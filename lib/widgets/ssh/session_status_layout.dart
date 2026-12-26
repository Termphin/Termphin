import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/ssh_profile.dart';
import '../../providers/anonymize_provider.dart';
import '../../services/app/identity_anonymizer.dart';
import '../../theme/theme.dart';
import '../profiles/jump_host_sheet.dart';
import '../profiles/profile_avatar.dart';

/// What the ring around the machine's avatar says.
enum SessionStatusRing {
  /// Something is going on.
  spinning,

  /// Nothing is, and [SessionStatusLayout.tone] says how it ended.
  still,
}

/// What stands in for the terminal while there is none: opening, failed or
/// detached. One layout for the three, so going from one to the next changes
/// the ring and the words and leaves the machine where it was.
///
/// The machine is held in place by its avatar, name and address; [status] and
/// [body] go under it, and [actions] at the bottom, under the thumb.
class SessionStatusLayout extends ConsumerWidget {
  const SessionStatusLayout({
    super.key,
    required this.profile,
    required this.status,
    required this.ring,
    required this.tone,
    required this.actions,
    this.statusColor,
    this.body,
  });

  final SshProfile profile;
  final String status;
  final SessionStatusRing ring;

  /// The ring's colour.
  final Color tone;

  /// The secondary grey when null.
  final Color? statusColor;
  final Widget? body;
  final Widget actions;

  static const double _maxWidth = 400;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final anonymize = ref.watch(anonymizeProvider);
    final name = anonymize ? IdentityAnonymizer.name(profile.id) : profile.name;
    final address = profile.isLocal
        ? null
        : jumpHostAddress(profile, anonymize: anonymize);
    return SizedBox.expand(
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxWidth),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.space20,
                AppTheme.space16,
                AppTheme.space20,
                AppTheme.space16,
              ),
              child: Column(
                children: [
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) => Column(
                        children: [
                          SizedBox(height: constraints.maxHeight * 0.16),
                          _RingedAvatar(
                            profile: profile,
                            ring: ring,
                            tone: tone,
                          ),
                          const SizedBox(height: AppTheme.space16),
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          if (address != null) ...[
                            const SizedBox(height: AppTheme.space4),
                            Text(
                              address,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: colors.uiStyle.copyWith(
                                color: colors.textTertiary,
                              ),
                            ),
                          ],
                          const SizedBox(height: AppTheme.space12),
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              status,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: AppTheme.font14,
                                fontWeight: FontWeight.w600,
                                color: statusColor ?? colors.textSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppTheme.space20),
                          Expanded(child: body ?? const SizedBox.shrink()),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppTheme.space16),
                  actions,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingedAvatar extends StatefulWidget {
  const _RingedAvatar({
    required this.profile,
    required this.ring,
    required this.tone,
  });

  final SshProfile profile;
  final SessionStatusRing ring;
  final Color tone;

  @override
  State<_RingedAvatar> createState() => _RingedAvatarState();
}

class _RingedAvatarState extends State<_RingedAvatar>
    with SingleTickerProviderStateMixin {
  static const double _avatar = 64;
  static const double _ring = 80;

  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  bool get _spinning => widget.ring == SessionStatusRing.spinning;

  @override
  void initState() {
    super.initState();
    if (_spinning) _turn.repeat();
  }

  @override
  void didUpdateWidget(_RingedAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_spinning == _turn.isAnimating) return;
    _spinning ? _turn.repeat() : _turn.stop();
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: _ring,
      child: Stack(
        alignment: Alignment.center,
        children: [
          RotationTransition(
            turns: _turn,
            child: CustomPaint(
              size: const Size.square(_ring),
              painter: _RingPainter(
                color: widget.tone,
                track: context.colors.surfaceBorder,
                sweep: _spinning ? 0.28 : 1,
              ),
            ),
          ),
          ProfileAvatar(
            iconName: widget.profile.iconName,
            colorHex: widget.profile.colorHex,
            size: _avatar,
          ),
        ],
      ),
    );
  }
}

/// A thin track with an arc of [color] over [sweep] of it.
class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.color,
    required this.track,
    required this.sweep,
  });

  final Color color;
  final Color track;
  final double sweep;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(AppTheme.strokeWide);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppTheme.strokeWide
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawOval(rect, paint..color = track)
      ..drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * sweep,
        false,
        paint..color = color,
      );
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.color != color || old.track != track || old.sweep != sweep;
}
