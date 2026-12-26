import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../theme/theme.dart';

/// A filled dot that breathes, for something in progress.
class PulsingDot extends StatelessWidget {
  const PulsingDot({super.key, required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Pulsing(
    child: Icon(PhosphorIconsFill.circle, size: size, color: color),
  );
}

/// Makes [child] breathe - fading and, unless [shrinks] is false, shrinking a
/// little and back. With animations turned off in the system it stays still.
class Pulsing extends StatefulWidget {
  const Pulsing({super.key, required this.child, this.shrinks = true});

  final Widget child;
  final bool shrinks;

  @override
  State<Pulsing> createState() => _PulsingState();
}

class _PulsingState extends State<Pulsing> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppTheme.motionPulse,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeInOut,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return FadeTransition(
      opacity: Tween<double>(begin: 1, end: 0.35).animate(_curve),
      child: ScaleTransition(
        scale: Tween<double>(
          begin: 1,
          end: widget.shrinks ? 0.75 : 1,
        ).animate(_curve),
        child: widget.child,
      ),
    );
  }
}
