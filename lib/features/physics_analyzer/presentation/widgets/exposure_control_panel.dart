import 'package:flutter/material.dart';
import '../../../../core/constants/radiology_constants.dart';
import '../../domain/radiology_physics_engine.dart';

class ExposureControlPanel extends StatelessWidget {
  final ExposureParameters baseline;
  final ExposureParameters current;
  final AnatomicalProtocol protocol;
  final PhysicsSimulationResult simulation;
  final ValueChanged<ExposureParameters> onChanged;
  final VoidCallback onApply15PercentRule;
  final VoidCallback onRestoreScanBaseline;

  const ExposureControlPanel({
    super.key,
    required this.baseline,
    required this.current,
    required this.protocol,
    required this.simulation,
    required this.onChanged,
    required this.onApply15PercentRule,
    required this.onRestoreScanBaseline,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: onApply15PercentRule,
                icon: const Icon(Icons.bolt),
                label: const Text('قاعدة +15% kVp'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: onRestoreScanBaseline,
                icon: const Icon(Icons.settings_backup_restore),
                label: Text(
                  'قيم الأشعة (${baseline.kvp.round()}/${baseline.mas})',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _buildSliderCard(
          title: 'جهد الأنبوب (kVp)',
          subtitle:
              'الأصلي: ${baseline.kvp.round()} kVp | القياسي: ${protocol.minKvp.round()}–${protocol.maxKvp.round()} kVp',
          value: current.kvp.clamp(40, 140),
          min: 40,
          max: 140,
          divisions: 100,
          unit: 'kVp',
          onChanged: (v) => onChanged(current.copyWith(kvp: v)),
        ),
        _buildSliderCard(
          title: 'كمية الإشعاع (mAs)',
          subtitle:
              'الأصلي: ${baseline.mas} mAs | تعويض المسافة: ${simulation.compensatedMasForDistance.toStringAsFixed(1)} mAs',
          value: current.mas.clamp(0.5, 80.0),
          min: 0.5,
          max: 80.0,
          divisions: 159,
          unit: 'mAs',
          onChanged: (v) => onChanged(current.copyWith(mas: v)),
        ),
        _buildSliderCard(
          title: 'مسافة المصدر للمستقبل (SID)',
          subtitle:
              'الأصلي: ${baseline.sidCm.round()} cm | القياسي: ${protocol.standardSidCm.round()} cm',
          value: current.sidCm.clamp(70, 200),
          min: 70,
          max: 200,
          divisions: 130,
          unit: 'cm',
          onChanged: (v) => onChanged(current.copyWith(sidCm: v)),
        ),
        _buildSliderCard(
          title: 'بُعد العضو عن المستقبل (OID)',
          subtitle:
              'عدم الوضوح الهندسي (Ug): ${simulation.geometricUnsharpnessMm.toStringAsFixed(3)} mm',
          value: current.oidCm.clamp(0, 30),
          min: 0,
          max: 30,
          divisions: 30,
          unit: 'cm',
          onChanged: (v) => onChanged(current.copyWith(oidCm: v)),
        ),
      ],
    );
  }

  Widget _buildSliderCard({
    required String title,
    required String subtitle,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required String unit,
    required ValueChanged<double> onChanged,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  '${unit == 'mAs' ? value.toStringAsFixed(1) : value.round()} $unit',
                  style: const TextStyle(
                    color: Colors.cyanAccent,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            Text(
              subtitle,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade400),
            ),
            Slider(
              value: value,
              min: min,
              max: max,
              divisions: divisions,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}
