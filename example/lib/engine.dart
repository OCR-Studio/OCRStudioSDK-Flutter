import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:ocrstudiosdk_flutter/external.dart';
import 'package:stream_channel/isolate_channel.dart';

import 'dto/image_data.dart';
import 'dto/ocr_result.dart';
import 'engine_worker.dart';

/// Config description JSON parsed during [Engine.init].
typedef Config = Map<String, Object?>;

/// UI side of the engine. Spawns the worker isolate, sends it commands and
/// waits for the answers. All native `OCRStudioSDK*` objects live in the
/// worker (see engine_worker.dart); this class owns the session recipes and
/// command transport.
///
/// Every product flow is the same pipeline, mirrored by the stage numbers
/// in the worker:
///   init → createSession → process* (×N) → closeSession
class Engine {
  Engine._();

  /// The one engine for the app.
  static final instance = Engine._();

  /// JSON of what the loaded config can do: document groups, masks, session
  /// types. Empty until [init] completes.
  Config config = {};

  /// Version of the native C library. Empty until [init] completes.
  var version = '';

  /// `true` when `assets/kyc_config.json` was found and loaded, so the
  /// two-sided flow is available. Valid after [init] completes.
  var twoSidedAvailable = false;

  /// Test knob: `false` disables `fraud_attempt` fields in recognition
  /// results (and `currentDate`, which is only needed for fraud checks).
  var fraudAttemptEnabled = const bool.fromEnvironment("FRAUD_ATTEMPT_ENABLED");

  Isolate? _isolate;
  IsolateChannel<Map<String, dynamic>>? _channel;
  ReceivePort? _channelPort;
  ReceivePort? _errorPort;
  ReceivePort? _exitPort;

  Completer<Object?>? _pendingRequest;
  Object? _terminalFailure;
  var _disposing = false;
  Future<void>? _init;

  // ── Config description ────────────────────────────────────────────────────

  /// Session types the loaded config supports, e.g. `document_recognition`.
  Set<String> get sessionTypes {
    final raw = config[EngineFieldKeys.sessionTypes];
    return raw is List ? raw.map((e) => e.toString()).toSet() : {};
  }

  /// Document masks grouped by `target_group_type` (the "mode").
  Map<String, List<String>> get masks =>
      _groupValues(EngineFieldKeys.targetMasksKey);

  /// Concrete target names grouped by mode; each entry ends with the
  /// `a:b:c` combination mask.
  Map<String, List<String>> get targets =>
      _groupValues(EngineFieldKeys.targets)
          .map((key, values) => MapEntry(key, [...values, values.join(':')]));

  Map<String, List<String>> _groupValues(String listKey) {
    final result = <String, List<String>>{};

    final targetGroupsRaw = config[EngineFieldKeys.targetGroups];
    if (targetGroupsRaw is! List) {
      return result;
    }

    for (final group in targetGroupsRaw) {
      if (group is! Map) {
        continue;
      }
      final mode = group[EngineFieldKeys.targetGroupTypeKey]?.toString() ?? '';
      final raw = group[listKey];
      if (mode.isEmpty || raw is! List) {
        continue;
      }

      final values = raw.map((item) => item.toString()).toList();
      result.update(
        mode,
        (existing) => existing..addAll(values),
        ifAbsent: () => values,
      );
    }
    return result;
  }

  // ── 1–2. SPAWN + INIT ─────────────────────────────────────────────────────

  /// Reads the config assets, starts the worker and waits for its init
  /// answer. Assets are read here because `rootBundle` only works in the root
  /// isolate. A failure is terminal for this Engine instance; restart the app
  /// to try again.
  Future<void> init() {
    final failure = _terminalFailure;
    if (failure != null) {
      return Future<void>.error(failure);
    }
    return _init ??= _start();
  }

  Future<void> _start() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final configPath = manifest.listAssets().firstWhere(
        (key) => key.startsWith('assets/config/') && key.endsWith('.ocr'),
      );
      final configBytes = await rootBundle.load(configPath);
      ByteData? kycConfig;
      try {
        kycConfig = await rootBundle.load('assets/kyc_config.json');
      } catch (e) {
        debugPrint('Two-sided config unavailable: $e');
      }

      _errorPort = ReceivePort()..listen(_onIsolateError);
      _exitPort = ReceivePort()..listen((_) => _onIsolateExit());
      _channelPort = ReceivePort();
      _channel = IsolateChannel<Map<String, dynamic>>.connectReceive(
        _channelPort!,
      );
      _channel!.stream.listen(_onMessage);

