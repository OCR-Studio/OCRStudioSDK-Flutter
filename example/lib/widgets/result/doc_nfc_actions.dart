import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:ocrstudiosdk_flutter/external.dart';

import '../../engine.dart';
import '../../dto/ocr_result.dart';
import '../../dto/passport_nfc_result.dart';
import '../../nfc/passport_nfc.dart';
import '../../screen/result_screen.dart';

class DocNfcActions extends StatefulWidget {
  final OcrTarget target;
  final bool nfcAvailable;

  /// Called with the updated result after the NFC chip data was fed into
  /// the session.
  final void Function(OcrResult result)? onVerified;
  final bool hasFaceMatching;
  final ValueNotifier<String?> error;

  const DocNfcActions({
    required this.target,
    required this.nfcAvailable,
    required this.error,
    this.onVerified,
    this.hasFaceMatching = false,
    super.key,
  });

  @override
  State<DocNfcActions> createState() => _DocNfcActionsState();
}

class _DocNfcActionsState extends State<DocNfcActions> {
  var _isScanning = false;
  var _isVerifying = false;
  String? _verifyError;
  PassportNfcResult? _nfcResult;

  Uint8List? get _photo {
    final base64Data = widget.target.imageBase64('photo');
    if (base64Data == null) {
      return null;
    }
    try {
      return base64.decode(base64Data);
    } catch (_) {
      return null;
    }
  }

  Future<void> _scanNfc() async {
    final rawDocNumber = widget.target.stringValue('number');
    final rawDob = widget.target.stringValue('birth_date');
    final rawExpiry = widget.target.stringValue('expiry_date');

    var docNumber = rawDocNumber != null
        ? PassportNfc.sanitiseDocNumber(rawDocNumber)
        : null;
    var dob = PassportNfc.parseDate(rawDob);
    var expiry = PassportNfc.parseDate(rawExpiry);

    if (docNumber == null || dob == null || expiry == null) {
      final manual = await _showMrzInputDialog(
        context,
        prefillDocNumber: docNumber,
        prefillDob: dob,
        prefillExpiry: expiry,
      );
      if (manual == null) {
        return;
      }
      docNumber = manual.$1;
      dob = manual.$2;
      expiry = manual.$3;
    }

    setState(() {
      _isScanning = true;
      _nfcResult = null;
      _verifyError = null;
    });

    final nfcResult = await PassportNfc.readPassport(
      documentNumber: docNumber,
      dateOfBirth: dob,
      dateOfExpiry: expiry,
      error: widget.error,
    );

    if (!mounted) {
      return;
    }
    setState(() {
      _isScanning = false;
      _nfcResult = nfcResult;
    });

    final mrz = nfcResult.rawMrz;
    if (!nfcResult.hasError && mrz != null && mrz.isNotEmpty) {
      setState(() => _isVerifying = true);
      try {
        final result = await Engine.instance.processNfc(
          docType: widget.target.description.specificType ?? '',
          mrz: mrz,
          photoBase64: nfcResult.photoBase64,
        );
        widget.onVerified?.call(result);
      } catch (e) {
        if (mounted) {
          setState(() => _verifyError = OCRStudioSDKException.messageOf(e));
        }
      } finally {
        if (mounted) {
          setState(() => _isVerifying = false);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final rfid = widget.target.description.specificTypeHasRfid;
    final photo = _photo;
    final showNfc = rfid == 1 && widget.nfcAvailable;
    final showSelfie = photo != null && widget.hasFaceMatching;

    if (_isScanning) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text(
              'Hold the phone near the passport cover …',
              style: TextStyle(fontSize: 13),
            ),
          ],
        ),
      );
    }

    if (_isVerifying) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Column(
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 8),
            Text('Verifying NFC data …', style: TextStyle(fontSize: 13)),
          ],
        ),
      );
    }

    return Column(
      children: [
        if (_verifyError != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Card(
              color: Theme
                  .of(context)
                  .colorScheme
                  .errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber, color: Colors.red),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Verification error: $_verifyError',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (showNfc || showSelfie)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (showNfc)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: OutlinedButton.icon(
                    onPressed: () {
                      widget.error.value = '';
                      _scanNfc();
                    },
                    icon: const Icon(Icons.nfc),
                    label: Text(
                      _nfcResult == null ? 'Read NFC chip' : 'Re-read NFC chip',
                    ),
                  ),
                ),
              if (showSelfie)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => FaceComparingScreen(photo: photo),
                          ),
                        ),
                    label: const Text('Check selfie'),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

Future<(String, DateTime, DateTime)?> _showMrzInputDialog(BuildContext context,
    {
      String? prefillDocNumber,
      DateTime? prefillDob,
      DateTime? prefillExpiry,
    }) {
  final fmt = DateFormat('dd.MM.yyyy');
  final docCtrl = TextEditingController(text: prefillDocNumber ?? '');
  final dobCtrl = TextEditingController(
    text: prefillDob != null ? fmt.format(prefillDob) : '',
  );
  final expCtrl = TextEditingController(
    text: prefillExpiry != null ? fmt.format(prefillExpiry) : '',
  );
  final formKey = GlobalKey<FormState>();

  return showDialog<(String, DateTime, DateTime)>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) =>
        AlertDialog(
          title: const Text('Enter Passport Details'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Some MRZ fields were not found in the OCR result.\n'
                        'Please enter them manually to unlock the NFC chip.',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: docCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Document Number',
                      hintText: 'e.g. 123456789',
                      border: OutlineInputBorder(),
                    ),
                    textCapitalization: TextCapitalization.characters,
                    validator: (v) =>
                    (v == null || v
                        .trim()
                        .isEmpty) ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: dobCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Date of Birth',
                      hintText: 'DD.MM.YYYY',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      if (v == null || v
                          .trim()
                          .isEmpty) {
                        return 'Required';
                      }
                      if (PassportNfc.parseDate(v.trim()) == null) {
                        return 'Invalid date';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: expCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Expiry Date',
                      hintText: 'DD.MM.YYYY',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      if (v == null || v
                          .trim()
                          .isEmpty) {
                        return 'Required';
                      }
                      if (PassportNfc.parseDate(v.trim()) == null) {
                        return 'Invalid date';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(null),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.of(ctx).pop((
                  PassportNfc.sanitiseDocNumber(docCtrl.text.trim()),
                  PassportNfc.parseDate(dobCtrl.text.trim())!,
                  PassportNfc.parseDate(expCtrl.text.trim())!,
                  ));
                }
              },
              child: const Text('Read NFC'),
            ),
          ],
        ),
  );
}
