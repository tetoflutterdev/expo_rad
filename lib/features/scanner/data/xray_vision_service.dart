import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';
import 'package:camera/camera.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../domain/frame_analysis_result.dart';

class XrayVisionService {
  // تحليل إطار البث المباشر (أصفر أم أخضر)
  FrameAnalysisResult analyzeLiveFrame(
    CameraImage cameraImage,
    int sensorOrientation,
  ) {
    cv.Mat? grayMat;
    cv.Mat? rotatedMat;
    cv.Mat? resizedMat;
    cv.Mat? blurred;
    cv.Mat? edges;
    cv.Mat? laplacian;

    try {
      grayMat = _extractGrayPlane(cameraImage);
      rotatedMat = _rotateForDisplay(grayMat, sensorOrientation);

      // تصغير العرض لـ 480px لتسريع كشف الحواف في أقل من 5ms
      const int targetW = 480;
      final double scale = targetW / rotatedMat.cols;
      final int targetH = (rotatedMat.rows * scale).round();
      resizedMat = cv.resize(rotatedMat, (targetW, targetH));

      blurred = cv.gaussianBlur(resizedMat, (5, 5), 0);
      edges = cv.canny(blurred, 50, 150);

      final (contours, _) = cv.findContours(
        edges,
        cv.RETR_EXTERNAL,
        cv.CHAIN_APPROX_SIMPLE,
      );

      final double totalArea = (targetW * targetH).toDouble();
      List<cv.Point>? bestQuad;
      double maxArea = 0;

      for (final contour in contours) {
        final double area = cv.contourArea(contour);
        if (area < totalArea * 0.22) continue;

        final double peri = cv.arcLength(contour, true);
        final approx = cv.approxPolyDP(contour, 0.02 * peri, true);

        if (approx.length == 4 &&
            cv.isContourConvex(approx) &&
            area > maxArea) {
          maxArea = area;
          bestQuad = approx.toList();
        }
      }

      if (bestQuad == null) {
        return FrameAnalysisResult.searching();
      }

      // قياس حدة الصورة (Sharpness) عبر تباين لابلاس
      laplacian = cv.laplacian(resizedMat, cv.MatType.CV_64F);
      final (_, stdDev) = cv.meanStdDev(laplacian);
      final double sharpness = pow(stdDev.val[0], 2).toDouble();

      // تحويل النقاط إلى Offsets مطبعة ثم ترتيبها
      final rawOffsets = bestQuad
          .map((pt) => Offset(pt.x / targetW, pt.y / targetH))
          .toList();
      final ordered = _orderCorners(rawOffsets);

      final bool isAreaGood =
          maxArea >= (totalArea * 0.28) && maxArea <= (totalArea * 0.94);
      final bool isSharp = sharpness > 40.0;

      String hint = 'مثالي.. اثبت لالتقاط الأشعة تلقائياً';
      if (!isAreaGood) {
        hint = maxArea < (totalArea * 0.32)
            ? 'اقترب قليلاً من فيلم الأشعة'
            : 'ابتعد قليلاً لإظهار الحواف الأربع';
      } else if (!isSharp) {
        hint = 'ثبّت يدك، الصورة مهزوزة';
      }

      return FrameAnalysisResult(
        isQuadDetected: true,
        isIdealCondition: isAreaGood && isSharp,
        normalizedCorners: ordered,
        guidanceHint: hint,
        sharpnessScore: sharpness,
      );
    } catch (_) {
      return FrameAnalysisResult.searching();
    } finally {
      grayMat?.dispose();
      rotatedMat?.dispose();
      resizedMat?.dispose();
      blurred?.dispose();
      edges?.dispose();
      laplacian?.dispose();
    }
  }

