import 'dart:convert';
import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'ffi/ocr_bindings_generated.dart';
import 'ffi/native_library.dart';
import 'ocr_studio_sdk_session.dart';
import 'utils.dart';

/// Native `ocrstudio::OCRStudioSDKInstance`: a loaded engine.
///
/// Calls are synchronous and block the calling isolate — run them in a
/// background isolate (see `example/`).
final class OCRStudioSDKInstance {
  OCRStudioSDKInstance._(this._box);

  final Pointer<COCRStudioSDKInstance> _box;

  /// Creates a new recognition engine instance from an internal configuration,
  /// embedded inside the library, if one is available. If no configuration is
  /// embedded inside, the method will throw an exception.
  /// Caller must dispose the returned object.
  static OCRStudioSDKInstance createStandalone(
    Map<String, Object> initParams,
  ) {
    final box = calloc<COCRStudioSDKInstance>();
    final paramsPointer = Utils.passStringToC(jsonEncode(initParams));
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKInstanceCreateStandalone(
          box,
          paramsPointer,
          err,
        ),
      );
      return OCRStudioSDKInstance._(box);
    } catch (_) {
      calloc.free(box);
      rethrow;
    } finally {
      calloc.free(paramsPointer);
    }
  }

  /// `InstanceCreateFromPath`: creates an instance from a configuration file
  /// at [configurationFilename], plus init params JSON.
  /// Caller must dispose the returned object.
  static OCRStudioSDKInstance createFromPath(
    String configurationFilename,
    Map<String, Object> initParams,
  ) {
    final box = calloc<COCRStudioSDKInstance>();
    final filenamePointer = Utils.passStringToC(configurationFilename);
    final paramsPointer = Utils.passStringToC(jsonEncode(initParams));
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKInstanceCreateFromPath(
          box,
          filenamePointer,
          paramsPointer,
          err,
        ),
      );
      return OCRStudioSDKInstance._(box);
    } catch (_) {
      calloc.free(box);
      rethrow;
    } finally {
      calloc.free(filenamePointer);
      calloc.free(paramsPointer);
    }
  }

  /// `InstanceCreateFromBuffer`: the `*.ocr` config bytes plus init params
  /// JSON. Caller must dispose the returned object.
  static OCRStudioSDKInstance createFromBuffer(
    Uint8List config,
    Map<String, Object> initParams,
  ) {
    final box = calloc<COCRStudioSDKInstance>();
    final data = calloc<Uint8>(config.length);
    data.asTypedList(config.length).setAll(0, config);
    final paramsPointer = Utils.passStringToC(jsonEncode(initParams));
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKInstanceCreateFromBuffer(
          box,
          data.cast<UnsignedChar>(),
          config.length,
          paramsPointer,
          err,
        ),
      );
      return OCRStudioSDKInstance._(box);
    } catch (_) {
      calloc.free(box);
      rethrow;
    } finally {
      calloc.free(data);
      calloc.free(paramsPointer);
    }
  }

  /// JSON of what the loaded config can do: document groups, masks,
  /// session types.
  String get description {
    final out = calloc<Pointer<Char>>();
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKInstanceDescription(_box, out, err),
      );
      if (out.value == nullptr) {
        throw StateError('instance description is null');
      }
      return out.value.cast<Utf8>().toDartString();
    } finally {
      calloc.free(out);
    }
  }

  /// Version of the native C library, not of this Flutter package.
  static String get libraryVersion {
    final out = calloc<Pointer<Char>>();
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKInstanceLibraryVersion(out, err),
      );
      if (out.value == nullptr) {
        throw StateError('library version is null');
      }
      return out.value.cast<Utf8>().toDartString();
    } finally {
      calloc.free(out);
    }
  }

  /// Creates a recognition session.
  ///
  /// [signature] is the native SDK license signature. Without a valid one,
  /// session creation fails.
  /// [jsonParams] are the session settings (session_type, target_group_type,
  /// target_masks, output_modes, options...), sent to the SDK as JSON.
  ///
  /// Caller must dispose the returned object.
  OCRStudioSDKSession createSession(
    String signature,
    Map<String, Object?> jsonParams,
  ) {
    final box = calloc<COCRStudioSDKSession>();
    final signaturePointer = Utils.passStringToC(signature);
    final paramsPointer = Utils.passStringToC(jsonEncode(jsonParams));
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKInstanceCreateSession(
          _box,
          box,
          signaturePointer,
          paramsPointer,
          err,
        ),
      );
      return OCRStudioSDKSession.create(box);
    } catch (_) {
      calloc.free(box);
      rethrow;
    } finally {
      calloc.free(signaturePointer);
      calloc.free(paramsPointer);
    }
  }

  /// Releases the native object; the instance is unusable after this call.
  void dispose() {
    try {
      Utils.run((err) => bindings.COCRStudioSDKInstanceDestroy(_box, err));
    } finally {
      calloc.free(_box);
    }
  }
}
