# How to use the library

The Flutter package wraps the native C library. Apps import only the public API:

```dart
import 'package:ocrstudiosdk_flutter/external.dart';
```

The package is a thin mirror of the C++ API: every class owns a native object and releases it in `dispose()`. Calls are synchronous and block the calling isolate, so heavy work belongs in a dedicated isolate. In the example this is the worker (`example/lib/engine_worker.dart`): it is the sole owner of native objects, and the UI talks to it through `Engine` (`example/lib/engine.dart`) with plain `Future`s.

## Running the example

1. The config (`*.ocr`) is located in `example/assets/config`. There must be exactly one file: the app takes the first one in the folder, the name does not matter.
2. In `example/lib/engine_worker.dart`, substitute your license signature into `_signature`. Without it the config loads, but `createSession` will fail.
3. Provide the C library:
   - Android: `.so` in `android/src/main/jniLibs/<abi>/libcocrstudiosdk.so`
   - iOS: prebuilt `cocrstudiosdk.xcframework` (slices `ios-arm64` + `ios-arm64_x86_64-simulator`) in `ios/ocrstudiosdk_flutter/`. It is built in the native repository; this package ships a ready-made one.
4. Enable the flag constants in code if needed:
   - the **Fraud attempt** checkbox on the main screen — extra fields during recognition (stored on `Engine.fraudAttemptEnabled`).
   - `_oneShotKycEnabled` and `_twoSidedEnabled` (`lib/screen/main_screen.dart`) — one-shot KYC (enable only for the `many_id` config, otherwise the SDK may return an error) and the two-sided scan entry (also requires `assets/kyc_config.json`; without it, regular scanning still works).
5. From the `example` folder:

```bash
flutter run
```

## Adding it to your app

In your app's `pubspec.yaml`:

```yaml
dependencies:
  ocrstudiosdk_flutter:
    path: ../ocrstudiosdk_flutter
```

Put the config into your app's assets and declare the directory under `flutter.assets`. The native `.so` / xcframework are wired the same way as in the example: this package is an FFI plugin, so the library lives in the plugin's own `android` and `ios` directories.

## Classes

| Class                                                     | What it is                                                                                                                      |
| --------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------- |
| `OCRStudioSDKInstance`                                    | Loaded engine. `createFromBuffer` (from `*.ocr` config bytes), `description`, `libraryVersion`, `createSession`, `dispose`.     |
| `OCRStudioSDKSession`                                     | Recognition session. `processImage`, `processData`, `currentResult`, `registerConfig`, `reset`, `suspend`, `resume`, `dispose`. |
| `OCRStudioSDKImage`                                       | Image: `fromFileBuffer`, `fromYUV`, `fromBgra`, `rotateByNinety`, `cropByRect`, `dispose`.                                      |
| `OCRStudioSDKProcessingConfig`                            | Multi-step scenario config (`fromBuffer`, `fromJson`).                                                                          |
| `OCRStudioSDKResult` / `Target` / `Item` / `ItemIterator` | The result and its tree. Traverse via `targetByIndex`, `item`, `itemsBegin`/`itemsEnd`, or `serialize()` as a single JSON.      |

## Minimal scenario

```dart
final instance = OCRStudioSDKInstance.createFromBuffer(configBytes, {});
final session = instance.createSession(signature, {
  'session_type': 'document_recognition',
  'target_group_type': 'default',
  'target_masks': ['*'],
});
final image = OCRStudioSDKImage.fromFileBuffer(fileBytes);
try {
  session.processImage(image);
  final result = session.currentResult();
  try {
    print(result.serialize()); // or traverse via targetByIndex / itemsBegin
  } finally {
    result.dispose();
  }
} finally {
  image.dispose();
  session.dispose();
  instance.dispose();
}
```

## Ownership and cleanup

- Everything created through `create*`/`from*` must be released with `dispose()`.
- `OCRStudioSDKResult`, `Target` and `Item` are borrowed references: `dispose()` only releases the reference; the native data belongs to the session. Do not use them after `session.dispose()` or the next processing call.
- `OCRStudioSDKResult.allTargetsFinal` is a native flag. It is also `true` for an empty result; check `targetsCount > 0` as well.
- Native-layer errors arrive as `OCRStudioSDKException`.

## Example

Result JSON parsing (`OcrResult`, `getQuads`, `stringValue`), camera frame handling (`ImageData`) and the UI↔worker protocol live in `example/lib`, not in the plugin: the field format depends on the config.

