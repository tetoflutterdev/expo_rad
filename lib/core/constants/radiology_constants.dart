class AnatomicalProtocol {
  final String id;
  final String arabicName;
  final String englishName;
  final double minKvp;
  final double maxKvp;
  final double optimalKvp;
  final double minMas;
  final double maxMas;
  final double optimalMas;
  final double standardSidCm;
  final double typicalOidCm;
  final String clinicalNote;

  const AnatomicalProtocol({
    required this.id,
    required this.arabicName,
    required this.englishName,
    required this.minKvp,
    required this.maxKvp,
    required this.optimalKvp,
    required this.minMas,
    required this.maxMas,
    required this.optimalMas,
    required this.standardSidCm,
    required this.typicalOidCm,
    required this.clinicalNote,
  });
}

class RadiologyConstants {
  // الأس الرياضي الدقيق المكافئ لقاعدة الـ 15%: ln(2) / ln(1.15) ≈ 4.959
  static const double kvpExposureExponent = 4.959;
  static const double kvpSkinDoseExponent = 2.0;

  static const List<AnatomicalProtocol> protocols = [
    AnatomicalProtocol(
      id: 'chest_pa',
      arabicName: 'صدر خلفي أمامي (Chest PA)',
      englishName: 'Chest PA',
      minKvp: 110,
      maxKvp: 125,
      optimalKvp: 115,
      minMas: 2.0,
      maxMas: 5.0,
      optimalMas: 3.2,
      standardSidCm: 180,
      typicalOidCm: 5,
      clinicalNote:
          'يُستخدم kVp مرتفع لاختراق الضلوع وإظهار نسيج الرئة، و SID = 180cm لتقليل تكبير القلب.',
    ),
    AnatomicalProtocol(
      id: 'extremity_hand',
      arabicName: 'اليد أو الرسغ (Hand / Wrist)',
      englishName: 'Hand / Wrist',
      minKvp: 50,
      maxKvp: 60,
      optimalKvp: 55,
      minMas: 1.5,
      maxMas: 3.2,
      optimalMas: 2.0,
      standardSidCm: 100,
      typicalOidCm: 1,
      clinicalNote:
          'يتطلب kVp منخفض للحصول على تباين عالٍ (Short Scale) يوضح تفاصيل العظام الدقيقة.',
    ),
    AnatomicalProtocol(
      id: 'extremity_knee',
      arabicName: 'الركبة أو الكاحل (Knee / Ankle)',
      englishName: 'Knee / Ankle',
      minKvp: 60,
      maxKvp: 70,
      optimalKvp: 65,
      minMas: 4.0,
      maxMas: 8.0,
      optimalMas: 6.0,
      standardSidCm: 100,
      typicalOidCm: 3,
      clinicalNote:
          'توازن بين اختراق المفصل والحفاظ على تباين حواف الغضاريف والعظام.',
    ),
    AnatomicalProtocol(
      id: 'abdomen_kub',
      arabicName: 'البطن والمسالك (Abdomen KUB)',
      englishName: 'Abdomen AP',
      minKvp: 75,
      maxKvp: 85,
      optimalKvp: 80,
      minMas: 20.0,
      maxMas: 40.0,
      optimalMas: 30.0,
      standardSidCm: 100,
      typicalOidCm: 8,
      clinicalNote:
          'kVp متوسط لإظهار الفروق الطفيفة في كثافة الأنسجة الرخوة والغازات.',
    ),
    AnatomicalProtocol(
      id: 'lumbar_spine',
      arabicName: 'الفقرات القطنية (Lumbar Spine)',
      englishName: 'Lumbar Spine AP',
      minKvp: 75,
      maxKvp: 85,
      optimalKvp: 80,
      minMas: 30.0,
      maxMas: 50.0,
      optimalMas: 40.0,
      standardSidCm: 100,
      typicalOidCm: 10,
      clinicalNote:
          'سُمك المنطقة مرتفع ويتطلب mAs كافٍ لتقليل التشويش الكمي (Quantum Mottle).',
    ),
    AnatomicalProtocol(
      id: 'skull_pa',
      arabicName: 'الجمجمة (Skull PA / Lat)',
      englishName: 'Skull',
      minKvp: 70,
      maxKvp: 80,
      optimalKvp: 75,
      minMas: 15.0,
      maxMas: 25.0,
      optimalMas: 20.0,
      standardSidCm: 100,
      typicalOidCm: 7,
      clinicalNote:
          'يحتاج اختراقاً عالياً لعظام القحف مع الحفاظ على تفاصيل الجيوب الأنفية.',
    ),
  ];
}
