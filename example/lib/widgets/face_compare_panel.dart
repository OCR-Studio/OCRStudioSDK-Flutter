import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ocrstudiosdk_flutter/external.dart';

import '../engine.dart';
import '../dto/ocr_result.dart';
import 'error_widget.dart';
import 'face_box_widget.dart';

class FaceComparePanel extends StatefulWidget {
  /// `String` file path or `Uint8List` encoded bytes.
  final Object? initialFaceA;
  final Axis axis;

  const FaceComparePanel({
    this.initialFaceA,
    this.axis = Axis.horizontal,
    super.key,
  });

  @override
  State<FaceComparePanel> createState() => _FaceComparePanelState();
}

class _FaceComparePanelState extends State<FaceComparePanel> {
  final _picker = ImagePicker();
  final _error = ValueNotifier<String?>(null);

  /// `String` file path (picked) or `Uint8List` (captured frame).
  Object? _faceA;
  Object? _faceB;
  var _value = '';

  @override
  void initState() {
    super.initState();
    _faceA = widget.initialFaceA;
  }

  @override
  void dispose() {
    _error.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source, {required bool isFaceA}) async {
    final picked = await _picker.pickImage(
      source: source,
      // is not guaranteed to work on an Android device
      preferredCameraDevice: CameraDevice.front,
    );
    if (picked == null) {
      return;
    }
    setState(() {
      if (isFaceA) {
        _faceA = picked.path;
      } else {
        _faceB = picked.path;
      }
    });
    await _compare();
  }

  /// Face-matching pipeline: one session, two images, similarity string.
  Future<void> _compare() async {
    final a = _faceA;
    final b = _faceB;
    if (a == null || b == null) {
      return;
    }
    _error.value = null;
    final engine = Engine.instance;
    try {
      await engine.createFaceMatchingSession();
      try {
        await engine.processImage(a);
        final result = await engine.processImage(b);
        setState(() => _value = _similarityOf(result));
      } finally {
        await engine.closeSession();
      }
    } catch (e) {
      _error.value = OCRStudioSDKException.messageOf(e);
    }
  }

  String _similarityOf(OcrResult result) {
    if (result.targets.isEmpty) {
      return 'Value: ';
    }
    final target = result.targets[0];
    final status = target.stringValue('face_similarity_status') ?? '';
    final similarity = target.stringValue('similarity_estimation');
    return 'Value: $status'
        '${similarity == null ? '' : ', similarity is $similarity'}';
  }

  Widget _faceBox({
    required String label,
    required Object? data,
    required bool isFaceA,
  }) {
    return FaceBoxWidget(
      label: label,
      faceData: data,
      onGallery: () => _pick(ImageSource.gallery, isFaceA: isFaceA),
      onCamera: () => _pick(ImageSource.camera, isFaceA: isFaceA),
    );
  }

  @override
  Widget build(BuildContext context) {
    final boxA = _faceBox(label: 'Face 1', data: _faceA, isFaceA: true);
    final boxB = _faceBox(label: 'Face 2', data: _faceB, isFaceA: false);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 200,
          child: Row(
            children: [
              Expanded(child: boxA),
              const SizedBox(width: 8),
              Expanded(child: boxB),
            ],
          ),
        ),
        if (_value.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(_value, textAlign: TextAlign.center),
          ),
        ErrorStreamBanner(listenable: _error),
      ],
    );
  }
}
