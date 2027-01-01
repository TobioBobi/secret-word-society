import 'package:flutter/material.dart';

import 'party_theme.dart';

/// A hat and eye mask identify the private role independently of color.
class ImposterSymbol extends StatelessWidget {
  const ImposterSymbol({super.key});

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(size: Size(48, 48), painter: _ImposterSymbolPainter());
}

class _ImposterSymbolPainter extends CustomPainter {
  const _ImposterSymbolPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 38, size.height / 38);
    final ink = Paint()..color = PartyColors.background;
    final hat = Path()
      ..moveTo(8, 13)
      ..lineTo(12, 3)
      ..quadraticBezierTo(16, 1, 19, 5)
      ..quadraticBezierTo(22, 1, 26, 3)
      ..lineTo(30, 13)
      ..close();
    canvas.drawPath(hat, ink);
    canvas.drawOval(const Rect.fromLTWH(1, 12, 36, 7), ink);

    final mask = Path()
      ..fillType = PathFillType.evenOdd
      ..moveTo(4, 22)
      ..quadraticBezierTo(12, 19, 19, 24)
      ..quadraticBezierTo(26, 19, 34, 22)
      ..lineTo(32, 29)
      ..quadraticBezierTo(29, 36, 22, 31)
      ..lineTo(19, 28)
      ..lineTo(16, 31)
      ..quadraticBezierTo(9, 36, 6, 29)
      ..close()
      ..addOval(const Rect.fromLTWH(9, 24, 8, 4))
      ..addOval(const Rect.fromLTWH(21, 24, 8, 4));
    canvas.drawPath(mask, ink);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ImposterSymbolPainter oldDelegate) => false;
}
