import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path_provider/path_provider.dart';

import 'ocr_service.dart';
import 'ocr_stub.dart' as stub;

OcrService createOcrService() {
  if (defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS) {
    return MlKitOcr();
  }
  return stub.createOcrService();
}

/// OCR на телефоне через ML Kit.
///
/// В ML Kit нет кириллической модели: доступны только латиница, китайский,
/// деванагари, японский и корейский. Поэтому на устройстве мы читаем коды Е и
/// латинские названия, а кириллический текст состава пользователю предлагается
/// вставить вручную (в браузере для этого есть Tesseract с русским языком).
class MlKitOcr implements OcrService {
  final TextRecognizer _recognizer = TextRecognizer(
    script: TextRecognitionScript.latin,
  );

  @override
  bool get isSupported => true;

  @override
  String get engineName => 'ML Kit (на устройстве)';

  @override
  bool get needsNetwork => false;

  @override
  Future<OcrResult> recognize(OcrImage image) async {
    String path = image.path ?? '';
    File? temp;
    try {
      if (path.isEmpty) {
        final Directory dir = await getTemporaryDirectory();
        temp = File(
          '${dir.path}/label_${DateTime.now().microsecondsSinceEpoch}.jpg',
        );
        await temp.writeAsBytes(image.bytes);
        path = temp.path;
      }
      final InputImage input = InputImage.fromFilePath(path);
      final RecognizedText result = await _recognizer.processImage(input);
      return OcrResult(text: _clean(result.text), engine: engineName);
    } catch (error) {
      return OcrResult(
        text: '',
        engine: engineName,
        error: 'Не удалось распознать текст: $error',
      );
    } finally {
      if (temp != null) {
        try {
          await temp.delete();
        } catch (_) {
          // временный файл мог быть уже удалён системой — это не ошибка
        }
      }
    }
  }

  String _clean(String text) {
    final List<String> lines = <String>[];
    final Set<String> seen = <String>{};
    for (final String raw in text.split('\n')) {
      final String line = raw.trim();
      if (line.length < 2) continue;
      if (seen.add(line.toLowerCase())) lines.add(line);
    }
    return lines.join('\n');
  }

  @override
  Future<void> dispose() async {
    await _recognizer.close();
  }
}
