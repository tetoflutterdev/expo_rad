import 'dart:io';
import 'dart:math';
import 'package:opencv_dart/opencv_dart.dart' as cv;
import '../../../core/constants/radiology_constants.dart';

class ExposureParameters {
  final double kvp;
  final double mas;
  final double sidCm;
  final double oidCm;
  final double focalSpotMm;

  const ExposureParameters({
    required this.kvp,
    required this.mas,
    required this.sidCm,
    this.oidCm = 5.0,
    this.focalSpotMm = 0.6,
  });

  ExposureParameters copyWith({
    double? kvp,
    double? mas,
    double? sidCm,
    double? oidCm,
    double? focalSpotMm,
  }) {
    return ExposureParameters(
      kvp: kvp ?? this.kvp,
      mas: mas ?? this.mas,
      sidCm: sidCm ?? this.sidCm,
      oidCm: oidCm ?? this.oidCm,
      focalSpotMm: focalSpotMm ?? this.focalSpotMm,
    );
  }
}

class PhysicsSimulationResult {
  final double relativeReceptorExposure; // 1.0 = تعريض مطابق للأصل
  final double relativePatientSkinDose; // 1.0 = جرعة مطابقة للأصل
  final double magnificationFactor; // معامل التكبير الهندسي (M)
  final double geometricUnsharpnessMm; // عدم الوضوح الهندسي بالمليمتر (Ug)
  final double compensatedMasForDistance; // mAs المطلوب لتعويض تغيير SID
  final double compensatedMasFor15PercentRule; // mAs المطلوب لتعويض تغيير kVp
  final String contrastEffect;
  final String noiseEffect;
  final List<String> clinicalRecommendations;

  const PhysicsSimulationResult({
    required this.relativeReceptorExposure,
    required this.relativePatientSkinDose,
    required this.magnificationFactor,
    required this.geometricUnsharpnessMm,
    required this.compensatedMasForDistance,
    required this.compensatedMasFor15PercentRule,
    required this.contrastEffect,
    required this.noiseEffect,
    required this.clinicalRecommendations,
  });
}

enum ImageExposureStatus { underExposed, optimal, overExposed }

class ImageHistogramReport {
  final ImageExposureStatus status;
  final double meanBrightness; // 0 .. 255
  final double contrastStdDev;
  final double darkClippedPercent;
  final double brightClippedPercent;
  final String summary;

  const ImageHistogramReport({
    required this.status,
    required this.meanBrightness,
    required this.contrastStdDev,
    required this.darkClippedPercent,
    required this.brightClippedPercent,
    required this.summary,
  });
}

class RadiologyPhysicsEngine {
  /// محاكاة تأثير تغيير عوامل التعريض مقارنة بالقيم المرجعية أو الأولية
  static PhysicsSimulationResult simulate({
    required ExposureParameters baseline,
    required ExposureParameters current,
    required AnatomicalProtocol protocol,
  }) {
    // 1. معامل تغير التعريض على المستقبل (EI_rel)
    final double masRatio = current.mas / baseline.mas;
    final double kvpExposureRatio = pow(
      current.kvp / baseline.kvp,
      RadiologyConstants.kvpExposureExponent,
    ).toDouble();
    final double distanceInverseSquareRatio = pow(
      baseline.sidCm / current.sidCm,
      2,
    ).toDouble();

    final double receptorExposure =
        masRatio * kvpExposureRatio * distanceInverseSquareRatio;

    // 2. معامل تغير جرعة الجلد للمريض (ESD_rel)
    final double kvpDoseRatio = pow(
      current.kvp / baseline.kvp,
      RadiologyConstants.kvpSkinDoseExponent,
    ).toDouble();
    final double patientDose =
        masRatio * kvpDoseRatio * distanceInverseSquareRatio;

    // 3. التكبير الهندسي وعدم الوضوح (Geometric Magnification & Penumbra)
    final double safeSid = max(current.sidCm, current.oidCm + 5.0);
    final double sod = safeSid - current.oidCm;
    final double magnification = safeSid / sod;
    final double unsharpnessMm = current.focalSpotMm * (magnification - 1.0);

    // 4. حسابات التعويض التلقائي للحفاظ على ثبات التعريض (mAs Compensation)
    final double compensatedMasDistance =
        baseline.mas * pow(current.sidCm / baseline.sidCm, 2);
    final double compensatedMasKvp = baseline.mas / kvpExposureRatio;

    // 5. تحليل التباين والتشويش بناءً على التغير الفيزيائي
    final double kvpDiff = current.kvp - baseline.kvp;
    final String contrastEffect;
    if (kvpDiff > 4) {
      contrastEffect =
          'انخفاض التباين (Long Gray Scale) بسبب زيادة تشتت كومبتون';
    } else if (kvpDiff < -4) {
      contrastEffect =
          'ارتفاع التباين (Short Gray Scale) لسيادة الامتصاص الكهروضوئي';
    } else {
      contrastEffect = 'تباين مستقر مقارب للحالة المرجعية';
    }

    final String noiseEffect;
    if (receptorExposure < 0.70) {
      noiseEffect =
          'ارتفاع التشويش الكمي (Quantum Mottle) لنقص الفوتونات الواصلة';
    } else if (receptorExposure > 1.45) {
      noiseEffect = 'تشويش منخفض جداً، لكن يوجد خطر تشبع الصورة (Saturation)';
    } else {
      noiseEffect = 'نسبة إشارة إلى تشويش (SNR) ضمن النطاق التشخيصي الآمن';
    }

    // 6. توليد التوصيات الإكلينيكية مقارنة بالبروتوكول القياسي للعضو
    final List<String> recommendations = [];

    if (current.kvp < protocol.minKvp) {
      recommendations.add(
        'الجهد (${current.kvp.round()} kVp) أقل من الحد الأدنى لفحص ${protocol.englishName} (${protocol.minKvp.round()}–${protocol.maxKvp.round()} kVp)؛ قد يسبب ضعف اختراق الأنسجة.',
      );
    } else if (current.kvp > protocol.maxKvp) {
      recommendations.add(
        'الجهد (${current.kvp.round()} kVp) أعلى من الموصى به؛ سيؤدي لبهتان التباين الإشعاعي.',
      );
    }

    if (current.mas < protocol.minMas) {
      recommendations.add(
        'كمية الإشعاع (${current.mas.toStringAsFixed(1)} mAs) منخفضة؛ ارفعها نحو ${protocol.optimalMas} mAs لتجنب تحبب الصورة.',
      );
    } else if (current.mas > protocol.maxMas) {
      recommendations.add(
        'كمية الإشعاع (${current.mas.toStringAsFixed(1)} mAs) مرتفعة وتزيد الجرعة على المريض دون فائدة تشخيصية.',
      );
    }

    if ((current.sidCm - protocol.standardSidCm).abs() >= 15) {
      recommendations.add(
        'المسافة القياسية لهذا الفحص هي ${protocol.standardSidCm.round()} cm؛ المسافة الحالية (${current.sidCm.round()} cm) تغيّر التكبير والشدة.',
      );
    }

    if (magnification > 1.15) {
      recommendations.add(
        'معامل التكبير مرتفع (${magnification.toStringAsFixed(2)}x)؛ قرّب العضو من المستقبل لتقليل OID.',
      );
    }

    if (recommendations.isEmpty) {
      recommendations.add(
        'العوامل الفيزيائية متوافقة تماماً مع البروتوكول القياسي وتحقق معادلة ALARA.',
      );
    }

    return PhysicsSimulationResult(
      relativeReceptorExposure: receptorExposure,
      relativePatientSkinDose: patientDose,
      magnificationFactor: magnification,
      geometricUnsharpnessMm: unsharpnessMm,
      compensatedMasForDistance: compensatedMasDistance,
      compensatedMasFor15PercentRule: compensatedMasKvp,
      contrastEffect: contrastEffect,
      noiseEffect: noiseEffect,
      clinicalRecommendations: recommendations,
    );
  }

