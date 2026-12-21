import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ocrstudiosdk_flutter/external.dart';

import '../engine.dart';
import '../dto/image_data.dart';
import '../dto/ocr_result.dart';
import '../dto/quad_data.dart';
import 'result_screen.dart';
import '../widgets/error_widget.dart';
import '../widgets/quad_overlay.dart';

/// Back-camera document scan: one-sided video or two-sided (the latter needs
/// `assets/kyc_config.json`). Liveness lives in `liveness_screen.dart`.
class CameraScreen extends StatefulWidget {
  final bool twoSided;

  /// `target_group_type` and `target_masks` for the video session, chosen
  /// on the main screen.
  final String targetGroup;
  final List<String> masks;
  final bool hasFaceMatching;

  const CameraScreen({
    this.twoSided = false,
    this.targetGroup = 'default',
    this.masks = const ['*'],
    this.hasFaceMatching = false,
    super.key,
  });

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  final _engine = Engine.instance;

  CameraController? _controller;
  String? _cameraError;
  var _isStreaming = false;
  var _isProcessingFrame = false;

  // Per-frame UI state. Quads and instructions update at frame rate, so they
  // are listenables instead of setState to keep the preview out of rebuilds.
  final _quads = ValueNotifier<QuadOverlayData>(QuadOverlayData.empty);
  final _instruction = ValueNotifier<String>('');
  final _error = ValueNotifier<String?>(null);
  Size? _frameSourceSize;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  @override
  void dispose() {
    // The worker session may outlive this widget: for document scans it is
    // closed by the main screen after the result screen is popped.
    _quads.dispose();
    _instruction.dispose();
    _error.dispose();
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        setState(() => _cameraError = 'No camera available');
        return;
      }
      final description = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        description,
        ResolutionPreset.veryHigh,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid
            ? ImageFormatGroup.yuv420
            : ImageFormatGroup.bgra8888,
      );
      try {
        await controller.initialize();
      } on CameraException catch (e) {
        await controller.dispose();
        setState(() => _cameraError = e.description ?? e.code);
        return;
      }
      if (mounted) {
        setState(() => _controller = controller);
      } else {
        await controller.dispose();
      }
    } on CameraException catch (e) {
      setState(() => _cameraError = e.description ?? e.code);
    }
  }

  /// The video pipeline: createSession → processFrame × N → done →
  /// pop the result. The session is closed by [_stopStreaming], by the main
  /// screen after the result is shown, or on the next createSession.
  Future<void> _startStreaming() async {
    _error.value = null;
    try {
      await _engine.createVideoSession(
        mode: widget.targetGroup,
        masks: widget.masks,
        twoSided: widget.twoSided,
      );
      await _controller?.startImageStream(_onImage);
      setState(() => _isStreaming = true);
    } catch (e) {
      _error.value = OCRStudioSDKException.messageOf(e);
      if (mounted) {
        setState(() => _isStreaming = false);
      }
    }
  }

  Future<void> _stopStreaming() async {
    _resetOverlay();
    if (!_isStreaming) {
      return;
    }
    try {
      await _controller?.stopImageStream();
    } on CameraException {
      // The stream may already be stopped after a camera switch.
    }
    await _closeSession();
    if (mounted) {
      setState(() => _isStreaming = false);
    }
  }

  Future<void> _closeSession() async {
    try {
      await _engine.closeSession();
    } catch (e) {
      debugPrint('CameraScreen: session close failed: $e');
    }
  }

  void _resetOverlay() {
    _frameSourceSize = null;
    _quads.value = QuadOverlayData.empty;
  }

  /// One camera frame → the worker session. Frame conversion is
  /// [ImageData.fromCamera]; rotation happens natively in the worker.
  Future<void> _onImage(CameraImage image) async {
    final camera = _controller?.description;
    if (_isProcessingFrame || !_isStreaming || camera == null) {
      return;
    }
    final data = ImageData.fromCamera(image);
    if (data == null) {
      return;
    }

    _isProcessingFrame = true;
    try {
      // Frames arrive in sensor orientation; the worker rotates natively.
      var numRotations = camera.sensorOrientation ~/ 90;
      if (Platform.isIOS) {
        numRotations = 0;
      }
      // Quads are reported in the coordinates of the rotated frame.
      final w = image.width.toDouble();
      final h = image.height.toDouble();
      _frameSourceSize ??= numRotations.isOdd ? Size(h, w) : Size(w, h);

      final res = await _engine.processFrame(
        data,
        numRotations,
      );

      if (_handleFrame(res) && mounted) {
        // Keep the worker session alive: the result screen may add NFC data.
        _resetOverlay();
        await _controller?.stopImageStream();
        if (!mounted) {
          return;
        }
        setState(() => _isStreaming = false);
        Navigator.of(context).pop(
          ResultScreenArgs(
            result: res,
            hasFaceMatching: widget.hasFaceMatching,
            enableNfc: true,
          ),
        );
      }
    } catch (e, stackTrace) {
      debugPrint('CameraScreen frame failed: $e\n$stackTrace');
      _error.value = OCRStudioSDKException.messageOf(e);
      await _closeSession();
    } finally {
      _isProcessingFrame = false;
    }
  }

  bool _handleFrame(OcrResult res) {
    if (_frameSourceSize == null) {
      return false;
    }
    _quads.value = QuadOverlayData(
      quads: [for (final target in res.targets) ...target.getQuads()],
      sourceSize: _frameSourceSize!,
    );
    if (res.targets.isEmpty) {
      return false;
    }
    final code = res.targets[0].description.instructionCode;
    if (code != null && code.isNotEmpty && code != 'none') {
      _instruction.value = code;
    }
    return res.isAllTargetsFinal;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.twoSided ? 'Two sided scan' : 'Video scan'),
      ),
      body: Stack(
        fit: StackFit.expand,
        alignment: AlignmentDirectional.center,
        children: [
          _CameraPreviewWidget(
            controller: _controller,
            cameraError: _cameraError,
          ),
          QuadOverlayStream(listenable: _quads),
          if (widget.twoSided)
            ValueListenableBuilder<String>(
              valueListenable: _instruction,
              builder: (context, instruction, _) {
                if (instruction.isEmpty) {
                  return const SizedBox.shrink();
                }
                return PositionedDirectional(
                  top: 70,
                  child: SizedBox(
                    width: 300,
                    child: Center(
                      child: Text(
                        instruction,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 20,
                          color: Colors.white,
                          shadows: [
                            Shadow(
                              blurRadius: 4,
                              color: Colors.black,
                              offset: Offset(2, 2),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          PositionedDirectional(
            bottom: 30,
            child: _isStreaming
                ? ElevatedButton(
                    onPressed: _stopStreaming,
                    child: const Text('Stop'),
                  )
                : ElevatedButton(
                    onPressed: _startStreaming,
                    child: const Text('Scan'),
                  ),
          ),
          PositionedDirectional(
            top: 16,
            start: 16,
            end: 16,
            child: ErrorStreamBanner(listenable: _error),
          ),
        ],
      ),
    );
  }
}

class _CameraPreviewWidget extends StatelessWidget {
  const _CameraPreviewWidget({
    required this.controller,
    required this.cameraError,
  });

  final CameraController? controller;
  final String? cameraError;

  @override
  Widget build(BuildContext context) {
    if (cameraError != null) {
      return Center(child: Text(cameraError!));
    }

    final c = controller;
    if (c == null || !c.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportAspect = constraints.maxWidth / constraints.maxHeight;
        final orientation = c.value.deviceOrientation;
        final isLandscape =
            orientation == DeviceOrientation.landscapeLeft ||
            orientation == DeviceOrientation.landscapeRight;
        final cameraAspect = c.value.aspectRatio;
        final previewAspect = isLandscape ? cameraAspect : 1 / cameraAspect;
        final scale = previewAspect > viewportAspect
            ? previewAspect / viewportAspect
            : viewportAspect / previewAspect;

        return ClipRect(
          child: Transform.scale(
            scale: scale,
            alignment: Alignment.center,
            child: Center(child: CameraPreview(c)),
          ),
        );
      },
    );
  }
}
