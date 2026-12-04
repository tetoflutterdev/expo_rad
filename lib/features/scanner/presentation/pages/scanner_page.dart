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
  final VoidCallback onNext;

  const ScannerPage({
    super.key,
    required this.cameras,
    required this.onXrayCaptured,
    required this.onNext,
  });

  @override
  State<ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends State<ScannerPage> with WidgetsBindingObserver {
  DateTime _lastProcessed = DateTime.fromMillisecondsSinceEpoch(0);
  final XrayVisionService _visionService = XrayVisionService();
  CameraController? _controller;

  FrameAnalysisResult _analysisResult = FrameAnalysisResult.searching();
  bool _isProcessingFrame = false;
  bool _isCapturing = false;
  int _stableFrames = 0;
  static const int _requiredStableFrames = 5; // ~0.6 ثانية من الثبات الأخضر

  String? _lastWarpedImagePath;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _disposeCameraSafely();
    } else if (state == AppLifecycleState.resumed) {
      if (_lastWarpedImagePath == null) {
        _initCamera();
      }
    }
  }

  Future<void> _disposeCameraSafely() async {
    final oldController = _controller;
    _controller = null;
    if (oldController != null) {
      try {
        if (oldController.value.isStreamingImages) {
          await oldController.stopImageStream();
        }
        await oldController.dispose();
      } catch (_) {}
    }
  }

  Future<void> _initCamera() async {
    if (widget.cameras.isEmpty) return;

    await _disposeCameraSafely();

    final backCamera = widget.cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => widget.cameras.first,
    );

    final controller = CameraController(
      backCamera,
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.yuv420,
    );

    _controller = controller;

    try {
      await controller.initialize();
      await controller.setFlashMode(FlashMode.off);
      if (!mounted) return;
      setState(() {});
      _startLiveAnalysis();
    } catch (e) {
      print('CAMERA_INIT_ERROR: $e');
    }
  }

  void _startLiveAnalysis() {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        controller.value.isStreamingImages) {
      return;
    }

    controller.startImageStream((CameraImage image) {
      if (!mounted || _controller == null) return;

      final now = DateTime.now();
      if (_isProcessingFrame ||
          _isCapturing ||
          now.difference(_lastProcessed).inMilliseconds < 120) {
        return;
      }
      _lastProcessed = now;
      _isProcessingFrame = true;

      final sensorOrientation = controller.description.sensorOrientation;
      final res = _visionService.analyzeLiveFrame(image, sensorOrientation);

      if (res.isIdealCondition) {
        _stableFrames++;
      } else {
        _stableFrames = 0;
      }

      if (mounted) {
        setState(() => _analysisResult = res);
      }

      _isProcessingFrame = false;

      if (_stableFrames >= _requiredStableFrames && !_isCapturing) {
        _triggerCapture(res.normalizedCorners);
      }
    });
  }

  Future<void> _triggerCapture(List<Offset> corners) async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized || _isCapturing) {
      return;
    }
    setState(() => _isCapturing = true);

    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
      final XFile rawFile = await controller.takePicture();

      final String finalImagePath;
      if (corners.length == 4) {
        finalImagePath = await _visionService.warpAndSaveHighRes(
          rawImagePath: rawFile.path,
          normalizedCorners: corners,
        );
      } else {
        finalImagePath = rawFile.path;
      }

      final bundle = await XrayOcrService.extractFromImage(finalImagePath);
      print('OCR_RAW_OUTPUT:\n${bundle.rawOcrText}');

      if (!mounted) return;
      setState(() {
        _lastWarpedImagePath = finalImagePath;
        _stableFrames = 0;
        _isCapturing = false;
      });

      widget.onXrayCaptured(bundle);
    } catch (e) {
      print('CAPTURE_OR_OCR_ERROR: $e');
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
    if (_controller == null || !_controller!.value.isInitialized) {
      _initCamera();
    } else {
      _startLiveAnalysis();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _disposeCameraSafely();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_lastWarpedImagePath != null) {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF26E6D9).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFF26E6D9).withValues(alpha: 0.35),
                ),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.verified_outlined,
                    color: Color(0xFF26E6D9),
                    size: 18,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'تم ضبط أبعاد الأشعة واستخراج البيانات بنجاح',
                    style: TextStyle(
                      color: Color(0xFF26E6D9),
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(15),
                  child: Image.file(
                    File(_lastWarpedImagePath!),
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            decoration: BoxDecoration(
              color: const Color(0xFF121D22),
              border: Border(
                top: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _retake,
                    icon: const Icon(Icons.refresh),
                    label: const Text('إعادة التصوير'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: widget.onNext,
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: const Text('التالي: بيانات الحالة'),
                  ),
                ),
              ],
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
          bottom: 24,
          left: 20,
          right: 20,
          child: Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 13,
                    horizontal: 14,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0B1215).withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isGreen
                          ? const Color(0xFF26E6D9)
                          : Colors.amberAccent,
                      width: 1.5,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isGreen ? Icons.check_circle : Icons.crop_free,
                        color: isGreen
                            ? const Color(0xFF26E6D9)
                            : Colors.amberAccent,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _isCapturing
                              ? 'جاري المعالجة...'
                              : _analysisResult.guidanceHint,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // زر التقاط يدوي فوري عند تحديد الحواف أو في أي وقت
              FloatingActionButton(
                heroTag: 'manual_capture_btn',
                backgroundColor: isGreen
                    ? const Color(0xFF26E6D9)
                    : const Color(0xFF18262C),
                foregroundColor: isGreen
                    ? const Color(0xFF003734)
                    : Colors.white,
                onPressed: _isCapturing
                    ? null
                    : () => _triggerCapture(_analysisResult.normalizedCorners),
                child: const Icon(Icons.camera_alt_rounded),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
