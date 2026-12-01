import 'package:flutter/material.dart';
import '../../../../core/constants/radiology_constants.dart';
import '../../../../shared/models/xray_study_model.dart';
import '../../domain/radiology_physics_engine.dart';
import '../widgets/exposure_control_panel.dart';
import '../widgets/physics_metrics_header.dart';
import '../widgets/physics_recommendations_card.dart';
import '../widgets/study_source_banner.dart';

class PhysicsAnalyzerPage extends StatefulWidget {
  final CapturedXrayBundle? capturedBundle;
  final XrayStudyRecord? confirmedStudy;
  final VoidCallback onGoToScanner;

  const PhysicsAnalyzerPage({
    super.key,
    this.capturedBundle,
    this.confirmedStudy,
    required this.onGoToScanner,
  });

  @override
  State<PhysicsAnalyzerPage> createState() => _PhysicsAnalyzerPageState();
}

class _PhysicsAnalyzerPageState extends State<PhysicsAnalyzerPage> {
  late AnatomicalProtocol _selectedProtocol;
  ExposureParameters? _scanBaseline;
  ExposureParameters? _current;

  ImageHistogramReport? _histogramReport;
  String? _analyzedImagePath;
  DateTime? _lastSyncedBundleTime;
  DateTime? _lastSyncedStudyTime;

  @override
  void initState() {
    super.initState();
    _selectedProtocol = RadiologyConstants.protocols.first;
    _syncWithIncomingData();
  }

  @override
  void didUpdateWidget(covariant PhysicsAnalyzerPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncWithIncomingData();
  }

  /// مزامنة ديناميكية مع أحدث إجراء فعلي (استمارة مؤكدة أو مسح ضوئي جديد) بدون أي قيم ثابتة
  void _syncWithIncomingData() {
    final bundle = widget.capturedBundle;
    final study = widget.confirmedStudy;

    if (bundle == null && study == null) {
      _scanBaseline = null;
      _current = null;
      _histogramReport = null;
      _analyzedImagePath = null;
      _lastSyncedBundleTime = null;
      _lastSyncedStudyTime = null;
      return;
    }

    final bool hasNewStudy =
        study != null && study.createdAt != _lastSyncedStudyTime;
    final bool hasNewBundle =
        bundle != null && bundle.capturedAt != _lastSyncedBundleTime;

    if (hasNewStudy &&
        (bundle == null || !study.createdAt.isBefore(bundle.capturedAt))) {
      _lastSyncedStudyTime = study.createdAt;
      _selectedProtocol = RadiologyConstants.protocols.firstWhere(
        (p) => p.id == study.protocolId,
        orElse: () => RadiologyConstants.protocols.first,
      );
      _scanBaseline = study.parameters;
      _current = study.parameters;
      _analyzeImageIfChanged(study.imagePath);
    } else if (hasNewBundle) {
      _lastSyncedBundleTime = bundle.capturedAt;
      _selectedProtocol = RadiologyConstants.protocols.firstWhere(
        (p) => p.id == bundle.suggestedProtocolId,
        orElse: () => RadiologyConstants.protocols.first,
      );
      final extracted = ExposureParameters(
        kvp: bundle.extractedKvp ?? _selectedProtocol.optimalKvp,
        mas: bundle.extractedMas ?? _selectedProtocol.optimalMas,
        sidCm: bundle.extractedSidCm ?? _selectedProtocol.standardSidCm,
        oidCm: _selectedProtocol.typicalOidCm,
      );
      _scanBaseline = extracted;
      _current = extracted;
      _analyzeImageIfChanged(bundle.imagePath);
    }
  }

  void _analyzeImageIfChanged(String imagePath) {
    if (_analyzedImagePath == imagePath) return;
    _analyzedImagePath = imagePath;
    _histogramReport = RadiologyPhysicsEngine.analyzeImageExposure(imagePath);
  }

  void _apply15PercentRule() {
    if (_current == null) return;
    setState(() {
      final newKvp = (_current!.kvp * 1.15).clamp(40.0, 140.0);
      final newMas = (_current!.mas * 0.5).clamp(0.5, 100.0);
      _current = _current!.copyWith(kvp: newKvp, mas: newMas);
    });
  }

  void _restoreScanBaseline() {
    if (_scanBaseline == null) return;
    setState(() {
      _current = _scanBaseline;
    });
  }

  @override
  Widget build(BuildContext context) {
    if ((widget.capturedBundle == null && widget.confirmedStudy == null) ||
        _scanBaseline == null ||
        _current == null) {
      return _buildEmptyScanGuard();
    }

    final baseline = _scanBaseline!;
    final current = _current!;

    final simulation = RadiologyPhysicsEngine.simulate(
      baseline: baseline,
      current: current,
      protocol: _selectedProtocol,
    );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        StudySourceBanner(
          bundle: widget.capturedBundle,
          confirmedStudy: widget.confirmedStudy,
          baseline: baseline,
          selectedProtocol: _selectedProtocol,
          onProtocolChanged: (protocol) {
            setState(() => _selectedProtocol = protocol);
          },
        ),
        const SizedBox(height: 12),
        PhysicsMetricsHeader(
          simulation: simulation,
          histogramReport: _histogramReport,
        ),
        const SizedBox(height: 14),
        ExposureControlPanel(
          baseline: baseline,
          current: current,
          protocol: _selectedProtocol,
          simulation: simulation,
          onChanged: (updated) => setState(() => _current = updated),
          onApply15PercentRule: _apply15PercentRule,
          onRestoreScanBaseline: _restoreScanBaseline,
        ),
        const SizedBox(height: 8),
        PhysicsRecommendationsCard(simulation: simulation),
      ],
    );
  }

  Widget _buildEmptyScanGuard() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.document_scanner_outlined,
              size: 64,
              color: Colors.cyanAccent,
            ),
            const SizedBox(height: 16),
            const Text(
              'لا توجد بيانات أشعة لتحليلها بعد\nالتقط صورة الأشعة أولاً لاستخراج العوامل تلقائياً',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, height: 1.5),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: widget.onGoToScanner,
              icon: const Icon(Icons.camera_alt),
              label: const Text('الذهاب للكاميرا والتقاط الأشعة'),
            ),
          ],
        ),
      ),
    );
  }
}
