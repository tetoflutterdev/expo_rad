import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import '../../shared/models/xray_study_model.dart';

class XrayOcrService {
  static Future<CapturedXrayBundle> extractFromImage(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);

    try {
      final recognized = await recognizer.processImage(inputImage);
      final text = recognized.text;

      final double? kvp = _extractKvp(text);
      final double? mas = _extractMas(text);
      final double? sid = _extractSid(text);
      final double? ei = _extractExposureIndex(text);
      final String? dap = _extractDap(text);
      final String? patientId = _extractPatientId(text);
      final (int? age, String? gender) = _extractAgeAndGender(text);
      final String protocolId = _detectProtocol(text);

      return CapturedXrayBundle(
        imagePath: imagePath,
        patientId: patientId,
        patientAge: age,
        patientGender: gender,
        extractedKvp: kvp,
        extractedMas: mas,
        extractedSidCm: sid,
        exposureIndex: ei,
        dapValue: dap,
        suggestedProtocolId: protocolId,
        rawOcrText: text,
        capturedAt: DateTime.now(),
      );
    } finally {
      await recognizer.close();
    }
  }

  /// يدعم: "kVp: 80" و "117 KV" ويتجاهل "kV:" الفارغة (باستخدام [ \t]* لمنع القفز للسطر التالي)
  static double? _extractKvp(String text) {
    final labelFirst = RegExp(
      r'\bkVp?\s*:[ \t]*(\d{2,3}(?:\.\d+)?)\b',
      caseSensitive: false,
    );
    final m1 = labelFirst.firstMatch(text);
    if (m1 != null) return double.tryParse(m1.group(1)!);

    final unitAfter = RegExp(
      r'\b(\d{2,3}(?:\.\d+)?)\s*kVp?\b',
      caseSensitive: false,
    );
    final m2 = unitAfter.firstMatch(text);
    if (m2 != null) return double.tryParse(m2.group(1)!);

    return null;
  }

  /// يدعم: "mAs: 1" و "2.5 mAs" ويتجاهل "microAs: 908" بفضل حدود الكلمة \b
  static double? _extractMas(String text) {
    final labelFirst = RegExp(
      r'\bmAs\s*:[ \t]*(\d+(?:\.\d+)?)\b',
      caseSensitive: false,
    );
    final m1 = labelFirst.firstMatch(text);
    if (m1 != null) return double.tryParse(m1.group(1)!);

    final unitAfter = RegExp(
      r'\b(\d+(?:\.\d+)?)\s*mAs\b',
      caseSensitive: false,
    );
    final m2 = unitAfter.firstMatch(text);
    if (m2 != null) return double.tryParse(m2.group(1)!);

    return null;
  }

  static double? _extractSid(String text) {
    final match = RegExp(
      r'\bSID\s*:?[ \t]*(\d{2,3})\s*(?:cm)?\b',
      caseSensitive: false,
    ).firstMatch(text);
    return match != null ? double.tryParse(match.group(1)!) : null;
  }

  static double? _extractExposureIndex(String text) {
    final match = RegExp(
      r'\bEI\s*:[ \t]*(\d+(?:\.\d+)?)\b',
      caseSensitive: false,
    ).firstMatch(text);
    return match != null ? double.tryParse(match.group(1)!) : null;
  }

  static String? _extractDap(String text) {
    final match = RegExp(
      r'\bDAP[^:\n]*:[ \t]*([0-9.E+-]+)\b',
      caseSensitive: false,
    ).firstMatch(text);
    return match?.group(1);
  }

  /// يدعم: "ID: PROV001824363367" أو "ATL - 1543"
  static String? _extractPatientId(String text) {
    final m1 = RegExp(
      r'\b(?:ID|MRN)\s*:[ \t]*([A-Z0-9-]{4,})\b',
      caseSensitive: false,
    ).firstMatch(text);
    if (m1 != null) return m1.group(1);

    final m2 = RegExp(r'\b([A-Z]{2,5}\s*-\s*\d{3,8})\b').firstMatch(text);
    if (m2 != null) return m2.group(1)?.replaceAll(' ', '');

    return null;
  }

  /// يدعم: "23 YRS / M" أو يحسب السن تلقائياً من "DOB: 15/08/2010" و "StDt: 14/04/2011"
  static (int?, String?) _extractAgeAndGender(String text) {
    final direct = RegExp(
      r'\b(\d{1,3})\s*(?:YRS?|Y)\s*/\s*([MF])\b',
      caseSensitive: false,
    ).firstMatch(text);
    if (direct != null) {
      return (int.tryParse(direct.group(1)!), direct.group(2)!.toUpperCase());
    }

    final dobMatch = RegExp(
      r'\bDOB\s*:[ \t]*(\d{2})/(\d{2})/(\d{4})\b',
      caseSensitive: false,
    ).firstMatch(text);
    if (dobMatch != null) {
      final dob = DateTime(
        int.parse(dobMatch.group(3)!),
        int.parse(dobMatch.group(2)!),
        int.parse(dobMatch.group(1)!),
      );
      DateTime refDate = DateTime.now();
      final stDtMatch = RegExp(
        r'\bStDt\s*:[ \t]*(\d{2})/(\d{2})/(\d{4})\b',
        caseSensitive: false,
      ).firstMatch(text);
      if (stDtMatch != null) {
        refDate = DateTime(
          int.parse(stDtMatch.group(3)!),
          int.parse(stDtMatch.group(2)!),
          int.parse(stDtMatch.group(1)!),
        );
      }
      final years = (refDate.difference(dob).inDays / 365.25).floor();
      return (years >= 0 ? years : 0, null);
    }

    return (null, null);
  }

  static String _detectProtocol(String text) {
    final lower = text.toLowerCase();
    if (lower.contains('chest') ||
        lower.contains('thorax') ||
        lower.contains('lung')) {
      return 'chest_pa';
    }
    if (lower.contains('hand') || lower.contains('wrist')) {
      return 'extremity_hand';
    }
    if (lower.contains('knee') || lower.contains('ankle')) {
      return 'extremity_knee';
    }
    if (lower.contains('abdomen') || lower.contains('kub')) {
      return 'abdomen_kub';
    }
    if (lower.contains('lumbar') || lower.contains('spine')) {
      return 'lumbar_spine';
    }
    if (lower.contains('skull')) return 'skull_pa';
    return 'chest_pa'; // الافتراضي في حال عدم وجود نص تشريحي
  }
}
