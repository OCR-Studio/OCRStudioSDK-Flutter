import 'dart:io';

/// Blocks the build while the license signature is still a placeholder.
/// The signature lives in `lib/engine_worker.dart` (_signature).
void main() {
  final scriptDir = File(Platform.script.toFilePath()).parent;
  final sourceFile = File('${scriptDir.parent.path}/lib/engine_worker.dart');

  if (!sourceFile.existsSync()) {
    print('ERROR: ${sourceFile.path} not found');
    exit(1);
  }

  const placeholder = 'INSERT_SIGNATURE_FROM_README';

  final signature = RegExp(r'_signature\s*=\s*"([^"]*)"')
      .firstMatch(sourceFile.readAsStringSync())
      ?.group(1);

  if (signature != null && signature.isNotEmpty && signature != placeholder) {
    exit(0);
  }

  final absolutePath = sourceFile.absolute.path;

  print(
    '\x1B[31m ==========================================================\x1B[0m',
  );
  print(' \x1B[31m COMPILATION BLOCKED: Missing real SIGNATURE!\x1B[0m');
  print(
    '\x1B[31m ==========================================================\x1B[0m',
  );
  print(' Put your license signature into _signature in:');
  print('Click to open local file -> (file://$absolutePath)');
  print('\x1B[31m Please fix the signature and run the build again.\x1B[0m');
  print(
    '\x1B[31m ==========================================================\x1B[0m',
  );
  exit(1);
}
