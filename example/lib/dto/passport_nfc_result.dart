import 'dart:typed_data';

class PassportNfcResult {
  final String? firstName;
  final String? lastName;
  final String? documentNumber;
  final String? nationality;
  final String? country;
  final String? gender;
  final DateTime? dateOfBirth;
  final DateTime? dateOfExpiry;
  final Uint8List? photo;
  final String? imageType;
  final String? rawMrz;
  final String? photoBase64;
  final String? error;

  const PassportNfcResult({
    this.firstName,
    this.lastName,
    this.documentNumber,
    this.nationality,
    this.country,
    this.gender,
    this.dateOfBirth,
    this.dateOfExpiry,
    this.photo,
    this.imageType,
    this.rawMrz,
    this.photoBase64,
    this.error,
  });

  bool get hasError => error != null;

  bool get hasPhoto => photo != null && photo!.isNotEmpty;
}
