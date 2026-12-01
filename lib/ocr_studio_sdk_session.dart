import 'dart:convert';
import 'dart:ffi';

import 'package:ffi/ffi.dart';

import 'ffi/ocr_bindings_generated.dart';
import 'ffi/native_library.dart';
import 'ocr_studio_sdk_image.dart';
import 'ocr_studio_sdk_processing_config.dart';
import 'ocr_studio_sdk_result.dart';
import 'utils.dart';

/// Native `ocrstudio::OCRStudioSDKSession`.
///
/// Calls are synchronous and block the calling isolate.
final class OCRStudioSDKSession {
  OCRStudioSDKSession._(this._box);

  /// Internal: created by [OCRStudioSDKInstance.createSession] only.
  static OCRStudioSDKSession create(Pointer<COCRStudioSDKSession> box) =>
      OCRStudioSDKSession._(box);

  final Pointer<COCRStudioSDKSession> _box;
  COCRStudioSDKSession get _h => _box.value;
  var _disposed = false;

  /// JSON describing this session type. The native pointer is borrowed.
  String get description {
    _ensureAlive();
    return Utils.runString(
      (out, err) => bindings.COCRStudioSDKSessionDescription(_h, out, err),
    );
  }

  /// Recognizes an image.
  ///
  /// Create it with [OCRStudioSDKImage.fromFileBuffer] for file bytes, or
  /// [OCRStudioSDKImage.fromYUV]/[OCRStudioSDKImage.fromBgra] for camera frames.
  /// The native side limits an image side to 25000 pixels.
  void processImage(OCRStudioSDKImage image) {
    _ensureAlive();
    Utils.run(
      (err) => bindings.COCRStudioSDKSessionProcessImage(_h, image.ref, err),
    );
  }

  /// Adds structured data to the same session. This is not an image.
  void processData(Map<String, Object?> json) {
    _ensureAlive();
    Utils.withString(
      jsonEncode(json),
      (dataPointer) => Utils.run(
        (err) => bindings.COCRStudioSDKSessionProcessData(_h, dataPointer, err),
      ),
    );
  }

  /// Current result. A target may still be unfinished.
  ///
  /// The result is borrowed from the session: call [OCRStudioSDKResult.dispose]
  /// when done, and do not use it after the session is disposed or processes
  /// another image.
  OCRStudioSDKResultRef currentResult() {
    _ensureAlive();
    final out = calloc<COCRStudioSDKResultRef>();
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKSessionCurrentResult(_h, out, err),
      );
      return OCRStudioSDKResultRef(out.value);
    } finally {
      calloc.free(out);
    }
  }

  /// Attaches an existing [OCRStudioSDKProcessingConfig] to this session.
  ///
  /// Call it before processing frames. The config describes a multi-step
  /// flow, such as a two-sided document.
  void registerConfig(OCRStudioSDKProcessingConfig config) {
    _ensureAlive();
    Utils.run(
      (err) => bindings.COCRStudioSDKSessionRegisterConfig(_h, config.ref, err),
    );
  }

  void reset() {
    _ensureAlive();
    Utils.run((err) => bindings.COCRStudioSDKSessionReset(_h, err));
  }

  void suspend() {
    _ensureAlive();
    Utils.run((err) => bindings.COCRStudioSDKSessionSuspend(_h, err));
  }

  void resume() {
    _ensureAlive();
    Utils.run((err) => bindings.COCRStudioSDKSessionResume(_h, err));
  }

  

  /// Releases the native object; the session is unusable after this call.
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    try {
      Utils.run((err) => bindings.COCRStudioSDKSessionDestroy(_box, err));
    } finally {
      calloc.free(_box);
    }
  }

  void _ensureAlive() {
    if (_disposed) {
      throw StateError('OCRStudioSDKSession is disposed');
    }
  }
}
