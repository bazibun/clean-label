import 'dart:typed_data';

/// Картинка для распознавания: байты обязательны, путь — если есть.
class OcrImage {
  const OcrImage({required this.bytes, this.path});

  final Uint8List bytes;
  final String? path;
}

class OcrResult {
  const OcrResult({required this.text, required this.engine, this.error});

  final String text;
  final String engine;
  final String? error;

  bool get isSuccess => error == null && text.trim().isNotEmpty;
}

/// Платформенный OCR: ML Kit на телефоне, tesseract.js в браузере.
abstract class OcrService {
  bool get isSupported;
  String get engineName;
  bool get needsNetwork;
  Future<OcrResult> recognize(OcrImage image);
  Future<void> dispose();
}
