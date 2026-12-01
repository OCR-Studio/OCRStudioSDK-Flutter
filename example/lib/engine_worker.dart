import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:ocrstudiosdk_flutter/external.dart';
import 'package:flutter/foundation.dart';
import 'package:stream_channel/isolate_channel.dart';

import 'dto/image_data.dart';
import 'dto/ocr_result.dart';

/// Commands the UI isolate can send to the worker.
///
/// Enum values cross the isolate boundary as objects. The stages below are
/// numbered after the pipeline they implement:
/// SPAWN → INIT → SESSION → PROCESS IMAGE/FRAME/DATA → RESULT → CLEANUP.
enum EngineCommand {
  /// Creates the native instance from the config. Answers with the config
  /// description and the library version.
  init,

  /// Replaces the current session with a new one.
  createSession,

  /// Processes an image path or encoded image bytes in the current session.
  processImage,

  /// Processes one camera frame in the current session.
  processFrame,

  /// Processes structured data (for example NFC chip fields) in the current
  /// session.
  processData,

  /// Destroys the current session. The worker stays ready.
  closeSession,

  /// Unloads the native library and stops the worker.
  dispose,
}

// ── 1. SPAWN ────────────────────────────────────────────────────────────────

/// Worker entry point. [sendPort] connects the worker to the UI isolate.
Future<void> engineIsolateMain(SendPort sendPort) async {
  final channel = IsolateChannel<Map<String, dynamic>>.connectSend(sendPort);
  final worker = EngineIsolateWorker();

  await for (final message in channel.stream) {
    final command = message['command'] as EngineCommand;
    final args = Map<String, dynamic>.from(message['args'] as Map? ?? {});

    try {
      final result = await worker.handleCommand(command, args);

      channel.sink.add({'success': true, 'result': result});
      if (command == EngineCommand.dispose) {
        Isolate.exit();
      }
    } catch (e, stackTrace) {
      debugPrint('EngineIsolateWorker error [$command]: $e\n$stackTrace');

      channel.sink.add({
        'success': false,
        'error': OCRStudioSDKException.messageOf(e),
      });
    }
  }
}

/// Runs inside the worker isolate. Owns all `OCRStudioSDK*` objects and
/// translates [EngineCommand]s into calls on them.
///
/// Calls to the plugin are synchronous — the worker isolate may block.
final class EngineIsolateWorker {
  static const _signature = "INSERT_SIGNATURE_FROM_README.html\";

  EngineIsolateWorker();

  OCRStudioSDKInstance? _instance;
  OCRStudioSDKProcessingConfig? _twoSidedConfig;
  OCRStudioSDKSession? _session;

  Future<dynamic> handleCommand(
    EngineCommand command,
    Map<String, dynamic> args,
  ) async {
    switch (command) {
      case EngineCommand.init:
        return _init(args);
      case EngineCommand.createSession:
        return _createSession(args);
      case EngineCommand.processImage:
        return _processImageCommand(args);
      case EngineCommand.processFrame:
        return _processFrameCommand(args);
      case EngineCommand.processData:
        return _processDataCommand(args);
      case EngineCommand.closeSession:
        _closeSession();
      case EngineCommand.dispose:
        _dispose();
    }
    return null;
  }

  // ── 2. INIT ─────────────────────────────────────────────────────────────

  /// Creates the native instance. [args] carries the `.ocr` `config` bytes
  /// and optional `kycConfig` bytes for the two-sided flow.
  Map<String, Object> _init(Map<String, dynamic> args) {
    final configBytes = (args['config'] as TransferableTypedData)
        .materialize()
        .asUint8List();
    final instance = OCRStudioSDKInstance.createFromBuffer(configBytes, {
      'enable_lazy_initialization': true,
      'enable_delayed_initialization': false,
    });
    _instance = instance;
    final kycConfig = args['kycConfig'] as TransferableTypedData?;
    if (kycConfig != null) {
      _twoSidedConfig = OCRStudioSDKProcessingConfig.createFromBuffer(
        kycConfig.materialize().asUint8List(),
      );
    }
    return {
      'description': instance.description,
      'version': OCRStudioSDKInstance.libraryVersion,
      'twoSided': _twoSidedConfig != null,
    };
  }

  // ── 3. SESSION ──────────────────────────────────────────────────────────

  /// Replaces the current session. [args] carries `jsonParams` (a plain
  /// settings map for the native SDK) and `twoSided`.
  Future<void> _createSession(Map<String, dynamic> args) async {
    final instance =
        _instance ?? (throw StateError('Worker is not initialized'));
    _closeSession();

    final session = instance.createSession(
      _signature,
      Map<String, Object?>.from(args['jsonParams'] as Map),
    );
    try {
      if (args['twoSided'] as bool) {
        final config =
            _twoSidedConfig ??
            (throw StateError('Two-sided config is not available'));
        session.registerConfig(config);
      }
      
    } catch (_) {
      session.dispose();
      rethrow;
    }
    _session = session;
  }

  

