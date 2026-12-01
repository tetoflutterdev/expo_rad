import 'package:flutter/material.dart';
import '../../domain/radiology_physics_engine.dart';

class PhysicsRecommendationsCard extends StatelessWidget {
  final PhysicsSimulationResult simulation;

  const PhysicsRecommendationsCard({super.key, required this.simulation});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'التحليل الفيزيائي والتوصيات الإكلينيكية',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const Divider(),
            Text('• التباين: ${simulation.contrastEffect}'),
            const SizedBox(height: 6),
            Text('• التشويش: ${simulation.noiseEffect}'),
            const SizedBox(height: 6),
            Text(
              '• تعويض قاعدة 15%: ${simulation.compensatedMasFor15PercentRule.toStringAsFixed(2)} mAs للحفاظ على نفس التعريض',
            ),
            const SizedBox(height: 10),
            ...simulation.clinicalRecommendations.map(
              (rec) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline,
                      size: 18,
                      color: Colors.cyanAccent,
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(rec)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