      _isolate = await Isolate.spawn(
        engineIsolateMain,
        _channelPort!.sendPort,
        onError: _errorPort!.sendPort,
        onExit: _exitPort!.sendPort,
        errorsAreFatal: true,
      );

      final info = await _call<Map>(
        EngineCommand.init,
        args: {
          'config': TransferableTypedData.fromList([configBytes]),
          if (kycConfig != null)
            'kycConfig': TransferableTypedData.fromList([kycConfig]),
        },
        timeout: const Duration(minutes: 2),
      );
      config = Map<String, Object?>.from(
        jsonDecode(info['description'] as String) as Map,
      );
      version = info['version'] as String;
      twoSidedAvailable = info['twoSided'] as bool;
    } catch (e) {
      debugPrint('Engine.init failed: $e');
      final failure = OCRStudioSDKException.from(e);
      _terminalFailure = failure;
      _cleanup();
      throw failure;
    }
  }

  // ── 3. SESSION ────────────────────────────────────────────────────────────

  /// Creates a photo/gallery document recognition session.
  ///
  /// [oneShotKyc] is only supported by the `many_id` config.
  Future<void> createDocumentSession({
    required String mode,
    required List<String> masks,
    bool oneShotKyc = false,
  }) => _createSession({
    'session_type': 'document_recognition',
    'target_group_type': mode,
    'target_masks': masks,
    'output_modes': 'field_geometry',
    'options': _recognitionOptions(
      sessionTimeout: '5.0',
      oneShotKyc: oneShotKyc,
    ),
  });

  /// Creates a single-image text recognition session.
  Future<void> createTextSession({
    required String mode,
    required List<String> masks,
  }) => _createSession({
    'session_type': 'text_recognition',
    'target_group_type': mode,
    'target_masks': masks,
  });

  /// Creates a camera document recognition session.
  ///
  /// [twoSided] attaches `kyc_config.json` and extends the session timeout.
  Future<void> createVideoSession({
    required String mode,
    required List<String> masks,
    bool twoSided = false,
  }) => _createSession({
    'session_type': 'video_recognition',
    'target_group_type': mode,
    'target_masks': masks,
    'output_modes': 'field_geometry',
    'options': _recognitionOptions(sessionTimeout: twoSided ? '10.0' : '5.0'),
  }, twoSided: twoSided);

  /// Creates a liveness detection session.
  Future<void> createLivenessSession() => _createSession({
    'session_type': 'liveness_detection',
    'target_group_type': 'default',
    'output_modes': 'field_geometry',
  });

  /// Creates a face matching session.
  Future<void> createFaceMatchingSession() => _createSession({
    'session_type': 'face_matching',
    'target_group_type': 'default',
  });

  Future<void> _createSession(
    Map<String, Object?> jsonParams, {
    bool twoSided = false,
  }) => _call<Object?>(
    EngineCommand.createSession,
    args: {'jsonParams': jsonParams, 'twoSided': twoSided},
    timeout: const Duration(minutes: 2),
  );

  Map<String, Object?> _recognitionOptions({
    required String sessionTimeout,
    bool oneShotKyc = false,
  }) => {
    'extractTemplateImages': 'true',
    if (fraudAttemptEnabled) 'fraudAttemptEnabled': '$fraudAttemptEnabled',
    if (fraudAttemptEnabled)
      'currentDate': DateFormat('dd.MM.yyyy').format(DateTime.now()),
    'oneShotKYCEnabled': '$oneShotKyc',
    'sessionTimeout': sessionTimeout,
  };

  // ── 4–6. IMAGE → PROCESS → RESULT ─────────────────────────────────────────

  /// Recognizes an image file in the current session.
  ///
  /// [image] is either a `String` path to an encoded image file (the native
  /// side reads and decodes it itself) or the encoded file contents as
  /// `Uint8List`. Use [processFrame] for camera frames.
  Future<OcrResult> processImage(Object image) =>
      _call<OcrResult>(EngineCommand.processImage, args: {'image': image});

  /// Feeds one raw camera frame into the current session.
  ///
  /// A target may still be unfinished: check [OcrResult.isAllTargetsFinal].
  /// [numRotations] is how many times to rotate the frame by 90 degrees
  /// clockwise. [cropRect], when set, is x, y, width, height in frame pixels.
  Future<OcrResult> processFrame(
    ImageData image,
    int numRotations, {
    List<int>? cropRect,
  }) => _call<OcrResult>(
    EngineCommand.processFrame,
    args: {
      'frame': image,
      'numRotations': numRotations,
      'cropRect': ?cropRect,
    },
  );

  /// Adds structured data (for example the NFC chip data) to the current
  /// session. This is not an image.
  Future<OcrResult> processData(Map<String, Object?> json) =>
      _call<OcrResult>(EngineCommand.processData, args: {'data': json});

  /// Feeds NFC chip data into the current document session and answers with
  /// the updated result.
  Future<OcrResult> processNfc({
    required String docType,
    required String mrz,
    String? photoBase64,
  }) => processData({
    EngineFieldKeys.docType: docType,
    EngineFieldKeys.physicalFields: {
      EngineFieldKeys.rfidMrz: {
        EngineFieldKeys.value: mrz,
        EngineFieldKeys.type: 'String',
      },
      if (photoBase64 != null)
        EngineFieldKeys.rfidPhoto: {
          EngineFieldKeys.value: photoBase64,
          EngineFieldKeys.type: 'Image',
        },
    },
  });

  // ── 7. CLEANUP ────────────────────────────────────────────────────────────

  /// Destroys the current session. The worker stays ready for the next one.
  Future<void> closeSession() => _call<Object?>(EngineCommand.closeSession);

  /// Unloads the native library and stops the worker. [init] can start it
  /// again unless a worker or initialization failure was recorded.
  Future<void> dispose() async {
    try {
      if (_channel != null) {
        _disposing = true;
        await _call<Object?>(EngineCommand.dispose);
      }
    } catch (e) {
      debugPrint('Engine.dispose error: $e');
      _terminalFailure ??= OCRStudioSDKException.from(e);
    } finally {
      _cleanup();
      _disposing = false;
    }
  }

  // ── Transport ─────────────────────────────────────────────────────────────

  /// Sends a command to the worker and waits for the answer.
  Future<T> _call<T>(
    EngineCommand command, {
    Map<String, dynamic>? args,
    Duration timeout = const Duration(seconds: 30),
  }) {
    final channel = _channel;
    if (channel == null) {
      throw StateError('Worker is not running. Call init() first.');
    }
    if (_pendingRequest != null) {
      throw StateError('A worker request is already in progress.');
    }
    final completer = Completer<Object?>();
    _pendingRequest = completer;
    channel.sink.add({'command': command, 'args': args ?? {}});
    return completer.future
        .timeout(
          timeout,
          onTimeout: () =>
              throw TimeoutException('Command "${command.name}" timed out'),
        )
        .then((value) => value as T);
  }

  void _onMessage(dynamic message) {
    final completer = _pendingRequest;
    _pendingRequest = null;
    if (completer == null) {
      return;
    }
    final response = Map<String, Object?>.from(message as Map);
    if (response['success'] == true) {
      completer.complete(response['result']);
    } else {
      completer.completeError(
        OCRStudioSDKException.from(response['error'] as String),
      );
    }
  }

  void _onIsolateError(dynamic message) => debugPrint(
    'Worker isolate error: ${message is List ? message.first : message}',
  );

  void _onIsolateExit() {
    _channel = null;
    _failPending('Worker isolate exited');
    if (!_disposing) {
      _terminalFailure ??= StateError('Worker isolate exited');
    }
  }

  void _failPending(Object error) {
    final completer = _pendingRequest;
    _pendingRequest = null;
    completer?.completeError(error);
  }

  void _cleanup() {
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    unawaited(_channel?.sink.close());
    _channel = null;
    _channelPort?.close();
    _errorPort?.close();
    _exitPort?.close();
    _channelPort = _errorPort = _exitPort = null;
    _init = null;
    _failPending('Worker stopped');
  }
}

// ── Session contract ────────────────────────────────────────────────────────
// Keys shared by the UI and the worker. They describe what the JSON in
// `processData` and the config description means. Session JSON is assembled
// by the product-specific methods on Engine.

abstract final class EngineFieldKeys {
  static const docType = 'doc_type';
  static const physicalFields = 'physical_fields';
  static const rfidMrz = 'rfid_mrz';
  static const rfidPhoto = 'rfid_photo';
  static const value = 'value';
  static const type = 'type';

  static const targetGroups = 'target_groups';
  static const targetGroupTypeKey = 'target_group_type';
  static const targetMasksKey = 'target_masks';
  static const targets = 'targets';
  static const sessionTypes = 'session_types';
}