  // ── 4–5. PROCESS IMAGE / FRAME / DATA ───────────────────────────────────

  OCRStudioSDKSession get _currentSession =>
      _session ?? (throw StateError('No session. Call createSession first.'));

  OcrResult _processImageCommand(Map<String, dynamic> args) {
    final session = _currentSession;
    _processImage(session, args['image'] as Object);
    return _currentResult(session);
  }

  OcrResult _processFrameCommand(Map<String, dynamic> args) {
    final session = _currentSession;
    _processFrame(
      session,
      args['frame'] as ImageData,
      args['numRotations'] as int,
      cropRect: (args['cropRect'] as List?)?.cast<int>(),
    );
    return _currentResult(session);
  }

  OcrResult _processDataCommand(Map<String, dynamic> args) {
    final session = _currentSession;
    session.processData(Map<String, Object?>.from(args['data'] as Map));
    return _currentResult(session);
  }

  /// [input] is a file path (`String`) or encoded file bytes (`Uint8List`).
  /// On mobile the OS decoder handles every format incl. HEIC and applies
  /// the EXIF orientation, which the SDK decoder ignores. On desktop the SDK
  /// decodes common formats itself.
  void _processImage(OCRStudioSDKSession session, Object input) {
    final isMobile = Platform.isIOS || Platform.isAndroid;
    final image = switch (input) {
      final String path when isMobile =>
        OCRStudioSDKImage.createFromSystemDecoderFile(path),
      final String path => OCRStudioSDKImage.createFromFileBuffer(
        File(path).readAsBytesSync(),
        pageNumber: 0,
        maxWidth: 25000,
        maxHeight: 25000,
      ),
      final Uint8List bytes => OCRStudioSDKImage.createFromFileBuffer(
        bytes,
        pageNumber: 0,
        maxWidth: 25000,
        maxHeight: 25000,
      ),
      _ => throw ArgumentError('Unsupported image input: $input'),
    };
    try {
      session.processImage(image);
    } finally {
      image.dispose();
    }
  }

  void _processFrame(
    OCRStudioSDKSession session,
    ImageData data,
    int numRotations, {
    List<int>? cropRect,
  }) {
    final image = switch (data) {
      YUVImageData() => OCRStudioSDKImage.createFromYUV(
        yPlane: data.yBytes,
        yPlaneSize: data.yBytes.length,
        yRowStride: data.yPlaneRowStride,
        yPixelStride: data.yPlanePixelStride,
        uPlane: data.uBytes,
        uPlaneSize: data.uBytes.length,
        uRowStride: data.uPlaneRowStride,
        uPixelStride: data.uPlanePixelStride,
        vPlane: data.vBytes,
        vPlaneSize: data.vBytes.length,
        vRowStride: data.vPlaneRowStride,
        vPixelStride: data.vPlanePixelStride,
        width: data.width,
        height: data.height,
      ),
      BgraImageData() => OCRStudioSDKImage.createFromPixelBuffer(
        data.bgra,
        width: data.width,
        height: data.height,
        rowStride: data.bytesPerLine,
        bytesPerChannel: 1,
        format: COCRStudioSDKPixelFormat.COCRStudioSDKPixelFormat_BGRA,
      ),
      _ => throw UnsupportedError(
        'Unsupported image type: ${data.runtimeType}',
      ),
    };

    try {
      // Rotate90(0) is not a no-op natively: it clones a full-size buffer.
      if (numRotations % 4 != 0) {
        image.rotateByNinety(numRotations);
      }
      if (cropRect != null && cropRect.length == 4) {
        image.cropByRect(
          cropRect[0],
          cropRect[1],
          cropRect[2],
          cropRect[3],
        );
      }
      session.processImage(image);
    } finally {
      image.dispose();
    }
  }

  // ── 6. RESULT ───────────────────────────────────────────────────────────

  OcrResult _currentResult(OCRStudioSDKSession session) {
    final result = session.currentResult();
    return OcrResult.fromJson(
      jsonDecode(result.serialize()) as Map<String, dynamic>,
    );
  }

  // ── 7. CLEANUP ──────────────────────────────────────────────────────────

  void _closeSession() {
    _session?.dispose();
    _session = null;
  }

  void _dispose() {
    _closeSession();
    _twoSidedConfig?.dispose();
    _twoSidedConfig = null;
    _instance?.dispose();
    _instance = null;
  }
}
