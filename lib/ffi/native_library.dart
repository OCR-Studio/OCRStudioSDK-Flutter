import 'dart:ffi';
import 'dart:io';

import 'ocr_bindings_generated.dart';

// The shipped binaries embed the C API:
//   Android: libcocrstudiosdk.so (C wrapper, built with WITH_C=ON)
//   iOS/macOS: cocrstudiosdk.xcframework, statically linked into the app.
const _libName = 'cocrstudiosdk';

final DynamicLibrary _dylib = () {
  if (Platform.isMacOS || Platform.isIOS) {
    // Symbols are linked into the app binary (static xcframework +
    // force_load in the podspec), so look them up in this process.
    return DynamicLibrary.process();
  }
  if (Platform.isAndroid || Platform.isLinux) {
    return DynamicLibrary.open('lib$_libName.so');
  }

  throw UnsupportedError('Unknown platform: ${Platform.operatingSystem}');
}();

/// Low-level ffigen bindings. Internal: call them through the public
/// `OCRStudioSDK*` classes only.
final bindings = OCRStudioSdkBindings(_dylib);
