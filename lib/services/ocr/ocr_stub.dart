import 'ocr_service.dart';

class _UnsupportedOcr implements OcrService {
  @override
  bool get isSupported => false;

  @override
  String get engineName => 'недоступен на этой платформе';

  @override
  bool get needsNetwork => false;

  @override
  Future<OcrResult> recognize(OcrImage image) async => const OcrResult(
    text: '',
    engine: 'offline',
    error:
        'На этой платформе OCR не поддерживается. Вставьте текст состава '
        'вручную — анализ работает так же точно.',
  );

  @override
  Future<void> dispose() async {}
}

OcrService createOcrService() => _UnsupportedOcr();
