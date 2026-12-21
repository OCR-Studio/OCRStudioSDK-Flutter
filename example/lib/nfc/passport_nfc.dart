import 'dart:convert';

import 'package:dmrtd/dmrtd.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../dto/passport_nfc_result.dart';

abstract final class PassportNfc {
  static const _imageChannel = MethodChannel('image_channel');

  static DateTime? parseDate(String? raw) {
    if (raw == null || raw.isEmpty) {
      return null;
    }
    final s = raw.replaceAll('<', '').trim();
    try {
      return DateFormat('dd.MM.yyyy').parseStrict(s);
    } catch (_) {
      return null;
    }
  }

  static String sanitiseDocNumber(String raw) =>
      raw.replaceAll(' ', '').replaceAll('<', '').toUpperCase();

  static Future<PassportNfcResult> readPassport({
    required String documentNumber,
    required DateTime dateOfBirth,
    required DateTime dateOfExpiry,
    required ValueNotifier<String?> error,
  }) async {
    final nfc = NfcProvider();
    try {
      await nfc.connect(
        iosAlertMessage: 'Hold your passport near the top of the iPhone',
      );
      final passport = Passport(nfc);
      await nfc.setIosAlertMessage('Connected. Reading passport data…');

      EfCardAccess? cardAccess;
      try {
        cardAccess = await passport.readEfCardAccess();
      } catch (_) {}

      final dbaKey = DBAKey(documentNumber, dateOfBirth, dateOfExpiry);

      var sessionStarted = false;
      if (cardAccess != null) {
        try {
          await nfc.setIosAlertMessage('Establishing secure channel (PACE)…');
          await passport.startSessionPACE(dbaKey, cardAccess);
          sessionStarted = true;
        } catch (_) {}
      }
      if (!sessionStarted) {
        await nfc.setIosAlertMessage('Establishing secure channel (BAC)…');
        await passport.startSession(dbaKey);
      }
      await nfc.setIosAlertMessage('Reading metadata (EF.COM)…');
      final efCom = await passport.readEfCOM();

      EfDG1? dg1;
      if (efCom.dgTags.contains(EfDG1.TAG)) {
        await nfc.setIosAlertMessage('Reading personal data (DG1)…');
        dg1 = await passport.readEfDG1();
      }

      EfDG2? dg2;
      if (efCom.dgTags.contains(EfDG2.TAG)) {
        await nfc.setIosAlertMessage('Reading photo (DG2)…');
        dg2 = await passport.readEfDG2();
      }

      final mrz = dg1?.mrz;
      Uint8List? photoBytes = dg2?.imageData;
      var imageType = dg2?.imageType
          ?.toString()
          .split('.')
          .last;

      if (photoBytes != null && _isJpeg2000(imageType)) {
        await nfc.setIosAlertMessage('Processing photo…');
        final converted = await _convertJp2ToJpeg(photoBytes);
        if (converted != null) {
          photoBytes = converted;
          imageType = 'jpeg';
        }
      }
      await nfc.setIosAlertMessage('Reading complete');

      final rawMrz = mrz
          ?.toEncodedString()
          .replaceAll('\n', '')
          .replaceAll('\r', '');

      return PassportNfcResult(
        firstName: mrz?.firstName,
        lastName: mrz?.lastName,
        documentNumber: mrz?.documentNumber ?? documentNumber,
        nationality: mrz?.nationality,
        country: mrz?.country,
        gender: mrz?.gender,
        dateOfBirth: mrz?.dateOfBirth,
        dateOfExpiry: mrz?.dateOfExpiry,
        photo: photoBytes,
        imageType: imageType,
        rawMrz: rawMrz,
        photoBase64: photoBytes != null ? base64Encode(photoBytes) : null,
      );
    } catch (e) {
      error.value = e.toString();
      return PassportNfcResult(error: e.toString());
    } finally {
      await nfc.disconnect();
    }
  }

  static bool _isJpeg2000(String? type) {
    if (type == null) {
      return false;
    }
    return type.toLowerCase().contains('jpeg2000');
  }

  static Future<Uint8List?> _convertJp2ToJpeg(Uint8List jp2Data) async {
    try {
      final result = await _imageChannel.invokeMethod<dynamic>('decodeImage', {
        'jp2ImageData': jp2Data,
      });
      if (result is Uint8List) {
        return result;
      }
      if (result is List) {
        return Uint8List.fromList(result.cast<int>());
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