  /// تحليل توزيع مستويات الإضاءة (Histogram) لصورة الأشعة الملتقطة
  static ImageHistogramReport? analyzeImageExposure(String? imagePath) {
    if (imagePath == null || !File(imagePath).existsSync()) return null;

    cv.Mat? gray;
    cv.Mat? darkMask;
    cv.Mat? brightMask;

    try {
      gray = cv.imread(imagePath, flags: cv.IMREAD_GRAYSCALE);
      if (gray.isEmpty) return null;

      final (meanScalar, stdScalar) = cv.meanStdDev(gray);
      final double meanVal = meanScalar.val[0];
      final double stdVal = stdScalar.val[0];
      final double totalPixels = (gray.rows * gray.cols).toDouble();

      (_, darkMask) = cv.threshold(gray, 20, 255, cv.THRESH_BINARY_INV);
      (_, brightMask) = cv.threshold(gray, 235, 255, cv.THRESH_BINARY);

      final double darkPct = (cv.countNonZero(darkMask) / totalPixels) * 100.0;
      final double brightPct =
          (cv.countNonZero(brightMask) / totalPixels) * 100.0;

      if (meanVal < 75 || darkPct > 45.0) {
        return ImageHistogramReport(
          status: ImageExposureStatus.underExposed,
          meanBrightness: meanVal,
          contrastStdDev: stdVal,
          darkClippedPercent: darkPct,
          brightClippedPercent: brightPct,
          summary:
              'مؤشر بصري: الصورة تميل لنقص التعريض (داكنة/عالية الكثافة) — يُنصح بزيادة kVp بنسبة 15% أو رفع mAs.',
        );
      } else if (meanVal > 185 || brightPct > 35.0) {
        return ImageHistogramReport(
          status: ImageExposureStatus.overExposed,
          meanBrightness: meanVal,
          contrastStdDev: stdVal,
          darkClippedPercent: darkPct,
          brightClippedPercent: brightPct,
          summary:
              'مؤشر بصري: الصورة تميل لزيادة التعريض أو سطوع الإضاءة الخلفية — يُنصح بخفض mAs للنصف.',
        );
      }

      return ImageHistogramReport(
        status: ImageExposureStatus.optimal,
        meanBrightness: meanVal,
        contrastStdDev: stdVal,
        darkClippedPercent: darkPct,
        brightClippedPercent: brightPct,
        summary:
            'مؤشر بصري: توزيع درجات الرمادي متوازن ويحافظ على تفاصيل الأنسجة والعظام.',
      );
    } finally {
      gray?.dispose();
      darkMask?.dispose();
      brightMask?.dispose();
    }
  }
}
