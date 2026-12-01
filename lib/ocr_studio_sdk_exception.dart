class OCRStudioSDKException implements Exception {
  final String message;

  const OCRStudioSDKException(this.message);

  factory OCRStudioSDKException.from(Object error) {
    if (error is OCRStudioSDKException) {
      return error;
    }
    return OCRStudioSDKException(messageOf(error));
  }

  static String messageOf(Object error) {
    if (error is OCRStudioSDKException) {
      return error.message;
    }

    final text = error.toString().trim();
    return text.isEmpty ? 'Unknown engine error' : text;
  }

  @override
  String toString() => message;
}
