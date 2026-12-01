import '../../features/physics_analyzer/domain/radiology_physics_engine.dart';

/// حزمة البيانات الخارجة من التابة الأولى (الصورة المفرودة + نتائج الـ OCR)
class CapturedXrayBundle {
  final String imagePath;
  final String? patientId;
  final int? patientAge;
  final String? patientGender; // 'M' أو 'F'
  final double? extractedKvp;
  final double? extractedMas;
  final double? extractedSidCm;
  final double? exposureIndex; // EI
  final String? dapValue; // DAP
  final String suggestedProtocolId;
  final String rawOcrText;
  final DateTime capturedAt;

  const CapturedXrayBundle({
    required this.imagePath,
    this.patientId,
    this.patientAge,
    this.patientGender,
    this.extractedKvp,
    this.extractedMas,
    this.extractedSidCm,
    this.exposureIndex,
    this.dapValue,
    required this.suggestedProtocolId,
    required this.rawOcrText,
    required this.capturedAt,
  });
}

class XrayStudyRecord {
  final int? id; // <-- أضف السطر ده
  final String imagePath;
  final String patientNameOrId;
  final int age;
  final String gender;
  final String protocolId;
  final ExposureParameters parameters;
  final double? exposureIndex;
  final String? dapValue;
  final double? meanBrightness; // <-- أضف السطر ده
  final DateTime createdAt;

  const XrayStudyRecord({
    this.id, // <-- أضف ده
    required this.imagePath,
    required this.patientNameOrId,
    required this.age,
    required this.gender,
    required this.protocolId,
    required this.parameters,
    this.exposureIndex,
    this.dapValue,
    this.meanBrightness, // <-- أضف ده
    required this.createdAt,
  });

  Map<String, dynamic> toSqliteMap(String normalizedPatientKey) {
    return {
      if (id != null) 'id': id,
      'patient_key': normalizedPatientKey,
      'image_path': imagePath,
      'protocol_id': protocolId,
      'kvp': parameters.kvp,
      'mas': parameters.mas,
      'sid_cm': parameters.sidCm,
      'oid_cm': parameters.oidCm,
      'exposure_index': exposureIndex,
      'dap_value': dapValue,
      'mean_brightness': meanBrightness,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory XrayStudyRecord.fromJoinedMap(Map<String, dynamic> map) {
    return XrayStudyRecord(
      id: map['id'] as int?,
      imagePath: map['image_path'] as String,
      patientNameOrId: map['display_name'] as String,
      age: map['age'] as int,
      gender: map['gender'] as String,
      protocolId: map['protocol_id'] as String,
      parameters: ExposureParameters(
        kvp: (map['kvp'] as num).toDouble(),
        mas: (map['mas'] as num).toDouble(),
        sidCm: (map['sid_cm'] as num).toDouble(),
        oidCm: (map['oid_cm'] as num?)?.toDouble() ?? 5.0,
      ),
      exposureIndex: (map['exposure_index'] as num?)?.toDouble(),
      dapValue: map['dap_value'] as String?,
      meanBrightness: (map['mean_brightness'] as num?)?.toDouble(),
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}
