import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Corak latar Islamik (Bintang 8-Bucu / Rub el Hizb) & motif Songket Melayu
/// tradisional Malaysia (Pucuk Rebung & Bunga Pecah Lapan) untuk hiasan halus
/// pada UI utama MySolat.
class IslamicMalayPatternOverlay extends StatelessWidget {
  final Color color;
  final double opacity;
  final double tileSize;

  const IslamicMalayPatternOverlay({
    super.key,
    this.color = const Color(0xFFFDE68A),
    this.opacity = 0.08,
    this.tileSize = 64,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _IslamicMalayPatternPainter(
          color: color.withValues(alpha: opacity),
          tileSize: tileSize,
        ),
        size: Size.infinite,
      ),
    );
  }
}

class _IslamicMalayPatternPainter extends CustomPainter {
  final Color color;
  final double tileSize;

  const _IslamicMalayPatternPainter({
    required this.color,
    required this.tileSize,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final fillPaint = Paint()
      ..color = color.withValues(alpha: color.a * 0.45)
      ..style = PaintingStyle.fill;

    final cols = (size.width / tileSize).ceil() + 1;
    final rows = (size.height / tileSize).ceil() + 1;

    // 1. Jubin Corak Bintang 8-Bucu Islamik & Bunga Songket (Pecah Lapan)
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final cx = c * tileSize + (r.isOdd ? tileSize / 2 : 0);
        final cy = r * tileSize;
        _drawEightPointStar(canvas, Offset(cx, cy), tileSize * 0.34, strokePaint);
        _drawSongketDiamond(canvas, Offset(cx, cy), tileSize * 0.14, fillPaint);
      }
    }

    // 2. Jalur Motif Pucuk Rebung (segitiga Melayu tradisional) halus di tepi bawah
    const rebungW = 18.0;
    const rebungH = 10.0;
    final rebungCount = (size.width / rebungW).ceil();
    final rebungPath = Path();
    for (int i = 0; i < rebungCount; i++) {
      final x0 = i * rebungW;
      rebungPath.moveTo(x0, size.height);
      rebungPath.lineTo(x0 + rebungW / 2, size.height - rebungH);
      rebungPath.lineTo(x0 + rebungW, size.height);
    }
    canvas.drawPath(rebungPath, strokePaint);
  }

  /// Melukis Bintang 8-Bucu (Rub el Hizb) — dua segi empat sama bersilang 45°.
  void _drawEightPointStar(
    Canvas canvas,
    Offset center,
    double radius,
    Paint paint,
  ) {
    final sq1 = Path();
    final sq2 = Path();
    for (int i = 0; i < 4; i++) {
      final a1 = (i * 90) * math.pi / 180;
      final a2 = (i * 90 + 45) * math.pi / 180;
      final p1 = Offset(
        center.dx + radius * math.cos(a1),
        center.dy + radius * math.sin(a1),
      );
      final p2 = Offset(
        center.dx + radius * math.cos(a2),
        center.dy + radius * math.sin(a2),
      );
      if (i == 0) {
        sq1.moveTo(p1.dx, p1.dy);
        sq2.moveTo(p2.dx, p2.dy);
      } else {
        sq1.lineTo(p1.dx, p1.dy);
        sq2.lineTo(p2.dx, p2.dy);
      }
    }
    sq1.close();
    sq2.close();
    canvas.drawPath(sq1, paint);
    canvas.drawPath(sq2, paint);
  }

  /// Melukis inti ketupat / bunga songket halus di tengah bintang.
  void _drawSongketDiamond(
    Canvas canvas,
    Offset center,
    double r,
    Paint paint,
  ) {
    final p = Path()
      ..moveTo(center.dx, center.dy - r)
      ..lineTo(center.dx + r, center.dy)
      ..lineTo(center.dx, center.dy + r)
      ..lineTo(center.dx - r, center.dy)
      ..close();
    canvas.drawPath(p, paint);
  }

  @override
  bool shouldRepaint(covariant _IslamicMalayPatternPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.tileSize != tileSize;
  }
}

/// Garisan pembahagi hiasan motif Melayu/Islamik (ketupat emas di tengah).
class MalayOrnamentDivider extends StatelessWidget {
  final Color color;

  const MalayOrnamentDivider({
    super.key,
    this.color = const Color(0xFFD4A017),
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  color.withValues(alpha: 0.0),
                  color.withValues(alpha: 0.45),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Transform.rotate(
            angle: math.pi / 4,
            child: Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.75),
                borderRadius: BorderRadius.circular(1.5),
              ),
            ),
          ),
        ),
        Expanded(
          child: Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  color.withValues(alpha: 0.45),
                  color.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
