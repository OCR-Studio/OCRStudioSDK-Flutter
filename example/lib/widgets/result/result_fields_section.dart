import 'dart:convert';

import 'package:flutter/material.dart';

enum ResultFieldKind { string, image }

class ResultFieldsSection extends StatelessWidget {
  final String title;
  final Map<String, dynamic> fields;
  final ResultFieldKind kind;

  const ResultFieldsSection({
    required this.title,
    required this.fields,
    required this.kind,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    if (fields.isEmpty) {
      return const SizedBox.shrink();
    }

    final entries = fields.entries.toList();
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 0, 10),
            child: Text(
              title,
              textAlign: TextAlign.left,
              style: const TextStyle(fontSize: 22),
            ),
          ),
        ),
        const Divider(height: 8, thickness: 2),
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: entries.length,
          itemBuilder: (context, index) {
            final entry = entries[index];
            final value = entry.value;
            if (value is! Map) {
              return const SizedBox.shrink();
            }
            final data = Map<dynamic, dynamic>.from(value);
            return switch (kind) {
              ResultFieldKind.string => _StringFieldTile(
                fieldKey: entry.key,
                field: data,
              ),
              ResultFieldKind.image => _ImageFieldTile(field: data),
            };
          },
          separatorBuilder: (_, _) => const Divider(height: 8),
        ),
      ],
    );
  }
}

class _StringFieldTile extends StatelessWidget {
  final String fieldKey;
  final Map<dynamic, dynamic> field;

  const _StringFieldTile({required this.fieldKey, required this.field});

  @override
  Widget build(BuildContext context) {
    final attributes = field['attributes'];
    return ListTile(
      minLeadingWidth: 16,
      visualDensity: VisualDensity.compact,
      minVerticalPadding: 0,
      leading: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          field['accepted'] == true
              ? const Icon(Icons.lens, color: Colors.green, size: 12)
              : const Icon(Icons.lens, color: Colors.red, size: 12),
        ],
      ),
      title: Text('${field['value'] ?? ''}'),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 2, 0, 5),
            child: Text(fieldKey),
          ),
          if (attributes is Map)
            _AttributesList(attributes: Map<dynamic, dynamic>.from(attributes)),
        ],
      ),
    );
  }
}

class _ImageFieldTile extends StatelessWidget {
  final Map<dynamic, dynamic> field;

  const _ImageFieldTile({required this.field});

  @override
  Widget build(BuildContext context) {
    Widget imageWidget;
    try {
      final base64Data = field['image_base64'] as String?;
      if (base64Data == null || base64Data.isEmpty) {
        imageWidget = const Text('Image unavailable');
      } else {
        imageWidget = Image.memory(
          base64.decode(base64Data),
          height: 150,
          fit: BoxFit.contain,
        );
      }
    } catch (_) {
      imageWidget = const Text('Failed to decode image');
    }

    return ListTile(
      minLeadingWidth: 16,
      visualDensity: VisualDensity.compact,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [imageWidget],
      ),
      subtitle: Text('${field['name'] ?? ''}'),
    );
  }
}

class _AttributesList extends StatelessWidget {
  final Map<dynamic, dynamic> attributes;

  const _AttributesList({required this.attributes});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: attributes.entries
          .map(
            (entry) => Container(
              decoration: BoxDecoration(
                color: Colors.black12,
                borderRadius: BorderRadius.circular(6),
              ),
              padding: const EdgeInsets.fromLTRB(4, 2, 4, 3),
              margin: const EdgeInsets.fromLTRB(0, 0, 0, 3),
              child: Text(' ${entry.key} : ${entry.value} '),
            ),
          )
          .toList(),
    );
  }
}
