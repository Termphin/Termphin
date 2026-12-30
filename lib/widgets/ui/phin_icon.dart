import 'package:material_ui/material_ui.dart';

import '../../theme/theme.dart';

/// Phin, the dolphin of the logo, on its own as an icon: one flat shape in
/// [color], gold unless told otherwise, with the eye cut out so it works on
/// any ground. It marks Termphin Pro.
class PhinIcon extends StatelessWidget {
  const PhinIcon({super.key, this.size = AppTheme.icon20, this.color});

  /// The side of the square it is centred in, like any other icon's.
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(size),
      painter: _PhinPainter(color ?? context.colors.gold),
    ),
  );
}

class _PhinPainter extends CustomPainter {
  const _PhinPainter(this.color);

  final Color color;

  /// The drawing's own size.
  static const _box = Size(242, 182);

  static final _shape = Path()
    ..fillType = PathFillType.evenOdd
    ..moveTo(234.51, 150.9)
    ..lineTo(229.45, 145.17)
    ..cubicTo(225.89, 141.14, 223.43, 136.26, 222.3, 131.01)
    ..lineTo(218.84, 114.93)
    ..cubicTo(215.89, 101.16, 209.79, 88.12, 201.18, 76.98)
    ..cubicTo(192.2, 65.37, 180.58, 55.87, 167.38, 49.44)
    ..lineTo(151.81, 41.85)
    ..cubicTo(142.05, 37.09, 131.34, 34.62, 120.49, 34.62)
    ..cubicTo(106.03, 34.62, 91.92, 30.24, 80, 22.06)
    ..lineTo(66.54, 12.81)
    ..cubicTo(58.19, 7.07, 48.3, 4, 38.16, 4)
    ..cubicTo(29.61, 4, 24.01, 12.95, 27.75, 20.64)
    ..lineTo(33.2, 31.84)
    ..cubicTo(36.26, 38.14, 35.68, 45.61, 31.68, 51.37)
    ..lineTo(14.75, 75.69)
    ..cubicTo(6.5, 87.55, 2.52, 101.87, 3.49, 116.29)
    ..lineTo(5.32, 143.83)
    ..cubicTo(6.77, 165.59, 26.3, 181.6, 47.92, 178.76)
    ..cubicTo(51.76, 178.26, 55.51, 177.16, 59.02, 175.52)
    ..lineTo(78.13, 166.56)
    ..cubicTo(91.41, 160.34, 105.89, 157.12, 120.56, 157.12)
    ..lineTo(131.57, 157.12)
    ..cubicTo(140.81, 157.12, 150.01, 158.4, 158.9, 160.93)
    ..lineTo(216.64, 177.34)
    ..cubicTo(218.19, 177.78, 219.79, 178, 221.4, 178)
    ..lineTo(222.29, 178)
    ..cubicTo(229.93, 178, 236.55, 172.69, 238.21, 165.22)
    ..cubicTo(239.33, 160.13, 237.96, 154.81, 234.51, 150.9)
    ..close()
    ..addOval(Rect.fromCircle(center: const Offset(182, 129), radius: 10));

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / _box.width;
    canvas
      ..translate(0, (size.height - _box.height * scale) / 2)
      ..scale(scale)
      ..drawPath(_shape, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PhinPainter oldDelegate) => oldDelegate.color != color;
}
