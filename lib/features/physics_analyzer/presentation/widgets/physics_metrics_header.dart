import 'package:flutter/material.dart';
import '../../domain/radiology_physics_engine.dart';

class PhysicsMetricsHeader extends StatelessWidget {
  final PhysicsSimulationResult simulation;
  final ImageHistogramReport? histogramReport;

  const PhysicsMetricsHeader({
    super.key,
    required this.simulation,
    required this.histogramReport,
  });

  @override
  Widget build(BuildContext context) {
    final double exposurePct = simulation.relativeReceptorExposure * 100;
    final double dosePct = simulation.relativePatientSkinDose * 100;

    return Column(
      children: [
        if (histogramReport != null) ...[
          _buildHistogramCard(histogramReport!),
          const SizedBox(height: 12),
        ],
        Row(
          children: [
            Expanded(
              child: _metricTile(
                label: 'تعريض الصورة (EI)',
                value: '${exposurePct.round()}%',
                color: (exposurePct >= 80 && exposurePct <= 125)
                    ? Colors.greenAccent
                    : Colors.amberAccent,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _metricTile(
                label: 'جرعة المريض (ESD)',
                value: '${dosePct.round()}%',
                color: dosePct <= 105 ? Colors.cyanAccent : Colors.redAccent,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _metricTile(
                label: 'التكبير الهندسي',
                value: '${simulation.magnificationFactor.toStringAsFixed(2)}x',
                color: simulation.magnificationFactor <= 1.15
                    ? Colors.greenAccent
                    : Colors.orangeAccent,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildHistogramCard(ImageHistogramReport report) {
    final Color statusColor = switch (report.status) {
      ImageExposureStatus.optimal => Colors.greenAccent,
      ImageExposureStatus.underExposed => Colors.amberAccent,
      ImageExposureStatus.overExposed => Colors.redAccent,
    };

    return Card(
      shape: RoundedRectangleBorder(
        side: BorderSide(color: statusColor.withValues(alpha: 0.6)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.analytics, color: statusColor, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'كثافة الصورة الملتقطة (السطوع: ${report.meanBrightness.round()}/255)',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: statusColor,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(report.summary, style: const TextStyle(fontSize: 12.5)),
          ],
        ),
      ),
    );
  }

  Widget _metricTile({
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11),
          ),
        ],
      ),
    );
  }
}
