import 'dart:io';
import 'package:flutter/material.dart';
import '../../../../core/constants/radiology_constants.dart';
import '../../../../shared/models/xray_study_model.dart';
import '../../../physics_analyzer/domain/radiology_physics_engine.dart';

class PatientFormPage extends StatefulWidget {
  final CapturedXrayBundle? capturedBundle;
  final ValueChanged<XrayStudyRecord> onStudyConfirmed;
  final VoidCallback onGoToScanner;

  const PatientFormPage({
    required this.onGoToScanner,
    super.key,
    required this.capturedBundle,
    required this.onStudyConfirmed,
  });

  @override
  State<PatientFormPage> createState() => _PatientFormPageState();
}

class _PatientFormPageState extends State<PatientFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _idCtrl = TextEditingController();
  final _ageCtrl = TextEditingController();
  final _kvpCtrl = TextEditingController();
  final _masCtrl = TextEditingController();
  final _sidCtrl = TextEditingController();

  String _gender = 'M';
  late AnatomicalProtocol _selectedProtocol;
  DateTime? _lastSyncedCaptureTime;

  @override
  void initState() {
    super.initState();
    _selectedProtocol = RadiologyConstants.protocols.first;
    _applyAutoFill();
  }

  @override
  void didUpdateWidget(covariant PatientFormPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.capturedBundle != null &&
        widget.capturedBundle!.capturedAt != _lastSyncedCaptureTime) {
      _applyAutoFill();
    }
  }

  void _applyAutoFill() {
    final b = widget.capturedBundle;
    if (b == null) return;
    _lastSyncedCaptureTime = b.capturedAt;

    _selectedProtocol = RadiologyConstants.protocols.firstWhere(
      (p) => p.id == b.suggestedProtocolId,
      orElse: () => RadiologyConstants.protocols.first,
    );

    _idCtrl.text =
        b.patientId ?? 'PT-${DateTime.now().millisecondsSinceEpoch % 10000}';
    _ageCtrl.text = b.patientAge?.toString() ?? '25';
    if (b.patientGender != null) _gender = b.patientGender!;

    // تعبئة عوامل التعريض من الـ OCR أو من القيم القياسية للبروتوكول المكتشف
    _kvpCtrl.text = (b.extractedKvp ?? _selectedProtocol.optimalKvp).toString();
    _masCtrl.text = (b.extractedMas ?? _selectedProtocol.optimalMas).toString();
    _sidCtrl.text = (b.extractedSidCm ?? _selectedProtocol.standardSidCm)
        .round()
        .toString();
  }

  void _submitForm() {
    if (!_formKey.currentState!.validate() || widget.capturedBundle == null) {
      return;
    }

    final record = XrayStudyRecord(
      imagePath: widget.capturedBundle!.imagePath,
      patientNameOrId: _idCtrl.text.trim(),
      age: int.tryParse(_ageCtrl.text.trim()) ?? 25,
      gender: _gender,
      protocolId: _selectedProtocol.id,
      parameters: ExposureParameters(
        kvp: double.parse(_kvpCtrl.text.trim()),
        mas: double.parse(_masCtrl.text.trim()),
        sidCm: double.parse(_sidCtrl.text.trim()),
        oidCm: _selectedProtocol.typicalOidCm,
      ),
      exposureIndex: widget.capturedBundle!.exposureIndex,
      dapValue: widget.capturedBundle!.dapValue,
      createdAt: DateTime.now(),
    );

    widget.onStudyConfirmed(record);
  }

  @override
  void dispose() {
    _idCtrl.dispose();
    _ageCtrl.dispose();
    _kvpCtrl.dispose();
    _masCtrl.dispose();
    _sidCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bundle = widget.capturedBundle;
    if (bundle == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.add_a_photo_outlined,
              size: 60,
              color: Colors.amberAccent,
            ),
            const SizedBox(height: 14),
            const Text('التقط صورة الأشعة أولاً لملء الاستمارة تلقائياً'),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: widget.onGoToScanner,
              icon: const Icon(Icons.camera_alt),
              label: const Text('الذهاب للكاميرا'),
            ),
          ],
        ),
      );
    }

    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 1. معاينة الصورة المفرودة من التابة الأولى
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              height: 190,
              color: Colors.black,
              child: Image.file(File(bundle.imagePath), fit: BoxFit.contain),
            ),
          ),

          // 2. شارة المؤشرات الإضافية المستخرجة من الفيلم (EI / DAP) إن وجدت
          if (bundle.exposureIndex != null || bundle.dapValue != null) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                if (bundle.exposureIndex != null)
                  Chip(
                    avatar: const Icon(
                      Icons.auto_awesome,
                      size: 16,
                      color: Colors.greenAccent,
                    ),
                    label: Text('EI المستخرج: ${bundle.exposureIndex}'),
                  ),
                if (bundle.dapValue != null)
                  Chip(
                    avatar: const Icon(
                      Icons.radar,
                      size: 16,
                      color: Colors.cyanAccent,
                    ),
                    label: Text('DAP: ${bundle.dapValue} dGy·cm²'),
                  ),
              ],
            ),
          ],

          const SizedBox(height: 14),

          // 3. بيانات المريض
          Row(
            children: [
              Expanded(
                flex: 2,
                child: _buildField(
                  controller: _idCtrl,
                  label: 'رقم / اسم المريض',
                  isAutoExtracted: bundle.patientId != null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildField(
                  controller: _ageCtrl,
                  label: 'السن',
                  isNumber: true,
                  isAutoExtracted: bundle.patientAge != null,
                ),
              ),
              const SizedBox(width: 10),
              DropdownButton<String>(
                value: _gender,
                items: const [
                  DropdownMenuItem(value: 'M', child: Text('ذكر')),
                  DropdownMenuItem(value: 'F', child: Text('أنثى')),
                ],
                onChanged: (v) => setState(() => _gender = v ?? 'M'),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // 4. البروتوكول التشريحي المكتشف
          DropdownButtonFormField<AnatomicalProtocol>(
            isExpanded: true,
            key: ValueKey(_selectedProtocol.id),
            initialValue: _selectedProtocol,
            decoration: const InputDecoration(
              labelText: 'نوع الفحص / العضو (تم التحديد تلقائياً)',
              border: OutlineInputBorder(),
            ),
            items: RadiologyConstants.protocols
                .map(
                  (p) => DropdownMenuItem(
                    value: p,
                    child: Text(p.arabicName, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (val) {
              if (val != null) setState(() => _selectedProtocol = val);
            },
          ),

          const SizedBox(height: 14),
          const Text(
            'عوامل التعريض الإشعاعي (قابلة للتعديل قبل التحليل)',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),

          // 5. حقول kVp و mAs و SID
          Row(
            children: [
              Expanded(
                child: _buildField(
                  controller: _kvpCtrl,
                  label: 'kVp',
                  isNumber: true,
                  isAutoExtracted: bundle.extractedKvp != null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildField(
                  controller: _masCtrl,
                  label: 'mAs',
                  isNumber: true,
                  isAutoExtracted: bundle.extractedMas != null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildField(
                  controller: _sidCtrl,
                  label: 'SID (cm)',
                  isNumber: true,
                  isAutoExtracted: bundle.extractedSidCm != null,
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          FilledButton.icon(
            onPressed: _submitForm,
            icon: const Icon(Icons.science),
            label: const Text('تأكيد البيانات والانتقال للتحليل الفيزيائي'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    bool isNumber = false,
    bool isAutoExtracted = false,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: isNumber
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      validator: (v) => (v == null || v.trim().isEmpty) ? 'مطلوب' : null,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        suffixIcon: isAutoExtracted
            ? const Tooltip(
                message: 'تم استخراجه تلقائياً من الفيلم عبر OCR',
                child: Icon(
                  Icons.verified,
                  color: Colors.greenAccent,
                  size: 18,
                ),
              )
            : null,
      ),
    );
  }
}
