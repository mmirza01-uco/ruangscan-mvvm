import 'package:flutter/material.dart';

/// The RuangScan mark (design/logo/final/ruangscan-tanda.svg) drawn with a CustomPainter,
/// so the app needs no SVG package. Coordinates are in the SVG's 128 x 128 box.
class RsLogo extends StatelessWidget {
  const RsLogo({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Logo RuangScan',
      child: CustomPaint(size: Size.square(size), painter: _MarkPainter()),
    );
  }
}

class _MarkPainter extends CustomPainter {
  static const _tile = Color(0xFF1B5E3F);
  static const _top = Color(0xFFFFFFFF);
  static const _light = Color(0xFFD1DFD9);
  static const _shade = Color(0xFF9FBBAE);

  static const _faces = <(Color, List<Offset>)>[
    (_light, [Offset(105.83, 63.60), Offset(84.92, 75.67), Offset(84.92, 88.55), Offset(105.83, 76.48)]),
    (_shade, [Offset(84.92, 75.67), Offset(64.00, 63.60), Offset(64.00, 76.48), Offset(84.92, 88.55)]),
    (_light, [Offset(64.00, 63.60), Offset(43.08, 75.67), Offset(43.08, 88.55), Offset(64.00, 76.48)]),
    (_shade, [Offset(43.08, 75.67), Offset(22.17, 63.60), Offset(22.17, 76.48), Offset(43.08, 88.55)]),
    (_top, [Offset(64.00, 39.45), Offset(105.83, 63.60), Offset(84.92, 75.67), Offset(64.00, 63.60), Offset(43.08, 75.67), Offset(22.17, 63.60)]),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 128;
    canvas.scale(s);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 128, 128), const Radius.circular(28.16)), Paint()..color = _tile);
    for (final (color, pts) in _faces) {
      canvas.drawPath(Path()..addPolygon(pts, true), Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