  // فرد الصورة عالية الدقة وحفظها محلياً بدون تغيير قيم السطوع الفيزيائية
  Future<String> warpAndSaveHighRes({
    required String rawImagePath,
    required List<Offset> normalizedCorners,
  }) async {
    cv.Mat? src;
    cv.Mat? matrix;
    cv.Mat? warped;

    try {
      src = cv.imread(rawImagePath);
      final double w = src.cols.toDouble();
      final double h = src.rows.toDouble();

      final ordered = _orderCorners(normalizedCorners);
      final pts = ordered.map((o) => cv.Point2f(o.dx * w, o.dy * h)).toList();

      final double widthTop = _dist(pts[0], pts[1]);
      final double widthBottom = _dist(pts[3], pts[2]);
      final int outW = max(widthTop, widthBottom).round();

      final double heightLeft = _dist(pts[0], pts[3]);
      final double heightRight = _dist(pts[1], pts[2]);
      final int outH = max(heightLeft, heightRight).round();

      final srcVec = cv.VecPoint2f.fromList(pts);
      final dstVec = cv.VecPoint2f.fromList([
        cv.Point2f(0, 0),
        cv.Point2f(outW - 1.0, 0),
        cv.Point2f(outW - 1.0, outH - 1.0),
        cv.Point2f(0, outH - 1.0),
      ]);

      matrix = cv.getPerspectiveTransform2f(srcVec, dstVec);
      warped = cv.warpPerspective(src, matrix, (outW, outH));

      final dir = await getApplicationDocumentsDirectory();
      final outPath = p.join(
        dir.path,
        'xray_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      cv.imwrite(outPath, warped);

      // حذف الملف الخام المؤقت لتوفير المساحة
      final rawFile = File(rawImagePath);
      if (await rawFile.exists()) await rawFile.delete();

      return outPath;
    } finally {
      src?.dispose();
      matrix?.dispose();
      warped?.dispose();
    }
  }

  cv.Mat _extractGrayPlane(CameraImage image) {
    final plane = image.planes[0];
    final int width = image.width;
    final int height = image.height;
    final int stride = plane.bytesPerRow;

    if (stride == width) {
      return cv.Mat.fromList(height, width, cv.MatType.CV_8UC1, plane.bytes);
    }

    // إزالة الحشو الإضافي (Row Padding) إن وجد في مستشعر الكاميرا
    final Uint8List tightBytes = Uint8List(width * height);
    for (int row = 0; row < height; row++) {
      tightBytes.setRange(
        row * width,
        (row + 1) * width,
        plane.bytes,
        row * stride,
      );
    }
    return cv.Mat.fromList(height, width, cv.MatType.CV_8UC1, tightBytes);
  }

  cv.Mat _rotateForDisplay(cv.Mat src, int sensorOrientation) {
    switch (sensorOrientation) {
      case 90:
        return cv.rotate(src, cv.ROTATE_90_CLOCKWISE);
      case 180:
        return cv.rotate(src, cv.ROTATE_180);
      case 270:
        return cv.rotate(src, cv.ROTATE_90_COUNTERCLOCKWISE);
      default:
        return src.clone();
    }
  }

  // ترتيب الزوايا: [0] أعلى-يسار، [1] أعلى-يمين، [2] أسفل-يمين، [3] أسفل-يسار
  List<Offset> _orderCorners(List<Offset> pts) {
    final sortedBySum = List<Offset>.from(pts)
      ..sort((a, b) => (a.dx + a.dy).compareTo(b.dx + b.dy));
    final topLeft = sortedBySum.first;
    final bottomRight = sortedBySum.last;

    final remaining =
        pts.where((p) => p != topLeft && p != bottomRight).toList()
          ..sort((a, b) => (a.dy - a.dx).compareTo(b.dy - b.dx));
    final topRight = remaining.first;
    final bottomLeft = remaining.last;

    return [topLeft, topRight, bottomRight, bottomLeft];
  }

  double _dist(cv.Point2f a, cv.Point2f b) {
    return sqrt(pow(a.x - b.x, 2) + pow(a.y - b.y, 2));
  }
}
