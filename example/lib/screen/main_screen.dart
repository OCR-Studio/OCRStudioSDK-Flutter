import 'package:ocrstudiosdk_flutter/external.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../engine.dart';
import '../dto/ocr_result.dart';
import 'camera_screen.dart';
import 'liveness_screen.dart';
import 'result_screen.dart';
import '../widgets/error_widget.dart';
import '../widgets/face_compare_panel.dart';
import '../widgets/mask_picker.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  static const _oneShotKycEnabled = bool.fromEnvironment('ONE_SHOT_KYC');
  static const _twoSidedEnabled = bool.fromEnvironment('TWO_SIDES_ENABLED');

  final _engine = Engine.instance;
  final _picker = ImagePicker();
  late final Future<void> _init = _engine.init();
  var _isUploading = false;
  var _oneShotKyc = false;
  String? _uploadError;

  var _mode = 'default';
  var _masks = const <String>['*'];

  bool _isText(Set<String> types) {
    final hasDoc = types.contains('document_recognition');
    final hasText = types.contains('text_recognition');
    if (hasText && !hasDoc) {
      return true;
    }
    return false;
  }

  Future<OcrResult> _scanPhoto(String path, {required bool isText}) async {
    if (isText) {
      await _engine.createTextSession(mode: _mode, masks: _masks);
      try {
        return await _engine.processImage(path);
      } finally {
        await _engine.closeSession();
      }
    }
    await _engine.createDocumentSession(
      mode: _mode,
      masks: _masks,
      oneShotKyc: _oneShotKyc,
    );
    try {
      return await _engine.processImage(path);
    } catch (_) {
      await _engine.closeSession();
      rethrow;
    }
  }

  Future<void> _openResult(ResultScreenArgs args) async {
    if (!mounted) {
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => ResultScreen(args)),
    );
    await _engine.closeSession();
  }

  Future<void> _upload({required bool fromGallery}) async {
    setState(() => _uploadError = null);
    try {
      final image = await _picker.pickImage(
        source: fromGallery ? ImageSource.gallery : ImageSource.camera,
      );
      if (image == null) {
        return;
      }
      setState(() => _isUploading = true);
      final types = _engine.sessionTypes;
      final isText = _isText(types);
      final result = await _scanPhoto(image.path, isText: isText);
      await _openResult(
        ResultScreenArgs(
          result: result,
          hasFaceMatching: types.contains('face_matching'),
          enableNfc: !isText,
        ),
      );
    } catch (e) {
      setState(() => _uploadError = OCRStudioSDKException.messageOf(e));
    } finally {
      if (mounted) {
        setState(() => _isUploading = false);
      }
    }
  }

  Future<void> _openCamera({bool twoSided = false}) async {
    final hasFace = _engine.sessionTypes.contains('face_matching');
    final result = await Navigator.push<ResultScreenArgs>(
      context,
      MaterialPageRoute(
        builder: (_) => CameraScreen(
          twoSided: twoSided,
          targetGroup: _mode,
          masks: _masks,
          hasFaceMatching: hasFace,
        ),
      ),
    );
    if (result != null) {
      await _openResult(result);
    } else {
      await _engine.closeSession();
    }
  }

  Future<void> _openLiveness() async {
    final result = await Navigator.push<ResultScreenArgs>(
      context,
      MaterialPageRoute(builder: (_) => const LivenessScreen()),
    );
    if (result != null) {
      await _openResult(result);
    } else {
      await _engine.closeSession();
    }
  }

  void _onMaskChanged(String mode, String mask) {
    setState(() {
      _mode = mode;
      _masks = [mask];
    });
  }

  void _onOneShotChanged(bool v) => setState(() => _oneShotKyc = v);
  void _onFraudChanged(bool v) =>
      setState(() => _engine.fraudAttemptEnabled = v);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _init,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('OCR example')),
            body: ErrorView(
              title: 'Engine initialization failed',
              message: OCRStudioSDKException.messageOf(snapshot.error!),
            ),
          );
        }

        return Scaffold(
          appBar: AppBar(title: const Text('OCR example')),
          body: Stack(
            children: [
              _ReadyBody(
                engine: _engine,
                types: _engine.sessionTypes,
                oneShotKycEnabled: _oneShotKycEnabled,
                twoSidedEnabled: _twoSidedEnabled,
                oneShotKyc: _oneShotKyc,
                uploadError: _uploadError,
                mode: _mode,
                masks: _masks,
                onOneShotChanged: _onOneShotChanged,
                onFraudChanged: _onFraudChanged,
                onMaskChanged: _onMaskChanged,
                onOpenCamera: _openCamera,
                onUpload: _upload,
                onOpenLiveness: _openLiveness,
              ),
              if (_isUploading)
                const ColoredBox(
                  color: Color(0x66000000),
                  child: Center(child: CircularProgressIndicator()),
                ),
            ],
          ),
          bottomNavigationBar: _VersionFooter(version: _engine.version),
        );
      },
    );
  }
}

class _ReadyBody extends StatelessWidget {
  const _ReadyBody({
    required this.engine,
    required this.types,
    required this.oneShotKycEnabled,
    required this.twoSidedEnabled,
    required this.oneShotKyc,
    required this.uploadError,
    required this.mode,
    required this.masks,
    required this.onOneShotChanged,
    required this.onFraudChanged,
    required this.onMaskChanged,
    required this.onOpenCamera,
    required this.onUpload,
    required this.onOpenLiveness,
  });

