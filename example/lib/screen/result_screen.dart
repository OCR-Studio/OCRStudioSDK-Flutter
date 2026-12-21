import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_nfc_kit/flutter_nfc_kit.dart';
import 'package:ocrstudiosdk_flutter_example/widgets/error_widget.dart';

import '../dto/ocr_result.dart';
import '../widgets/face_compare_panel.dart';
import '../widgets/result/doc_nfc_actions.dart';
import '../widgets/result/result_fields_section.dart';

/// What the caller hands to [ResultScreen]; also the value camera flows pop
/// back to the main screen.
class ResultScreenArgs {
  /// Recognition result to display. `null` for the liveness flow, which
  /// reports a [simpleValue] instead.
  final OcrResult? result;
  final bool hasFaceMatching;
  final bool enableNfc;

  // for liveness, to show some simple result
  final String? simpleValue;

  const ResultScreenArgs({
    this.result,
    this.hasFaceMatching = false,
    this.enableNfc = false,
    this.simpleValue,
  });
}

/// Universal result screen: string/image/fraud fields, optional NFC.
class ResultScreen extends StatefulWidget {
  final ResultScreenArgs args;

  const ResultScreen(this.args, {super.key});

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  var _nfcAvailable = false;

  /// The worker session feeding this screen stays open while it is shown:
  /// NFC verification pushes an updated result through [DocNfcActions].
  late OcrResult? _result = widget.args.result;
  final _error = ValueNotifier<String?>(null);

  @override
  void initState() {
    super.initState();
    if (widget.args.enableNfc) {
      _checkNfc();
    }
  }

  Future<void> _checkNfc() async {
    try {
      final availability = await FlutterNfcKit.nfcAvailability;
      if (mounted) {
        setState(() {
          _nfcAvailable = availability == NFCAvailability.available;
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final simple = widget.args.simpleValue;
    final result = _result;
    return Scaffold(
      appBar: AppBar(title: const Text('Result')),
      body: SingleChildScrollView(
        child: Column(
          children: [
            ErrorStreamBanner(listenable: _error),
            Container(
              child: simple != null
                  ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Value: $simple',
                    style: const TextStyle(fontSize: 18),
                    textAlign: TextAlign.center,
                  ),
                ),
              )
                  : switch (result?.targets) {
                null || [] => const _NoDocument(),
                [final target] =>
                    _TargetResult(
                      target: target,
                      onVerified: _onVerified,
                      nfcAvailable: _nfcAvailable && widget.args.enableNfc,
                      hasFaceMatching: widget.args.hasFaceMatching,
                      error: _error,
                    ),
                final targets =>
                    ListView.separated(
                      itemCount: targets.length,
                      separatorBuilder: (_, _) => const Divider(),
                      itemBuilder: (context, index) {
                        final target = targets[index];
                        return ExpansionTile(
                          title: Text(
                            target.description.specificTypeDisplayName ??
                                'document ${index + 1}',
                          ),
                          children: [
                            _TargetResult(
                              target: target,
                              onVerified: _onVerified,
                              nfcAvailable: _nfcAvailable && widget.args
                                  .enableNfc,
                              hasFaceMatching: widget.args.hasFaceMatching,
                              error: _error,
                            ),
                          ],
                        );
                      },
                    ),
              },
            ),
          ],
        ),
      ),
    );
  }

  void _onVerified(OcrResult result) => setState(() => _result = result);
}

/// Shown when the session finished without recognizing any document.
class _NoDocument extends StatelessWidget {
  const _NoDocument();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.document_scanner_outlined, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text('Document not recognized', style: TextStyle(fontSize: 18)),
            SizedBox(height: 8),
            Text(
              'No document was found in the image',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _TargetResult extends StatelessWidget {
  final OcrTarget target;
  final void Function(OcrResult result) onVerified;
  final bool nfcAvailable;
  final bool hasFaceMatching;
  final ValueNotifier<String?> error;

  const _TargetResult({
    required this.target,
    required this.onVerified,
    required this.nfcAvailable,
    required this.hasFaceMatching,
    required this.error,
  });

  @override
  Widget build(BuildContext context) {
    final fields = target.itemGroup('string');
    final images = target.itemGroup('image');
    final fraud = target.itemGroup('fraud_attempt');
    if (target.description.itemTypes.isEmpty) {
      return const _NoDocument();
    }

    return SingleChildScrollView(
      child: Column(
        children: [
          DocNfcActions(
            target: target,
            nfcAvailable: nfcAvailable,
            onVerified: onVerified,
            hasFaceMatching: hasFaceMatching,
            error: error,
          ),
          Text(
            target.description.specificTypeDisplayName ?? 'Document',
            textAlign: TextAlign.left,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
          ),
          if (fields != null)
            ResultFieldsSection(
              title: 'Data fields',
              fields: fields,
              kind: ResultFieldKind.string,
            ),
          if (images != null)
            ResultFieldsSection(
              title: 'Image fields',
              fields: images,
              kind: ResultFieldKind.image,
            ),
          if (fraud != null)
            ResultFieldsSection(
              title: 'Fraud fields',
              fields: fraud,
              kind: ResultFieldKind.string,
            ),
        ],
      ),
    );
  }
}

class FaceComparingScreen extends StatelessWidget {
  final Uint8List? photo;

  const FaceComparingScreen({this.photo, super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Face comparing')),
      body: Padding(
        padding: const EdgeInsets.all(8),
        child: FaceComparePanel(initialFaceA: photo, axis: Axis.vertical),
      ),
    );
  }
}
