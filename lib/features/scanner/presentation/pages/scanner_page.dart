import 'dart:io';
import 'package:camera/camera.dart';
import 'package:expo_rad/core/utils/xray_ocr_service.dart';
import 'package:expo_rad/shared/models/xray_study_model.dart';
import 'package:flutter/material.dart';
import '../../data/xray_vision_service.dart';
import '../../domain/frame_analysis_result.dart';
import '../widgets/quad_overlay_painter.dart';

class ScannerPage extends StatefulWidget {
  final List<CameraDescription> cameras;
  final ValueChanged<CapturedXrayBundle> onXrayCaptured;

  const ScannerPage({
    super.key,
    required this.cameras,
    required this.onXrayCaptured,
  });

  @override
  State<ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends State<ScannerPage> {
  DateTime _lastProcessed = DateTime.fromMillisecondsSinceEpoch(0);
  final XrayVisionService _visionService = XrayVisionService();
  CameraController? _controller;

  FrameAnalysisResult _analysisResult = FrameAnalysisResult.searching();
  bool _isProcessingFrame = false;
  bool _isCapturing = false;
  int _stableFrames = 0;
  static const int _requiredStableFrames = 10; // ~0.35 ثانية من الثبات الأخضر

  String? _lastWarpedImagePath;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    if (widget.cameras.isEmpty) return;

    final backCamera = widget.cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => widget.cameras.first,
    );

    _controller = CameraController(
      backCamera,
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.yuv420,
    );

    await _controller!.initialize();
    await _controller!.setFlashMode(
      FlashMode.off,
    ); // منع انعكاس الفلاش على فيلم الأشعة
    if (!mounted) return;

    setState(() {});
    _startLiveAnalysis();
  }

  void _startLiveAnalysis() {
    if (_controller == null || !_controller!.value.isInitialized) return;

    _controller!.startImageStream((CameraImage image) {
      final now = DateTime.now();
      if (_isProcessingFrame ||
          _isCapturing ||
          now.difference(_lastProcessed).inMilliseconds < 120) {
        return;
      }
      _lastProcessed = now;
      if (_isProcessingFrame || _isCapturing) return;
      _isProcessingFrame = true;

      final sensorOrientation = _controller!.description.sensorOrientation;
      final res = _visionService.analyzeLiveFrame(image, sensorOrientation);

      if (res.isIdealCondition) {
        _stableFrames++;
      } else {
        _stableFrames = 0;
      }

      if (mounted) {
        if (mounted &&
            (res.isIdealCondition != _analysisResult.isIdealCondition ||
                res.guidanceHint != _analysisResult.guidanceHint ||
                res.isQuadDetected != _analysisResult.isQuadDetected)) {
          setState(() => _analysisResult = res);
        }
        setState(() => _analysisResult = res);
      }

      _isProcessingFrame = false;

      if (_stableFrames >= _requiredStableFrames && !_isCapturing) {
        _triggerAutoCapture(res.normalizedCorners);
      }
    });
  }

  Future<void> _triggerAutoCapture(List<Offset> corners) async {
    if (_controller == null || _isCapturing) return;
    setState(() => _isCapturing = true);

    try {
      await _controller!.stopImageStream();
      final XFile rawFile = await _controller!.takePicture();

      final warpedPath = await _visionService.warpAndSaveHighRes(
        rawImagePath: rawFile.path,
        normalizedCorners: corners,
      );

      if (!mounted) return;
      setState(() {
        _lastWarpedImagePath = warpedPath;
        _stableFrames = 0;
        _isCapturing = false;
      });

      final bundle = await XrayOcrService.extractFromImage(warpedPath);
      widget.onXrayCaptured(bundle);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isCapturing = false;
          _stableFrames = 0;
        });
        _startLiveAnalysis();
      }
    }
  }

  void _retake() {
    setState(() {
      _lastWarpedImagePath = null;
      _analysisResult = FrameAnalysisResult.searching();
      _stableFrames = 0;
    });
    _startLiveAnalysis();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // عرض نتيجة الفرد فور الالتقاط مع زر إعادة التصوير
    if (_lastWarpedImagePath != null) {
      return Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.file(
                  File(_lastWarpedImagePath!),
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: FilledButton.icon(
              onPressed: _retake,
              icon: const Icon(Icons.refresh),
              label: const Text('إعادة تصوير الأشعة'),
            ),
          ),
        ],
      );
    }

    if (_controller == null || !_controller!.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }

    final bool isGreen = _analysisResult.isIdealCondition;

    return Stack(
      fit: StackFit.expand,
      children: [
        CameraPreview(_controller!),
        CustomPaint(
          painter: QuadOverlayPainter(
            result: _analysisResult,
            stabilityProgress: (_stableFrames / _requiredStableFrames).clamp(
              0.0,
              1.0,
            ),
          ),
        ),
        Positioned(
          bottom: 28,
          left: 20,
          right: 20,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isGreen ? Colors.greenAccent : Colors.amberAccent,
                width: 1.5,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  isGreen ? Icons.check_circle : Icons.crop_free,
                  color: isGreen ? Colors.greenAccent : Colors.amberAccent,
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    _isCapturing
                        ? 'جاري فرد وضبط أبعاد الأشعة...'
                        : _analysisResult.guidanceHint,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
