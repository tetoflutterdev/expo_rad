import 'dart:io';
import 'package:flutter/material.dart';
import '../../../../core/constants/radiology_constants.dart';
import '../../../../core/database/local_db_service.dart';
import '../../../../shared/models/xray_study_model.dart';

class ArchivePage extends StatefulWidget {
  final int refreshTrigger;
  final VoidCallback onGoToScanner;
  final ValueChanged<XrayStudyRecord> onLoadStudyToAnalyzer;

  const ArchivePage({
    super.key,
    required this.refreshTrigger,
    required this.onGoToScanner,
    required this.onLoadStudyToAnalyzer,
  });

  @override
  State<ArchivePage> createState() => _ArchivePageState();
}

class _ArchivePageState extends State<ArchivePage> {
  List<PatientSummary> _patients = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadPatients();
  }

  @override
  void didUpdateWidget(covariant ArchivePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshTrigger != oldWidget.refreshTrigger) {
      _loadPatients();
    }
  }

  Future<void> _loadPatients() async {
    setState(() => _loading = true);
    final list = await LocalDbService.instance.getPatientsList();
    if (!mounted) return;
    setState(() {
      _patients = list;
      _loading = false;
    });
  }

  void _openPatientComparison(PatientSummary patient) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PatientPeriodicComparisonView(
          patient: patient,
          onLoadToAnalyzer: (study) {
            Navigator.of(context).pop();
            widget.onLoadStudyToAnalyzer(study);
          },
        ),
      ),
    );
    _loadPatients();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_patients.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.folder_shared_outlined,
                size: 64,
                color: Colors.cyanAccent,
              ),
              const SizedBox(height: 16),
              const Text(
                'الأرشيف المحلي فارغ حالياً\nاحفظ أول حالة من التابة الثانية لبدء التتبع الدوري للمرضى',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, height: 1.5),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: widget.onGoToScanner,
                icon: const Icon(Icons.camera_alt),
                label: const Text('التقاط أول أشعة'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadPatients,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _patients.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final p = _patients[index];
          final bool hasMultiple = p.visitCount > 1;
          final dateStr =
              '${p.lastVisitAt.year}-${p.lastVisitAt.month.toString().padLeft(2, '0')}-${p.lastVisitAt.day.toString().padLeft(2, '0')}';

          return Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(12),
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 54,
                  height: 54,
                  child: File(p.latestImagePath).existsSync()
                      ? Image.file(File(p.latestImagePath), fit: BoxFit.cover)
                      : const Icon(Icons.broken_image),
                ),
              ),
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      p.displayName,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color:
                          (hasMultiple ? Colors.greenAccent : Colors.cyanAccent)
                              .withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      hasMultiple
                          ? '${p.visitCount} زيارات (مقارنة)'
                          : 'زيارة واحدة',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: hasMultiple
                            ? Colors.greenAccent
                            : Colors.cyanAccent,
                      ),
                    ),
                  ),
                ],
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'السن: ${p.age} | النوع: ${p.gender == 'M' ? 'ذكر' : 'أنثى'} • آخر زيارة: $dateStr',
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _openPatientComparison(p),
            ),
          );
        },
      ),
    );
  }
}

/// شاشة الخط الزمني والمقارنة الدورية بين زيارتين لنفس المريض
class PatientPeriodicComparisonView extends StatefulWidget {
  final PatientSummary patient;
  final ValueChanged<XrayStudyRecord> onLoadToAnalyzer;

  const PatientPeriodicComparisonView({
    super.key,
    required this.patient,
    required this.onLoadToAnalyzer,
  });

  @override
  State<PatientPeriodicComparisonView> createState() =>
      _PatientPeriodicComparisonViewState();
}

