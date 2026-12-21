import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'ffi/ocr_bindings_generated.dart';
import 'ffi/native_library.dart';
import 'utils.dart';

/// Native `ocrstudio::OCRStudioSDKProcessingConfig`.
///
/// Config for a multi-step flow, attached to one session with
/// `OCRStudioSDKSession.registerConfig`. This is not the `*.ocr` engine
/// config passed to `OCRStudioSDKInstance.createFromBuffer`.
final class OCRStudioSDKProcessingConfig {
  OCRStudioSDKProcessingConfig._(this._box) : _ref = _setRef(_box);

  final Pointer<COCRStudioSDKProcessingConfig> _box;
  final Pointer<COCRStudioSDKProcessingConfigRef> _ref;

  COCRStudioSDKProcessingConfigRef get ref => _ref.value;

  static Pointer<COCRStudioSDKProcessingConfigRef> _setRef(
    Pointer<COCRStudioSDKProcessingConfig> config,
  ) {
    final out = calloc<COCRStudioSDKProcessingConfigRef>();
    Utils.run(
      (err) => bindings.COCRStudioSDKProcessingConfigGetRef(config, out, err),
    );
    return out;
  }

  /// `ProcessingConfigCreate`. Caller must [dispose].
  factory OCRStudioSDKProcessingConfig.create() {
    final box = calloc<COCRStudioSDKProcessingConfig>();
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKProcessingConfigCreate(box, err),
      );
      return OCRStudioSDKProcessingConfig._(box);
    } catch (_) {
      calloc.free(box);
      rethrow;
    }
  }

  /// `ProcessingConfigCreateFromBuffer`. Caller must [dispose].
  factory OCRStudioSDKProcessingConfig.createFromBuffer(Uint8List bytes) {
    final box = calloc<COCRStudioSDKProcessingConfig>();
    final data = Utils.uint8ListToPointer(bytes);
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKProcessingConfigCreateFromBuffer(
          box,
          data,
          bytes.length,
          err,
        ),
      );
      return OCRStudioSDKProcessingConfig._(box);
    } catch (_) {
      calloc.free(box);
      rethrow;
    } finally {
      calloc.free(data);
    }
  }

  /// `ProcessingConfigCreateFromJSON`: create config from path to json.
  /// Caller must dispose the returned object.
  factory OCRStudioSDKProcessingConfig.createFromJSON(String jsonPath) {
    final box = calloc<COCRStudioSDKProcessingConfig>();
    final jsonPointer = Utils.passStringToC(jsonPath);
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKProcessingConfigCreateFromJSON(
          box,
          jsonPointer,
          err,
        ),
      );
      return OCRStudioSDKProcessingConfig._(box);
    } catch (_) {
      calloc.free(box);
      rethrow;
    } finally {
      calloc.free(jsonPointer);
    }
  }

  /// Releases the native object; the instance is unusable after this call.
  void dispose() {
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKProcessingConfigDestroy(_box, err),
      );
    } finally {
      calloc.free(_box);
    }
  }
}
