import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'ffi/ocr_bindings_generated.dart';
import 'ffi/native_library.dart';
import 'utils.dart';

export 'ffi/ocr_bindings_generated.dart'
    show COCRStudioSDKPixelFormat, COCRStudioSDKYUVFormat;

/// Calls are synchronous and block the calling isolate.
final class OCRStudioSDKImage {
  OCRStudioSDKImage._(this._box) : _ref = _setRef(_box);

  OCRStudioSDKImage(this._ref) : _box = null;

  final Pointer<COCRStudioSDKImage>? _box;
  final Pointer<COCRStudioSDKImageRef> _ref;

  /// Create empty image. Caller must [dispose].
  factory OCRStudioSDKImage.createEmpty() {
    final box = calloc<COCRStudioSDKImage>();
    try {
      Utils.run((err) => bindings.COCRStudioSDKImageCreateEmpty(box, err));
      return OCRStudioSDKImage._(box);
    } catch (_) {
      calloc.free(box);
      rethrow;
    }
  }

  /// Create image from file. [pageNumber] is 0-based.
  /// Caller must [dispose].
  factory OCRStudioSDKImage.createFromFile(
    String filename, {
    int pageNumber = 0,
    int maxWidth = 25000,
    int maxHeight = 25000,
  }) {
    final box = calloc<COCRStudioSDKImage>();
    final filenamePtr = Utils.passStringToC(filename);
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKImageCreateFromFile(
          box,
          filenamePtr,
          pageNumber,
          maxWidth,
          maxHeight,
          err,
        ),
      );
      return OCRStudioSDKImage._(box);
    } catch (_) {
      calloc.free(box);
      rethrow;
    } finally {
      calloc.free(filenamePtr);
    }
  }

  /// Create image from base64 file. Caller must [dispose].
  factory OCRStudioSDKImage.createFromBase64FileBuffer(
    String base64Data, {
    int pageNumber = 0,
    int maxWidth = 25000,
    int maxHeight = 25000,
  }) {
    final box = calloc<COCRStudioSDKImage>();
    final dataPtr = Utils.passStringToC(base64Data);
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKImageCreateFromBase64FileBuffer(
          box,
          dataPtr,
          pageNumber,
          maxWidth,
          maxHeight,
          err,
        ),
      );
      return OCRStudioSDKImage._(box);
    } catch (_) {
      calloc.free(box);
      rethrow;
    } finally {
      calloc.free(dataPtr);
    }
  }

  /// `ImageCreateFromFileBuffer`: encoded file bytes (PNG, JPEG, ...).
  /// Caller must dispose the returned object.
  factory OCRStudioSDKImage.createFromBuffer(
    Uint8List data, {
    required int width,
    required int height,
    required int bytesPerLine,
    required int channels,
  }) {
    final box = calloc<COCRStudioSDKImage>();
    final dataPtr = Utils.uint8ListToPointer(data);
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKImageCreateFromBuffer(
          box,
          dataPtr,
          data.length,
          width,
          height,
          bytesPerLine,
          channels,
          err,
        ),
      );
      return OCRStudioSDKImage._(box);
    } catch (_) {
      calloc.free(box);
      rethrow;
    } finally {
      calloc.free(dataPtr);
    }
  }

  /// `ImageCreateFromYUVSimple`. Caller must [dispose].
  factory OCRStudioSDKImage.createFromYUVSimple(
    Uint8List yuvData, {
    required int width,
    required int height,
  }) {
    final box = calloc<COCRStudioSDKImage>();
    final dataPtr = Utils.uint8ListToPointer(yuvData);
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKImageCreateFromYUVSimple(
          box,
          dataPtr,
          yuvData.length,
          width,
          height,
          err,
        ),
      );
      return OCRStudioSDKImage._(box);
    } catch (_) {
      calloc.free(box);
      rethrow;
    } finally {
      calloc.free(dataPtr);
    }
  }

  /// `ImageCreateFromFileBuffer`. Caller must [dispose].
  factory OCRStudioSDKImage.createFromFileBuffer(
    Uint8List bytes, {
    required int pageNumber,
    required int maxWidth,
    required int maxHeight,
  }) {
    final box = calloc<COCRStudioSDKImage>();
    final data = Utils.uint8ListToPointer(bytes);
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKImageCreateFromFileBuffer(
          box,
          data,
          bytes.length,
          pageNumber,
          maxWidth,
          maxHeight,
          err,
        ),
      );
      return OCRStudioSDKImage._(box);
    } catch (_) {
      calloc.free(box);
      rethrow;
    } finally {
      calloc.free(data);
    }
  }

  /// `ImageCreateFromSystemDecoderFile`: encoded file (JPEG, PNG, HEIC, ...)
  /// decoded by the mobile OS codec — Android 11+ (NDK `AImageDecoder`),
  /// iOS (ImageIO). The native side reads the file itself, so only the path
  /// crosses FFI. Unsupported on other platforms.
  /// Caller must dispose the returned object.
  factory OCRStudioSDKImage.createFromSystemDecoderFile(String path) {
    final box = calloc<COCRStudioSDKImage>();
    final pathPtr = path.toNativeUtf8();
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKImageCreateFromSystemDecoderFile(
          box,
          pathPtr.cast(),
          err,
        ),
      );
      return OCRStudioSDKImage._(box);
    } catch (_) {
      calloc.free(box);
      rethrow;
    } finally {
      calloc.free(pathPtr);
    }
  }

  /// `ImageCreateFromYUV`: camera planes, converted to RGB natively.
  /// Caller must dispose the returned object.
  factory OCRStudioSDKImage.createFromYUV({
    required Uint8List yPlane,
    required int yPlaneSize,
    required int yRowStride,
    required int yPixelStride,
    required Uint8List uPlane,
    required int uPlaneSize,
    required int uRowStride,
    required int uPixelStride,
    required Uint8List vPlane,
    required int vPlaneSize,
    required int vRowStride,
    required int vPixelStride,
    required int width,
    required int height,
    COCRStudioSDKYUVFormat yuvFormat =
        COCRStudioSDKYUVFormat.COCRStudioSDKYUVFormat_420_888,
  }) {
    final box = calloc<COCRStudioSDKImage>();
    final y = Utils.uint8ListToPointer(yPlane);
    final u = Utils.uint8ListToPointer(uPlane);
    final v = Utils.uint8ListToPointer(vPlane);
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKImageCreateFromYUV(
          box,
          y,
          yPlaneSize,
          yRowStride,
          yPixelStride,
          u,
          uPlaneSize,
          uRowStride,
          uPixelStride,
          v,
          vPlaneSize,
          vRowStride,
          vPixelStride,
          width,
          height,
          yuvFormat,
          err,
        ),
      );
      return OCRStudioSDKImage._(box);
    } catch (_) {
      calloc.free(box);
      rethrow;
    } finally {
      calloc.free(y);
      calloc.free(u);
      calloc.free(v);
    }
  }

  /// `ImageCreateFromPixelBuffer`: raw BGRA pixels. [rowStride] 0 means
  /// tightly packed rows (`width * 4`); pass the plane's `bytesPerRow` when
  /// the platform delivers padded rows.
  /// Caller must dispose the returned object.
  factory OCRStudioSDKImage.createFromPixelBuffer(
    Uint8List bytes, {
    required int width,
    required int height,
    required COCRStudioSDKPixelFormat format,
    required int bytesPerChannel,
    int rowStride = 0,
  }) {
    final box = calloc<COCRStudioSDKImage>();
    final data = Utils.uint8ListToPointer(bytes);
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKImageCreateFromPixelBuffer(
          box,
          data,
          bytes.length,
          width,
          height,
          rowStride == 0 ? width * 4 : rowStride,
          bytesPerChannel,
          format,
          err,
        ),
      );
      return OCRStudioSDKImage._(box);
    } catch (_) {
      calloc.free(box);
      rethrow;
    } finally {
      calloc.free(data);
    }
  }

  /// `ImageGetRef`: borrowed view for methods that take `ImageRef`.
  static Pointer<COCRStudioSDKImageRef> _setRef(
    Pointer<COCRStudioSDKImage>? image,
  ) {
    final out = calloc<COCRStudioSDKImageRef>();
    if (image != null) {
      Utils.run((err) => bindings.COCRStudioSDKImageGetRef(image, out, err));
    }
    return out;
  }

  /// Count of pages
  static int pagesCount(String filename) {
    final filenamePtr = Utils.passStringToC(filename);
    final out = calloc<Int>();
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKImagePagesCount(filenamePtr, out, err),
      );
      return out.value;
    } finally {
      calloc.free(filenamePtr);
      calloc.free(out);
    }
  }

  /// `ImagePageName`.
  static String pageName(String filename, int pageNumber) {
    final filenamePtr = Utils.passStringToC(filename);
    final out = calloc<COCRStudioSDKString>();
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKImagePageName(
          filenamePtr,
          pageNumber,
          out,
          err,
        ),
      );
      return Utils.ownedStringToDart(out);
    } finally {
      calloc.free(filenamePtr);
      calloc.free(out);
    }
  }

  COCRStudioSDKImageRef get ref => _ref.value;

  /// `ImageDeepCopy` → owned [OCRStudioSDKImage]. Caller must dispose it.
  OCRStudioSDKImage deepCopy() {
    final box = calloc<COCRStudioSDKImage>();
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKImageDeepCopy(_ref.value, box, err),
      );
      return OCRStudioSDKImage._(box);
    } catch (_) {
      calloc.free(box);
      rethrow;
    }
  }

  /// `ImageShallowCopy` → owned [OCRStudioSDKImage]. Caller must dispose it.
  OCRStudioSDKImage shallowCopy() {
    final box = calloc<COCRStudioSDKImage>();
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKImageShallowCopy(_ref.value, box, err),
      );
      return OCRStudioSDKImage._(box);
    } catch (_) {
      calloc.free(box);
      rethrow;
    }
  }

  /// `ImageClear`.
  void clear() =>
      Utils.run((err) => bindings.COCRStudioSDKImageClear(_ref.value, err));

  void rotateByNinety(int numRotations) => Utils.run(
    (err) => bindings.COCRStudioSDKImageRotateByNinety(
      _ref.value,
      numRotations,
      err,
    ),
  );

  void cropByRect(int x, int y, int width, int height) => Utils.run(
    (err) => bindings.COCRStudioSDKImageCropByRect(
      _ref.value,
      x,
      y,
      width,
      height,
      err,
    ),
  );

  /// `ImageExportPixelBufferLength`.
  int exportPixelBufferLength() {
    final out = calloc<Int>();
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKImageExportPixelBufferLength(
          _ref.value,
          out,
          err,
        ),
      );
      return out.value;
    } finally {
      calloc.free(out);
    }
  }

  /// `ImageExportPixelBuffer`.
  Uint8List exportPixelBuffer() {
    final lengthOut = calloc<Int>();
    final bytesOut = calloc<Int>();
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKImageExportPixelBufferLength(
          _ref.value,
          lengthOut,
          err,
        ),
      );
      final length = lengthOut.value;
      final buffer = calloc<Uint8>(length);
      try {
        Utils.run(
          (err) => bindings.COCRStudioSDKImageExportPixelBuffer(
            _ref.value,
            buffer.cast<UnsignedChar>(),
            length,
            bytesOut,
            err,
          ),
        );
        return Uint8List.fromList(buffer.asTypedList(bytesOut.value));
      } finally {
        calloc.free(buffer);
      }
    } finally {
      calloc.free(lengthOut);
      calloc.free(bytesOut);
    }
  }

  /// `ImageExportBase64JPEG`.
  String exportBase64Jpeg() {
    final out = calloc<COCRStudioSDKString>();
    try {
      Utils.run(
        (err) =>
            bindings.COCRStudioSDKImageExportBase64JPEG(_ref.value, out, err),
      );
      return Utils.ownedStringToDart(out);
    } finally {
      calloc.free(out);
    }
  }

  /// `ImageScale`.
  void scale(int width, int height) => Utils.run(
    (err) => bindings.COCRStudioSDKImageScale(_ref.value, width, height, err),
  );

  /// `ImageDeepCopyScaled` → owned image. Caller must dispose it.
  OCRStudioSDKImage deepCopyScaled(int width, int height) {
    final box = calloc<COCRStudioSDKImage>();
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKImageDeepCopyScaled(
          _ref.value,
          box,
          width,
          height,
          err,
        ),
      );
      return OCRStudioSDKImage._(box);
    } catch (_) {
      calloc.free(box);
      rethrow;
    }
  }

  /// `ImageCropByQuad`.
  void cropByQuad(String quadJson, int width, int height) {
    Utils.withString(
      quadJson,
      (quadPtr) => Utils.run(
        (err) => bindings.COCRStudioSDKImageCropByQuad(
          _ref.value,
          quadPtr,
          width,
          height,
          err,
        ),
      ),
    );
  }

  /// `ImageDeepCopyCroppedByQuad` → owned image. Caller must dispose it.
  OCRStudioSDKImage deepCopyCroppedByQuad(
    String quadJson,
    int width,
    int height,
  ) {
    final box = calloc<COCRStudioSDKImage>();
    try {
      Utils.withString(
        quadJson,
        (quadPtr) => Utils.run(
          (err) => bindings.COCRStudioSDKImageDeepCopyCroppedByQuad(
            _ref.value,
            box,
            quadPtr,
            width,
            height,
            err,
          ),
        ),
      );
      return OCRStudioSDKImage._(box);
    } catch (_) {
      calloc.free(box);
      rethrow;
    }
  }

  /// `ImageDeepCopyCroppedByRect` → owned image. Caller must dispose it.
  OCRStudioSDKImage deepCopyCroppedByRect(
    int x,
    int y,
    int width,
    int height,
  ) {
    final box = calloc<COCRStudioSDKImage>();
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKImageDeepCopyCroppedByRect(
          _ref.value,
          box,
          x,
          y,
          width,
          height,
          err,
        ),
      );
      return OCRStudioSDKImage._(box);
    } catch (_) {
      calloc.free(box);
      rethrow;
    }
  }

  /// `ImageShallowCopyCroppedByRect` → owned image. Caller must dispose it.
  OCRStudioSDKImage shallowCopyCroppedByRect(
    int x,
    int y,
    int width,
    int height,
  ) {
    final box = calloc<COCRStudioSDKImage>();
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKImageShallowCopyCroppedByRect(
          _ref.value,
          box,
          x,
          y,
          width,
          height,
          err,
        ),
      );
      return OCRStudioSDKImage._(box);
    } catch (_) {
      calloc.free(box);
      rethrow;
    }
  }

  /// `ImageDeepCopyRotatedByNinety` → owned image. Caller must dispose it.
  OCRStudioSDKImage deepCopyRotatedByNinety(int numRotations) {
    final box = calloc<COCRStudioSDKImage>();
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKImageDeepCopyRotatedByNinety(
          _ref.value,
          box,
          numRotations,
          err,
        ),
      );
      return OCRStudioSDKImage._(box);
    } catch (_) {
      calloc.free(box);
      rethrow;
    }
  }

  /// `ImageWidth`.
  int width() {
    final out = calloc<Int>();
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKImageWidth(_ref.value, out, err),
      );
      return out.value;
    } finally {
      calloc.free(out);
    }
  }

  /// `ImageHeight`.
  int height() {
    final out = calloc<Int>();
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKImageHeight(_ref.value, out, err),
      );
      return out.value;
    } finally {
      calloc.free(out);
    }
  }

  /// `ImageBytesPerLine`.
  int bytesPerLine() {
    final out = calloc<Int>();
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKImageBytesPerLine(_ref.value, out, err),
      );
      return out.value;
    } finally {
      calloc.free(out);
    }
  }

  /// `ImageChannels`.
  int channels() {
    final out = calloc<Int>();
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKImageChannels(_ref.value, out, err),
      );
      return out.value;
    } finally {
      calloc.free(out);
    }
  }

  /// `ImageOwnsPixelData`.
  bool ownsPixelData() {
    final out = calloc<Int>();
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKImageOwnsPixelData(_ref.value, out, err),
      );
      return out.value == 1;
    } finally {
      calloc.free(out);
    }
  }

  /// `ImageForcePixelDataOwnership`.
  void forcePixelDataOwnership() => Utils.run(
    (err) =>
        bindings.COCRStudioSDKImageForcePixelDataOwnership(_ref.value, err),
  );

  /// `ImageDestroy`.
  void dispose() {
    if (_box != null) {
      try {
        Utils.run((err) => bindings.COCRStudioSDKImageDestroy(_box, err));
      } finally {
        calloc.free(_box);
      }
    }
  }
}