class _PatientPeriodicComparisonViewState
    extends State<PatientPeriodicComparisonView> {
  List<XrayStudyRecord> _visits = [];
  XrayStudyRecord? _visitA; // الزيارة الأحدث افتراضياً
  XrayStudyRecord? _visitB; // الزيارة السابقة افتراضياً
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadTimeline();
  }

  Future<void> _loadTimeline() async {
    final timeline = await LocalDbService.instance.getPatientTimeline(
      widget.patient.patientKey,
    );
    if (!mounted) return;
    setState(() {
      _visits = timeline;
      _visitA = timeline.isNotEmpty ? timeline[0] : null;
      _visitB = timeline.length > 1 ? timeline[1] : null;
      _loading = false;
    });
  }

  String _formatDate(DateTime dt) {
    return '${dt.year}/${dt.month.toString().padLeft(2, '0')}/${dt.day.toString().padLeft(2, '0')} '
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('سجل المريض: ${widget.patient.displayName}')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_visits.length >= 2 && _visitA != null && _visitB != null)
                  _buildComparisonSection(_visitB!, _visitA!)
                else
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: const [
                          Icon(Icons.info_outline, color: Colors.amberAccent),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'توجد زيارة واحدة فقط لهذا المريض. عند تصوير زيارة ثانية بنفس رقم المريض ستُفعّل المقارنة الدورية تلقائياً.',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 18),
                Text(
                  'الخط الزمني للزيارات (${_visits.length})',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 10),
                ..._visits.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final v = entry.value;
                  final proto = RadiologyConstants.protocols.firstWhere(
                    (p) => p.id == v.protocolId,
                    orElse: () => RadiologyConstants.protocols.first,
                  );

                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: CircleAvatar(
                        child: Text('#${_visits.length - idx}'),
                      ),
                      title: Text(
                        '${proto.englishName} • ${_formatDate(v.createdAt)}',
                      ),
                      subtitle: Text(
                        '${v.parameters.kvp.round()} kVp | ${v.parameters.mas} mAs | SID ${v.parameters.sidCm.round()} cm'
                        '${v.meanBrightness != null ? ' | سطوع: ${v.meanBrightness!.round()}' : ''}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'فتح في المحلل الفيزيائي',
                            icon: const Icon(
                              Icons.science,
                              color: Colors.cyanAccent,
                            ),
                            onPressed: () => widget.onLoadToAnalyzer(v),
                          ),
                          if (v.id != null)
                            IconButton(
                              tooltip: 'حذف الزيارة',
                              icon: const Icon(
                                Icons.delete_outline,
                                color: Colors.redAccent,
                              ),
                              onPressed: () async {
                                await LocalDbService.instance.deleteStudy(
                                  v.id!,
                                );
                                _loadTimeline();
                              },
                            ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
    );
  }

  Widget _buildComparisonSection(XrayStudyRecord v1, XrayStudyRecord v2) {
    final report = LocalDbService.compareVisits(first: v1, second: v2);
    final doseChangePct =
        (report.physicsShift.relativePatientSkinDose - 1.0) * 100;
    final expChangePct =
        (report.physicsShift.relativeReceptorExposure - 1.0) * 100;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.cyanAccent.withValues(alpha: 0.45)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'المقارنة الدورية بين زيارتين',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                Chip(label: Text('الفاصل: ${report.daysBetween} يوم')),
              ],
            ),
            const SizedBox(height: 10),
            // اختيار الزيارتين للمقارنة
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<XrayStudyRecord>(
                    initialValue: _visitB,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'الزيارة المرجعية (قبل)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: _visits
                        .map(
                          (v) => DropdownMenuItem(
                            value: v,
                            child: Text(
                              _formatDate(v.createdAt),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _visitB = val);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<XrayStudyRecord>(
                    initialValue: _visitA,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'زيارة المتابعة (بعد)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: _visits
                        .map(
                          (v) => DropdownMenuItem(
                            value: v,
                            child: Text(
                              _formatDate(v.createdAt),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _visitA = val);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // عرض الصورتين جنباً إلى جنب
            Row(
              children: [
                Expanded(child: _visitImageBox('قبل', report.olderVisit)),
                const SizedBox(width: 8),
                Expanded(child: _visitImageBox('بعد', report.newerVisit)),
              ],
            ),
            const Divider(height: 22),
            // ملخص الفروقات الفيزيائية
            Text(
              '• فرق الجهد (Δ kVp): ${_signed(report.kvpDelta)} kVp  |  فرق الكمية (Δ mAs): ${_signed(report.masDelta, decimals: 1)} mAs',
            ),
            const SizedBox(height: 6),
            Text(
              '• التغير في جرعة المريض (ESD): ${_signed(doseChangePct)}%  |  تغير تعريض الصورة: ${_signed(expChangePct)}%',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: doseChangePct <= 0
                    ? Colors.greenAccent
                    : Colors.amberAccent,
              ),
            ),
            if (report.brightnessDelta != null) ...[
              const SizedBox(height: 6),
              Text(
                '• فرق كثافة/سطوع الصورة: ${_signed(report.brightnessDelta!)} درجة رمادي',
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _visitImageBox(String tag, XrayStudyRecord visit) {
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 140,
            width: double.infinity,
            color: Colors.black,
            child: File(visit.imagePath).existsSync()
                ? Image.file(File(visit.imagePath), fit: BoxFit.contain)
                : const Icon(Icons.broken_image),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '$tag: ${visit.parameters.kvp.round()} kVp / ${visit.parameters.mas} mAs',
          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  String _signed(double val, {int decimals = 0}) {
    final formatted = val.toStringAsFixed(decimals);
    return val > 0 ? '+$formatted' : formatted;
  }
}
