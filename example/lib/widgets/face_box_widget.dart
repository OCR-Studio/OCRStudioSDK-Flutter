import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

class FaceBoxWidget extends StatelessWidget {
  final String label;

  /// `String` file path or `Uint8List` encoded bytes.
  final Object? faceData;
  final VoidCallback onGallery;
  final VoidCallback onCamera;

  const FaceBoxWidget({
    required this.label,
    required this.faceData,
    required this.onGallery,
    required this.onCamera,
    super.key,
  });

  Widget? _buildImageWidget() {
    return switch (faceData) {
      final String path => Image.file(File(path), fit: BoxFit.cover),
      final Uint8List bytes => Image.memory(bytes, fit: BoxFit.cover),
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final imageWidget = _buildImageWidget();

    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: const Color(0xFFE0E0E0),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.black26),
      ),
      child: Column(
        children: [
          Expanded(
            child: Container(
              height: 100,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(6),
              ),
              clipBehavior: Clip.antiAlias,
              alignment: Alignment.center,
              child:
                  imageWidget ??
                  Text(label, style: const TextStyle(color: Colors.black54)),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                constraints: const BoxConstraints(),
                padding: const EdgeInsets.all(4),
                icon: const Icon(Icons.upload_file, size: 20),
                onPressed: onGallery,
                tooltip: "Gallery",
              ),
              Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: Colors.black87,
                ),
              ),
              IconButton(
                constraints: const BoxConstraints(),
                padding: const EdgeInsets.all(4),
                icon: const Icon(Icons.camera_alt, size: 20),
                onPressed: onCamera,
                tooltip: "Camera",
              ),
            ],
          ),
        ],
      ),
    );
  }
}
