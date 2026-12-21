import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class ErrorStreamBanner extends StatelessWidget {
  final ValueListenable<String?> listenable;

  const ErrorStreamBanner({required this.listenable, super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: listenable,
      builder: (context, error, _) {
        if (error == null || error.isEmpty) {
          return const SizedBox.shrink();
        }
        return Material(
          color: Colors.red.shade700,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              error,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
          ),
        );
      },
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({
    required this.message,
    super.key,
    this.title = 'Something went wrong',
  });

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (message.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.error, fontSize: 14),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
