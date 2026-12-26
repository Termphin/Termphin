import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/strings.g.dart';
import '../../models/ssh_profile.dart';
import '../../providers/anonymize_provider.dart';
import '../../services/app/identity_anonymizer.dart';
import '../../theme/theme.dart';
import '../ui/modal_actions.dart';
import 'session_status_layout.dart';

class ConnectingView extends ConsumerStatefulWidget {
  const ConnectingView({
    super.key,
    required this.profile,
    required this.onCancel,
    this.connectionLog = const [],
    this.reconnectAttempt = 0,
    this.reconnectSecondsRemaining = 0,
    this.waitingForNetwork = false,
    this.restoringHistory = false,
  });
  final SshProfile profile;
  final VoidCallback onCancel;
  final List<String> connectionLog;
  final int reconnectAttempt;
  final int reconnectSecondsRemaining;

  /// Parked with no countdown until the device has a network again.
  final bool waitingForNetwork;

  /// The transport is up and the scrollback is being painted into a terminal
  /// that is not on screen yet.
  final bool restoringHistory;

  @override
  ConsumerState<ConnectingView> createState() => _ConnectingViewState();
}

/// Waiting on the radio counts as reconnecting even before an attempt has
/// been spent - the ring and the warning colour are what say the session is
/// not simply opening for the first time.
class _ConnectingViewState extends ConsumerState<ConnectingView> {
  final ScrollController _logScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    if (widget.connectionLog.isNotEmpty) _scrollLogToBottom();
  }

  @override
  void didUpdateWidget(ConnectingView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.connectionLog.length > oldWidget.connectionLog.length) {
      _scrollLogToBottom();
    }
  }

  void _scrollLogToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_logScrollController.hasClients) return;
      _logScrollController.jumpTo(
        _logScrollController.position.maxScrollExtent,
      );
    });
  }

  @override
  void dispose() {
    _logScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final profile = widget.profile;
    final reconnecting =
        widget.reconnectAttempt > 0 || widget.waitingForNetwork;
    final anonymize = ref.watch(anonymizeProvider);
    final displayLog = anonymize
        ? anonymizeConnectionLog(widget.connectionLog, profile)
        : widget.connectionLog;
    final colors = context.colors;

    return SessionStatusLayout(
      profile: profile,
      ring: SessionStatusRing.spinning,
      tone: reconnecting ? colors.warning : colors.primary,
      statusColor: reconnecting ? colors.warning : null,
      status: widget.restoringHistory
          ? t.connection.restoringHistory
          : widget.waitingForNetwork
          ? t.connection.waitingForNetwork
          : reconnecting && widget.reconnectSecondsRemaining > 0
          ? t.connection.reconnectingIn(
              seconds: widget.reconnectSecondsRemaining,
            )
          : reconnecting
          ? t.connection.reconnecting(attempt: widget.reconnectAttempt)
          : t.connection.connecting,
      body: AnimatedSwitcher(
        duration: AppTheme.motionSlow,
        switchInCurve: AppTheme.interactiveCurve,
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.topCenter,
          children: [...previous, ?current],
        ),
        child: displayLog.isEmpty
            ? const SizedBox.expand(key: ValueKey('empty-connection-log'))
            : _ConnectionSteps(
                key: const ValueKey('visible-connection-log'),
                lines: displayLog,
                tone: reconnecting ? colors.warning : colors.primary,
                controller: _logScrollController,
              ),
      ),
      actions: ModalActions(
        primary: OutlinedButton(
          onPressed: widget.onCancel,
          child: Text(t.common.cancel),
        ),
      ),
    );
  }
}

/// The log as steps on a line, the newest one lit. It takes the room there is
/// and scrolls inside it; every line can be selected, since a server may send
/// an address to open here.
class _ConnectionSteps extends StatelessWidget {
  const _ConnectionSteps({
    super.key,
    required this.lines,
    required this.tone,
    required this.controller,
  });

  final List<String> lines;

  /// The newest step's dot.
  final Color tone;
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    return SelectionArea(
      child: SingleChildScrollView(
        controller: controller,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, line) in lines.indexed)
              _Step(
                line,
                tone: tone,
                first: index == 0,
                current: index == lines.length - 1,
              ),
          ],
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(
    this.text, {
    required this.tone,
    required this.first,
    required this.current,
  });

  final String text;
  final Color tone;
  final bool first;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return CustomPaint(
      painter: _StepLinePainter(
        line: colors.surfaceBorderStrong,
        dot: current ? tone : colors.surfaceBorderStrong,
        above: !first,
        below: !current,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.space24,
          AppTheme.space6,
          0,
          AppTheme.space6,
        ),
        child: Text(
          text,
          style: colors.uiStyle.copyWith(
            color: current ? colors.textPrimary : colors.textTertiary,
          ),
        ),
      ),
    );
  }
}

/// A step's dot, level with its first line of text, and the line that joins
/// it to its neighbours.
class _StepLinePainter extends CustomPainter {
  const _StepLinePainter({
    required this.line,
    required this.dot,
    required this.above,
    required this.below,
  });

  final Color line;
  final Color dot;
  final bool above;
  final bool below;

  static const double _x = AppTheme.space8;
  static const double _y = AppTheme.space16;
  static const double _radius = 3.5;
  static const double _gap = AppTheme.space8;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = line
      ..strokeWidth = AppTheme.hairline;
    if (above) {
      canvas.drawLine(const Offset(_x, 0), const Offset(_x, _y - _gap), stroke);
    }
    if (below) {
      canvas.drawLine(
        const Offset(_x, _y + _gap),
        Offset(_x, size.height),
        stroke,
      );
    }
    canvas.drawCircle(const Offset(_x, _y), _radius, Paint()..color = dot);
  }

  @override
  bool shouldRepaint(covariant _StepLinePainter old) =>
      old.line != line ||
      old.dot != dot ||
      old.above != above ||
      old.below != below;
}
