import 'dart:ui';

class FrameAnalysisResult {
  final bool isQuadDetected;
  final bool isIdealCondition; // true = أخضر، false = أصفر
  final List<Offset> normalizedCorners; // 4 زوايا مرتبة (0.0 .. 1.0)
  final String guidanceHint;
  final double sharpnessScore;

  const FrameAnalysisResult({
    required this.isQuadDetected,
    required this.isIdealCondition,
    required this.normalizedCorners,
    required this.guidanceHint,
    required this.sharpnessScore,
  });

  factory FrameAnalysisResult.searching() {
    return const FrameAnalysisResult(
      isQuadDetected: false,
      isIdealCondition: false,
      normalizedCorners: [],
      guidanceHint: 'وجّه الكاميرا نحو إطار الأشعة بالكامل',
      sharpnessScore: 0.0,
    );
  }
}
