import 'package:flutter/material.dart';
import '../../domain/frame_analysis_result.dart';

class QuadOverlayPainter extends CustomPainter {
  final FrameAnalysisResult result;
  final double stabilityProgress; // 0.0 -> 1.0

  QuadOverlayPainter({required this.result, required this.stabilityProgress});

  @override
  void paint(Canvas canvas, Size size) {
    final Color activeColor = result.isIdealCondition
        ? Colors.greenAccent
        : Colors.amberAccent;

    // إذا لم يتم رصد إطار بعد، ارسم مربع توجيه مركزي متقطع باللون الأصفر
    if (!result.isQuadDetected || result.normalizedCorners.length != 4) {
      _drawDefaultGuide(canvas, size);
      return;
    }

    final points = result.normalizedCorners
        .map((o) => Offset(o.dx * size.width, o.dy * size.height))
        .toList();

    final path = Path()..addPolygon(points, true);

    // تعبئة شفافة خفيفة داخل إطار الأشعة
    final fillPaint = Paint()
      ..color = activeColor.withValues(
        alpha: result.isIdealCondition ? 0.18 : 0.08,
      )
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, fillPaint);

    // حدود المربع الأساسية
    final borderPaint = Paint()
      ..color = activeColor
      ..strokeWidth = result.isIdealCondition ? 4.0 : 2.5
      ..style = PaintingStyle.stroke;
    canvas.drawPath(path, borderPaint);

    // دوائر بارزة عند الزوايا الأربع
    final cornerPaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.fill;
    for (final pt in points) {
      canvas.drawCircle(pt, 7.0, cornerPaint);
    }

    // شريط تقدم الثبات أعلى الشاشة عند تحول الإطار للأخضر
    if (result.isIdealCondition && stabilityProgress > 0) {
      final barPaint = Paint()
        ..color = Colors.greenAccent
        ..strokeWidth = 6.0
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(size.width * 0.2, 24),
        Offset(size.width * (0.2 + 0.6 * stabilityProgress), 24),
        barPaint,
      );
    }
  }

  void _drawDefaultGuide(Canvas canvas, Size size) {
    final rect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: size.width * 0.78,
      height: size.height * 0.58,
    );
    final paint = Paint()
      ..color = Colors.amberAccent.withValues(alpha: 0.7)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(12)),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant QuadOverlayPainter oldDelegate) {
    return oldDelegate.result != result ||
        oldDelegate.stabilityProgress != stabilityProgress;
  }
}
