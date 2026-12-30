import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/theme.dart';

/// Sunlit water moving slowly, the ground the website stands on: what marks
/// the chosen plan and the button that buys it, and stands behind the
/// welcome to Pro, What's New and the AI agents' picture in "How it works".
///
/// Drawn by a shader, so it weighs nothing and never repeats. The same blue in
/// every theme, with [ink] for what is written on it. Still when the system
/// asks for less motion, and a plain deep blue until the shader is ready or
/// where it cannot run.
class WaterFilm extends StatefulWidget {
  const WaterFilm({super.key});

  /// Text on the water.
  static const Color ink = Color(0xFFFFFFFF);

  /// The quieter lines of it, still clear on the lightest of the water.
  static const Color quietInk = Color(0xE6FFFFFF);

  /// The hairline around a card filled with it.
  static const Color edge = Color(0x38FFFFFF);

  /// What stands in for the water.
  static const Color deep = Color(0xFF0D3F9C);

  static ui.FragmentProgram? _program;

  /// Loads the shader, once for the whole app.
  static Future<void> warmUp() async =>
      _program ??= await ui.FragmentProgram.fromAsset('shaders/water.frag');

  @override
  State<WaterFilm> createState() => _WaterFilmState();
}

class _WaterFilmState extends State<WaterFilm>
    with SingleTickerProviderStateMixin {
  /// The moment it starts from, and stands at with less motion: one with the
  /// light well spread.
  static const _start = 6.0;

  late final Ticker _ticker = createTicker(
    (elapsed) => _time.value =
        _start + elapsed.inMicroseconds / Duration.microsecondsPerSecond,
  );
  final _time = ValueNotifier<double>(_start);
  ui.FragmentShader? _shader;

  @override
  void initState() {
    super.initState();
    _shader = WaterFilm._program?.fragmentShader();
    if (_shader == null) unawaited(_load());
  }

  Future<void> _load() async {
    try {
      await WaterFilm.warmUp();
    } catch (_) {
      return;
    }
    if (mounted) setState(() => _shader = WaterFilm._program?.fragmentShader());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      if (_ticker.isActive) _ticker.stop();
    } else if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shader = _shader;
    if (shader == null) return const ColoredBox(color: WaterFilm.deep);
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _WaterPainter(shader, _time),
      ),
    );
  }
}

class _WaterPainter extends CustomPainter {
  _WaterPainter(this.shader, this.time) : super(repaint: time);

  final ui.FragmentShader shader;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, time.value);
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_WaterPainter oldDelegate) => oldDelegate.shader != shader;
}

/// The same water as a picture that stands still, for a place people scroll
/// past: it costs what any image does, whatever the phone.
class WaterStill extends StatelessWidget {
  const WaterStill({super.key});

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: WaterFilm.deep,
    child: Image.asset(
      'assets/pro/water.webp',
      fit: BoxFit.cover,
      excludeFromSemantics: true,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => const SizedBox.expand(),
    ),
  );
}

/// Lays the water under [child], a button with no fill of its own, when [on]:
/// moving, or [still].
class WaterButtonGround extends StatelessWidget {
  const WaterButtonGround({
    super.key,
    required this.child,
    this.on = true,
    this.still = false,
  });

  final bool on;
  final bool still;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      if (on)
        Positioned.fill(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            child: still ? const WaterStill() : const WaterFilm(),
          ),
        ),
      child,
    ],
  );
}
