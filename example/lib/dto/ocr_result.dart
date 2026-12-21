import 'quad_data.dart';

/// Parsed `OCRStudioSDKResult.serialize()` JSON. Plain data: it crosses the
/// isolate boundary from the worker to the UI.
class OcrResult {
  /// `true` only when there is at least one target and every target is final.
  /// An empty result means the session has not found a document yet.
  final bool isAllTargetsFinal;

  /// Found documents, faces, or text blocks.
  final List<OcrTarget> targets;

  OcrResult({required this.isAllTargetsFinal, required this.targets});

  factory OcrResult.fromJson(Map<String, dynamic> json) {
    final targets = [
      for (final x in json['targets'] as List)
        OcrTarget.fromJson(x as Map<String, dynamic>),
    ];
    return OcrResult(
      isAllTargetsFinal:
          targets.isNotEmpty && json['isAllTargetsFinal'] as bool,
      targets: targets,
    );
  }
}

/// One target inside [OcrResult]: a document, face, page, or text block.
class OcrTarget {
  final OcrDescription description;

  /// The SDK finished this target and is not waiting for more frames or a second side.
  final bool isFinal;

  /// What fields target contain, for example: `string`, `image`, `page`, `template`.
  ///
  /// The exact keys depend on the session type and the document mask.
  final Map<String, dynamic> items;

  OcrTarget({
    required this.description,
    required this.isFinal,
    required this.items,
  });

  factory OcrTarget.fromJson(Map<String, dynamic> json) => OcrTarget(
    description: OcrDescription.fromJson(
      json['description'] as Map<String, dynamic>,
    ),
    isFinal: json['isFinal'] as bool,
    items: json['items'] as Map<String, dynamic>,
  );

  Map<String, dynamic>? itemGroup(String group) {
    final raw = items[group];
    if (raw is! Map) {
      return null;
    }
    return Map<String, dynamic>.from(raw);
  }

  Map<String, dynamic>? field(String group, String key) {
    final raw = itemGroup(group)?[key];
    if (raw is! Map) {
      return null;
    }
    return Map<String, dynamic>.from(raw);
  }

  Object? fieldValue(String group, String key) => field(group, key)?['value'];

  String? stringValue(String key) {
    final value = fieldValue('string', key);
    if (value == null) {
      return null;
    }
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  String? imageBase64(String key) {
    final value = field('image', key)?['image_base64'];
    if (value == null) {
      return null;
    }
    final text = value.toString();
    return text.isEmpty ? null : text;
  }

  /// Field and document quads for an overlay on the preview.
  ///
  /// Looks through every [OcrDescription.itemTypes] group. Points come from
  /// `field_geometry.line_quads`, `field_geometry.quad`, and from fields whose
  /// `value` is itself a list of points.
  List<QuadData> getQuads() {
    final List<QuadData> quads = [];
    for (final itemType in description.itemTypes) {
      final item = items[itemType];
      if (item is! Map) {
        continue;
      }
      item.forEach((key, value) {
        if (value is! Map) {
          return;
        }
        final val = Map<String, dynamic>.from(value);
        if (val.containsKey('field_geometry')) {
          final fieldGeometry = val['field_geometry'];
          if (fieldGeometry is! Map) {
            return;
          }
          final geometry = Map<String, dynamic>.from(fieldGeometry);
          if (geometry.containsKey('line_quads')) {
            final lineQuads = geometry['line_quads'] as List<Object?>? ?? [];
            for (final quadData in lineQuads) {
              final points = QuadData.parsePointsFromJson(quadData);
              if (points.isNotEmpty) {
                quads.add(QuadData(points: points));
              }
            }
          }

          if (geometry.containsKey('quad')) {
            final quad = geometry['quad'] as List<Object?>? ?? [];
            final points = QuadData.parsePointsFromJson(quad);
            if (points.isNotEmpty) {
              quads.add(QuadData(points: points));
            }
          }
        } else if (val.containsKey('value') && val['value'] is List<dynamic>) {
          final points = QuadData.parsePointsFromJson(val['value']);
          if (points.isNotEmpty) {
            quads.add(QuadData(points: points));
          }
        }
      });
    }
    return quads;
  }
}

class OcrDescription {
  /// General target type from the config, for example a document or a face.
  final String targetType;

  /// Concrete type, once the config has picked a specific template.
  final String? specificType;

  /// `1` when this document type has RFID. Otherwise `0` or `null`.
  final int? specificTypeHasRfid;

  /// Display name for the UI. May be missing.
  final String? specificTypeDisplayName;

  /// Hint for the user: flip the document, turn the head, and so on.
  ///
  /// `none` or an empty string means there is no hint.
  final String? instructionCode;

  /// Group names inside [OcrTarget.items] where fields and quads should be looked up.
  final List<String> itemTypes;

  /// Extra template attributes.
  final Map<String, dynamic>? attributes;

  OcrDescription({
    required this.targetType,
    required this.specificType,
    required this.specificTypeHasRfid,
    required this.specificTypeDisplayName,
    required this.instructionCode,
    required this.itemTypes,
    required this.attributes,
  });

  factory OcrDescription.fromJson(Map<String, dynamic> json) => OcrDescription(
    targetType: json['target_type'] as String,
    specificType: json['specific_type'] as String?,
    specificTypeHasRfid: json['specific_type_has_rfid'] as int?,
    specificTypeDisplayName: json['specific_type_display_name'] as String?,
    instructionCode: json['instruction_code'] as String?,
    itemTypes: List<String>.from(json['item_types'] as List),
    attributes: json['attributes'] as Map<String, dynamic>?,
  );
}
