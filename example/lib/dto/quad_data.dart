import 'dart:ui' show Size;

/// A point in frame pixels. The origin is the top-left corner of the image
/// that was sent to the SDK, after rotation.
class QuadPoint {
  /// Horizontal axis, left to right.
  final double x;

  /// Vertical axis, top to bottom.
  final double y;

  const QuadPoint(this.x, this.y);
}

/// A field or document quad in the source frame coordinates.
class QuadData {
  final List<QuadPoint> points;

  QuadData({required this.points});

  /// Reads points from a list of `[x, y]` pairs.
  ///
  /// Short or non-numeric entries are skipped. A non-list yields an empty
  /// result. [OcrTarget.getQuads] reads `quad` and `line_quads` this way.
  static List<QuadPoint> parsePointsFromJson(Object? jsonData) {
    final points = <QuadPoint>[];

    if (jsonData is List) {
      for (final point in jsonData) {
        if (point is List && point.length >= 2) {
          final x = point[0] as num?;
          final y = point[1] as num?;
          if (x != null && y != null) {
            points.add(QuadPoint(x.toDouble(), y.toDouble()));
          }
        }
      }
    }

    return points;
  }
}

/// Quads plus the size of the frame they refer to, for the camera overlay.
class QuadOverlayData {
  final List<QuadData> quads;
  final Size sourceSize;

  const QuadOverlayData({required this.quads, required this.sourceSize});

  static const empty = QuadOverlayData(quads: [], sourceSize: Size.zero);

  bool get isEmpty => quads.isEmpty || sourceSize == Size.zero;
}
