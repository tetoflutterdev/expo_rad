import 'package:flutter/material.dart';
import '../../../../core/constants/radiology_constants.dart';
import '../../../../shared/models/xray_study_model.dart';
import '../../domain/radiology_physics_engine.dart';

class StudySourceBanner extends StatelessWidget {
  final CapturedXrayBundle? bundle;
  final XrayStudyRecord? confirmedStudy;
  final ExposureParameters baseline;
  final AnatomicalProtocol selectedProtocol;
  final ValueChanged<AnatomicalProtocol> onProtocolChanged;

  const StudySourceBanner({
    super.key,
    required this.bundle,
    required this.confirmedStudy,
    required this.baseline,
    required this.selectedProtocol,
    required this.onProtocolChanged,
  });

  @override
  Widget build(BuildContext context) {
    final bool hasLiveScan = confirmedStudy != null || bundle != null;
    final bool isConfirmed = confirmedStudy != null;
    final bool hasOcrParams =
        bundle?.extractedKvp != null || bundle?.extractedMas != null;

    final String sourceTitle;
    final Color badgeColor;
    final IconData badgeIcon;

    if (isConfirmed) {
      sourceTitle =
          'مرتبط بالاستمارة المؤكدة: ${confirmedStudy!.patientNameOrId}';
      badgeColor = Colors.greenAccent;
      badgeIcon = Icons.verified;
    } else if (bundle != null) {
      sourceTitle = hasOcrParams
          ? 'بيانات مسحوبة تلقائياً من الأشعة (OCR Live)'
          : 'أشعة ملتقطة (استكمال القيم الفارغة من البروتوكول)';
      badgeColor = Colors.cyanAccent;
      badgeIcon = Icons.document_scanner;
    } else {
      sourceTitle = 'وضع المحاكاة الحرة (التقط أشعة لربط البيانات تلقائياً)';
      badgeColor = Colors.amberAccent;
      badgeIcon = Icons.tune;
    }

    final double? ei = confirmedStudy?.exposureIndex ?? bundle?.exposureIndex;
    final String? dap = confirmedStudy?.dapValue ?? bundle?.dapValue;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: badgeColor.withValues(alpha: 0.45)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(badgeIcon, color: badgeColor, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    sourceTitle,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: badgeColor,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            if (hasLiveScan) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _infoChip(
                    'المرجع الفعلي: ${baseline.kvp.round()} kVp | ${baseline.mas} mAs \vert{}${baseline.sidCm.round()} cm',
                  ),
                  if (ei != null) _infoChip('EI: $ei'),
                  if (dap != null) _infoChip('DAP: $dap'),
                ],
              ),
            ],
            const SizedBox(height: 12),
            DropdownButtonFormField<AnatomicalProtocol>(
              isExpanded: true,
              key: ValueKey(selectedProtocol.id),
              initialValue: selectedProtocol,
              decoration: const InputDecoration(
                labelText: 'البروتوكول التشريحي المرجعي',
                border: OutlineInputBorder(),
                isDense: true,
                prefixIcon: Icon(Icons.accessibility_new),
              ),
              items: RadiologyConstants.protocols
                  .map(
                    (p) => DropdownMenuItem(
                      value: p,
                      child: Text(
                        p.arabicName,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (val) {
                if (val != null) onProtocolChanged(val);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(label, style: const TextStyle(fontSize: 12)),
    );
  }
}