  final Engine engine;
  final Set<String> types;
  final bool oneShotKycEnabled;
  final bool twoSidedEnabled;
  final bool oneShotKyc;
  final String? uploadError;
  final String mode;
  final List<String> masks;

  final ValueChanged<bool> onOneShotChanged;
  final ValueChanged<bool> onFraudChanged;
  final void Function(String mode, String mask) onMaskChanged;
  final Future<void> Function({bool twoSided}) onOpenCamera;
  final Future<void> Function({required bool fromGallery}) onUpload;
  final Future<void> Function() onOpenLiveness;

  @override
  Widget build(BuildContext context) {
    final hasDoc = types.contains('document_recognition');
    final hasText = types.contains('text_recognition');
    final hasVideo = types.contains('video_recognition');
    final hasFace = types.contains('face_matching');
    final hasLiveness = types.contains('liveness_detection');

    final masksMap = hasText ? engine.targets : engine.masks;
    final isDocument = hasDoc && !hasText;
    final showVideo = isDocument && hasVideo && !oneShotKyc;
    final showTwoSided =
        showVideo && twoSidedEnabled && engine.twoSidedAvailable;

    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            if (hasFace) ...[
              const FaceComparePanel(),
              const Divider(height: 24),
            ],
            if (hasDoc || hasText) ...[
              if (masksMap.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: Text('Wait until config loaded')),
                )
              else
                _DocumentActions(
                  engine: engine,
                  isDocument: isDocument,
                  oneShotKycEnabled: oneShotKycEnabled,
                  oneShotKyc: oneShotKyc,
                  uploadError: uploadError,
                  masksMap: masksMap,
                  onOneShotChanged: onOneShotChanged,
                  onFraudChanged: onFraudChanged,
                  onMaskChanged: onMaskChanged,
                  showVideo: showVideo,
                  showTwoSided: showTwoSided,
                  onOpenCamera: onOpenCamera,
                  onUpload: onUpload,
                ),
            ],
            if (hasLiveness)
              Row(
                mainAxisSize: MainAxisSize.max,
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: onOpenLiveness,
                      child: const Text('Liveness'),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _DocumentActions extends StatelessWidget {
  const _DocumentActions({
    required this.engine,
    required this.isDocument,
    required this.oneShotKycEnabled,
    required this.oneShotKyc,
    required this.uploadError,
    required this.masksMap,
    required this.onOneShotChanged,
    required this.onFraudChanged,
    required this.onMaskChanged,
    required this.showVideo,
    required this.showTwoSided,
    required this.onOpenCamera,
    required this.onUpload,
  });

  final Engine engine;
  final bool isDocument;
  final bool oneShotKycEnabled;
  final bool oneShotKyc;
  final String? uploadError;
  final Map<String, List<String>> masksMap;
  final ValueChanged<bool> onOneShotChanged;
  final ValueChanged<bool> onFraudChanged;
  final void Function(String mode, String mask) onMaskChanged;
  final bool showVideo;
  final bool showTwoSided;
  final Future<void> Function({bool twoSided}) onOpenCamera;
  final Future<void> Function({required bool fromGallery}) onUpload;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (oneShotKycEnabled && isDocument)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('One-shot KYC'),
            value: oneShotKyc,
            onChanged: (v) => onOneShotChanged(v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
          ),
        if (isDocument)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Fraud attempt'),
            value: engine.fraudAttemptEnabled,
            onChanged: (v) => onFraudChanged(v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
          ),
        MaskPicker(masksMap: masksMap, onChanged: onMaskChanged),
        if (uploadError != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              uploadError!,
              style: const TextStyle(color: Colors.red),
            ),
          ),
        const SizedBox(height: 12),
        _ScanActions(
          showVideo: showVideo,
          showTwoSided: showTwoSided,
          onOpenCamera: onOpenCamera,
          onUpload: onUpload,
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Video / Two sides / Photo / Gallery
// ─────────────────────────────────────────────────────────────────────────────

class _ScanActions extends StatelessWidget {
  const _ScanActions({
    required this.showVideo,
    required this.showTwoSided,
    required this.onOpenCamera,
    required this.onUpload,
  });

  final bool showVideo;
  final bool showTwoSided;
  final Future<void> Function({bool twoSided}) onOpenCamera;
  final Future<void> Function({required bool fromGallery}) onUpload;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (showVideo)
          Row(
            mainAxisSize: MainAxisSize.max,
            children: [
              Expanded(
                child: ElevatedButton(
                  child: const Text('Video scan'),
                  onPressed: () => onOpenCamera(),
                ),
              ),
              if (showTwoSided)
                Expanded(
                  child: ElevatedButton(
                    child: const Text('Two sides'),
                    onPressed: () => onOpenCamera(twoSided: true),
                  ),
                ),
            ],
          ),
        Row(
          mainAxisSize: MainAxisSize.max,
          children: [
            Expanded(
              child: ElevatedButton(
                child: const Text('Photo'),
                onPressed: () => onUpload(fromGallery: false),
              ),
            ),
            Expanded(
              child: ElevatedButton(
                child: const Text('Gallery'),
                onPressed: () => onUpload(fromGallery: true),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _VersionFooter extends StatelessWidget {
  const _VersionFooter({required this.version});

  final String version;

  @override
  Widget build(BuildContext context) {
    if (version.isEmpty) return const SizedBox.shrink();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Text(
          version,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, color: Colors.black54),
        ),
      ),
    );
  }
}
