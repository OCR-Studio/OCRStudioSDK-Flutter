import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:ocrstudiosdk_flutter/external.dart';

import '../engine.dart';
import '../dto/image_data.dart';
import '../dto/ocr_result.dart';
import 'result_screen.dart';
import '../widgets/error_widget.dart';

const _hintStyle = TextStyle(
  fontSize: 20,
  color: Colors.white,
  shadows: [Shadow(blurRadius: 4, color: Colors.black, offset: Offset(2, 2))],
);

/// Hint shown over the liveness camera: text plus an optional SVG asset.
class LivenessInstruction {
  final String command;
  final String? assetPath;

  const LivenessInstruction(this.command, this.assetPath);
}

/// Front-camera liveness check. Starts streaming immediately and pops with
/// `ResultScreenArgs(simpleValue:)` carrying `liveness_estimation`.
class LivenessScreen extends StatefulWidget {
  const LivenessScreen({super.key});

  @override
  State<LivenessScreen> createState() => _LivenessScreenState();
}

class _LivenessScreenState extends State<LivenessScreen> {
  final _engine = Engine.instance;

  List<CameraDescription> _cameras = const [];
  CameraController? _controller;
  String? _cameraError;
  var _isStreaming = false;
  var _isProcessingFrame = false;
  var _cameraIndex = 0;

  // Instructions update at frame rate, so they are listenables instead of
  // setState to keep the preview out of rebuilds.
  final _liveness = ValueNotifier<LivenessInstruction?>(null);
  final _error = ValueNotifier<String?>(null);

  CameraDescription? get _camera =>
      _cameras.isEmpty ? null : _cameras[_cameraIndex];

  @override
  void initState() {
    super.initState();
    _initCamera();
    _startStreaming();
  }

  @override
  void dispose() {
    _liveness.dispose();
    _error.dispose();
    _controller?.dispose();
    unawaited(_engine.closeSession());
    super.dispose();
  }

