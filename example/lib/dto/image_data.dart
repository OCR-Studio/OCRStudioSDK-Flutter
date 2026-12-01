import 'dart:isolate';
import 'dart:typed_data';

import 'package:camera/camera.dart';

/// A camera frame sent from the UI isolate to the worker.
///
/// Planes are [TransferableTypedData]: SendPort moves their backing stores
/// into the worker instead of copying megabytes per frame. The materialized
/// [Uint8List] views are computed lazily — exactly once, on the worker side.
abstract class ImageData {
  final int width;
  final int height;

  ImageData({required this.width, required this.height});

  /// Maps a frame from `CameraController.startImageStream`; `null` for
  /// formats the worker cannot read.
  static ImageData? fromCamera(CameraImage image) {
    final planes = image.planes;
    TransferableTypedData bytesOf(Plane p) =>
        TransferableTypedData.fromList([p.bytes]);
    return switch (image.format.group) {
      ImageFormatGroup.yuv420 when planes.length >= 3 => YUVImageData(
        yPlane: bytesOf(planes[0]),
        yPlaneRowStride: planes[0].bytesPerRow,
        yPlanePixelStride: planes[0].bytesPerPixel ?? 1,
        uPlane: bytesOf(planes[1]),
        uPlaneRowStride: planes[1].bytesPerRow,
        uPlanePixelStride: planes[1].bytesPerPixel ?? 1,
        vPlane: bytesOf(planes[2]),
        vPlaneRowStride: planes[2].bytesPerRow,
        vPlanePixelStride: planes[2].bytesPerPixel ?? 1,
        width: image.width,
        height: image.height,
      ),
      ImageFormatGroup.bgra8888 when planes.isNotEmpty => BgraImageData(
        bytes: bytesOf(planes[0]),
        bytesPerLine: planes[0].bytesPerRow,
        width: image.width,
        height: image.height,
      ),
      _ => null,
    };
  }
}

class BgraImageData extends ImageData {
  /// Buffer of at least `bytesPerLine * height` bytes, pixels in BGRA order.
  final TransferableTypedData bytes;

  /// Bytes per line; 0 means tightly packed `width * 4`.
  final int bytesPerLine;

  BgraImageData({
    required this.bytes,
    required super.width,
    required super.height,
    this.bytesPerLine = 0,
  });

  /// The plane materialized in the receiving isolate.
  late final Uint8List bgra = bytes.materialize().asUint8List();
}

class YUVImageData extends ImageData {
  /// Luma plane.
  final TransferableTypedData yPlane;

  /// Y row step in bytes (`bytesPerRow`).
  final int yPlaneRowStride;

  /// Y pixel step. Usually 1 when the camera did not report a value.
  final int yPlanePixelStride;

  /// U plane.
  final TransferableTypedData uPlane;

  /// U row step in bytes.
  final int uPlaneRowStride;

  /// U pixel step. Often 2 for semi-planar NV21-like buffers.
  final int uPlanePixelStride;

  /// V plane.
  final TransferableTypedData vPlane;

  /// V row step in bytes.
  final int vPlaneRowStride;

  /// V pixel step.
  final int vPlanePixelStride;

  YUVImageData({
    required this.yPlane,
    required this.yPlaneRowStride,
    required this.yPlanePixelStride,
    required this.uPlane,
    required this.uPlaneRowStride,
    required this.uPlanePixelStride,
    required this.vPlane,
    required this.vPlaneRowStride,
    required this.vPlanePixelStride,
    required super.width,
    required super.height,
  });

  /// The planes materialized in the receiving isolate.
  late final Uint8List yBytes = yPlane.materialize().asUint8List();
  late final Uint8List uBytes = uPlane.materialize().asUint8List();
  late final Uint8List vBytes = vPlane.materialize().asUint8List();
}
