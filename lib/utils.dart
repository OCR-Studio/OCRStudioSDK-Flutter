import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'ffi/ocr_bindings_generated.dart';
import 'ffi/native_library.dart';
import 'ocr_studio_sdk_exception.dart';

class Utils {
  static Pointer<Char> passStringToC(String dartString) {
    final Pointer<Utf8> utf8Pointer = dartString.toNativeUtf8();
    return utf8Pointer.cast<Char>();
  }

  static String ownedStringToDart(Pointer<COCRStudioSDKString> out) {
    final cstrOut = calloc<Pointer<Char>>();
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKStringCStr(out, cstrOut, err),
      );
      if (cstrOut.value == nullptr) {
        return '';
      }
      return cstrOut.value.cast<Utf8>().toDartString();
    } finally {
      calloc.free(cstrOut);
      Utils.run(
        (err) => bindings.COCRStudioSDKStringDestroy(out, err),
      );
    }
  }

  /// Throws [OCRStudioSDKException] when the native side filled the buffer.
  ///
  /// Does not release the pointer: [run] owns the buffer lifecycle.
  static void checkError(Pointer<COCRStudioSDKErrorMessage> errorPointer) {
    if (errorPointer.ref.buffer != nullptr) {
      final errorMessage = errorPointer.ref.buffer.cast<Utf8>().toDartString();
      if (errorMessage.isNotEmpty) {
        throw OCRStudioSDKException(errorMessage);
      }
    }
  }

  static void freeErrorPointer(
    Pointer<COCRStudioSDKErrorMessage> errorPointer,
  ) {
    if (errorPointer.ref.buffer != nullptr) {
      calloc.free(errorPointer.ref.buffer);
      errorPointer.ref.buffer = nullptr;
    }
    calloc.free(errorPointer);
  }

  static Pointer<COCRStudioSDKErrorMessage> declareErrorPointer() {
    final errorPointer = calloc<COCRStudioSDKErrorMessage>();
    const bufferSize = 512;
    final buffer = calloc<Char>(bufferSize);
    errorPointer.ref.buffer = buffer;
    errorPointer.ref.buffer_size = bufferSize;
    return errorPointer;
  }

  /// Runs [call] with a fresh error buffer, throws [OCRStudioSDKException]
  /// on a native error, and always releases the buffer.
  static R run<R>(R Function(Pointer<COCRStudioSDKErrorMessage> error) call) {
    final errorPointer = declareErrorPointer();
    try {
      final result = call(errorPointer);
      checkError(errorPointer);
      return result;
    } finally {
      freeErrorPointer(errorPointer);
    }
  }

  /// Runs [call] that fills `char**` with a borrowed string and returns it
  /// as a Dart String. Returns an empty string for a null pointer.
  static String runString(
    int Function(Pointer<Pointer<Char>>, Pointer<COCRStudioSDKErrorMessage>)
    call,
  ) {
    final out = calloc<Pointer<Char>>();
    try {
      run((err) => call(out, err));
      return out.value == nullptr ? '' : out.value.cast<Utf8>().toDartString();
    } finally {
      calloc.free(out);
    }
  }

  /// Runs [call] that fills an `int*` and returns the value.
  static int runInt(
    int Function(Pointer<Int>, Pointer<COCRStudioSDKErrorMessage>) call,
  ) {
    final out = calloc<Int>();
    try {
      run((err) => call(out, err));
      return out.value;
    } finally {
      calloc.free(out);
    }
  }

  /// Runs [call] that fills an owned `COCRStudioSDKString`, returns it as a
  /// Dart String and destroys the native string.
  static String runOwnedString(
    int Function(
      Pointer<COCRStudioSDKString>,
      Pointer<COCRStudioSDKErrorMessage>,
    )
    call,
  ) {
    final out = calloc<COCRStudioSDKString>();
    try {
      run((err) => call(out, err));
      return out.ref.str_ == nullptr
          ? ''
          : out.ref.str_.cast<Utf8>().toDartString();
    } finally {
      try {
        if (out.ref.str_ != nullptr) {
          run((err) => bindings.COCRStudioSDKStringDestroy(out, err));
        }
      } finally {
        calloc.free(out);
      }
    }
  }

  /// Passes [value] to [action] as a C string and always frees it.
  static R withString<R>(String value, R Function(Pointer<Char>) action) {
    final pointer = passStringToC(value);
    try {
      return action(pointer);
    } finally {
      calloc.free(pointer);
    }
  }

  static Pointer<UnsignedChar> uint8ListToPointer(Uint8List bytes) {
    final pointer = calloc<Uint8>(bytes.length);
    final nativeBytes = pointer.asTypedList(bytes.length);
    nativeBytes.setAll(0, bytes);
    return pointer.cast<UnsignedChar>();
  }
}