  Future<void> _initCamera() async {
    try {
      _cameras = await availableCameras();
      final front = _cameras.indexWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
      );
      if (front >= 0) {
        _cameraIndex = front;
      }
      await _newController();
    } on CameraException catch (e) {
      setState(() => _cameraError = e.description ?? e.code);
    }
  }

  Future<void> _newController() async {
    final description = _camera;
    if (description == null) {
      setState(() => _cameraError = 'No camera available');
      return;
    }
    final old = _controller;
    _controller = null;
    if (old != null) {
      if (old.value.isStreamingImages) {
        await old.stopImageStream();
      }
      await old.dispose();
    }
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
      if (_isStreaming) {
        await controller.startImageStream(_onImage);
      }
    } on CameraException catch (e) {
      await controller.dispose();
      setState(() => _cameraError = e.description ?? e.code);
      return;
    }
    if (mounted) {
      setState(() {
        _controller = controller;
        _cameraError = null;
      });
    } else {
      await controller.dispose();
    }
  }

  Future<void> _switchCamera() async {
    final next = _camera?.lensDirection == CameraLensDirection.front
        ? CameraLensDirection.back
        : CameraLensDirection.front;
    final index = _cameras.indexWhere((c) => c.lensDirection == next);
    if (index < 0 || index == _cameraIndex) {
      return;
    }
    _cameraIndex = index;
    await _newController();
  }

  /// The liveness pipeline: createSession → processFrame × N → done → pop
  /// the estimation string. A transient frame error keeps the session so the
  /// check can continue; the session is closed on stop and on dispose.
  Future<void> _startStreaming() async {
    _error.value = null;
    try {
      await _engine.createLivenessSession();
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
    if (!_isStreaming) {
      return;
    }
    try {
      await _controller?.stopImageStream();
    } on CameraException {
      // The stream may already be stopped after a camera switch.
    }
    try {
      await _engine.closeSession();
    } catch (e) {
      debugPrint('LivenessScreen: session close failed: $e');
    }
    if (mounted) {
      setState(() => _isStreaming = false);
    }
  }

  /// One camera frame → the worker session. Frame conversion is
  /// [ImageData.fromCamera]; rotation happens natively in the worker.
  Future<void> _onImage(CameraImage image) async {
    final camera = _camera;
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
      final numRotations = camera.sensorOrientation ~/ 90;
      final res = await _engine.processFrame(
        data,
        numRotations,
      );

      if (_handleLiveness(res) && mounted) {
        final value = res.targets.isEmpty
            ? ''
            : res.targets[0].stringValue('liveness_estimation') ?? '';
        await _stopStreaming();
        if (!mounted) {
          return;
        }
        Navigator.of(context).pop(ResultScreenArgs(simpleValue: value));
      }
    } catch (e, stackTrace) {
      debugPrint('LivenessScreen frame failed: $e\n$stackTrace');
      _error.value = OCRStudioSDKException.messageOf(e);
    } finally {
      _isProcessingFrame = false;
    }
  }

  /// Instructions and completion for the liveness stream.
  bool _handleLiveness(OcrResult res) {
    if (res.targets.isEmpty) {
      return false;
    }
    final code = res.targets[0].description.instructionCode;
    if (code != null) {
      _liveness.value = _livenessInstruction(code);
    }
    return res.isAllTargetsFinal;
  }

  LivenessInstruction _livenessInstruction(String code) {
    const path = 'assets/liveness/';

    // For iOS we swap left/right because the camera package we use for iOS
    // returns a mirrored image. This is a temporary workaround.
    final isIOS = Platform.isIOS;

    return switch (code) {
      'CT' => const LivenessInstruction('Complete', null),
      'HoldStill' => LivenessInstruction(
        'Hold still',
        _liveness.value?.assetPath,
      ),
      'Straight' => const LivenessInstruction(
        'Look straight into the camera',
        '${path}S.svg',
      ),
      'Right' => LivenessInstruction(
        isIOS ? 'Rotate head to the left' : 'Rotate head to the right',
        isIOS ? '${path}L.svg' : '${path}R.svg',
      ),
      'Left' => LivenessInstruction(
        isIOS ? 'Rotate head to the right' : 'Rotate head to the left',
        isIOS ? '${path}R.svg' : '${path}L.svg',
      ),
      'Up' => const LivenessInstruction(
        'Rotate head to the up',
        '${path}U.svg',
      ),
      'Down' => const LivenessInstruction(
        'Rotate head to the down',
        '${path}D.svg',
      ),
      _ => LivenessInstruction('<$code>', null),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: ValueListenableBuilder<LivenessInstruction?>(
        valueListenable: _liveness,
        builder: (context, instruction, _) {
          final data = instruction ?? const LivenessInstruction('', null);
          return SafeArea(
            child: Stack(
              fit: StackFit.expand,
              children: [
                _CameraPreviewWidget(
                  controller: _controller,
                  cameraError: _cameraError,
                ),
                Align(
                  alignment: Alignment.topLeft,
                  child: IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(
                      Icons.close,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 70),
                    child: Text(data.command, style: _hintStyle),
                  ),
                ),
                Center(
                  child: data.assetPath != null
                      ? FractionallySizedBox(
                          widthFactor: 1.3,
                          heightFactor: 1.3,
                          child: SvgPicture.asset(
                            data.assetPath!,
                            fit: BoxFit.contain,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: IconButton(
                      onPressed: _switchCamera,
                      icon: const Icon(
                        Icons.flip_camera_ios,
                        color: Colors.white,
                        size: 32,
                      ),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 48, 16, 0),
                    child: ErrorStreamBanner(listenable: _error),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CameraPreviewWidget extends StatelessWidget {
  final CameraController? controller;
  final String? cameraError;

  const _CameraPreviewWidget({required this.controller, this.cameraError});

  @override
  Widget build(BuildContext context) {
    if (cameraError != null) {
      return Center(child: Text(cameraError!));
    }
    if (controller == null || !controller!.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }
    // CameraPreview keeps its own aspect; scale to cover the screen.
    final mediaSize = MediaQuery.sizeOf(context);
    final scale = 1 / (controller!.value.aspectRatio * mediaSize.aspectRatio);
    return ClipRect(
      child: Transform.scale(
        scale: scale,
        child: Center(child: CameraPreview(controller!)),
      ),
    );
  }
}
