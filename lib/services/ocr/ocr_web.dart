// ignore_for_file: avoid_web_libraries_in_flutter
import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'ocr_service.dart';

OcrService createOcrService() => WebTesseractOcr();

/// OCR в браузере: tesseract.js подгружается с CDN при первом использовании.
/// Работает офлайн только после кэширования — об этом честно сообщаем в UI.
class WebTesseractOcr implements OcrService {
  static const String _cdn =
      'https://cdn.jsdelivr.net/npm/tesseract.js@5/dist/tesseract.min.js';
  static Future<JSObject>? _loading;

  @override
  bool get isSupported => true;

  @override
  String get engineName => 'Tesseract.js (в браузере)';

  @override
  bool get needsNetwork => true;

  @override
  Future<OcrResult> recognize(OcrImage image) async {
    String? objectUrl;
    try {
      final JSObject tesseract = await _loadEngine();
      objectUrl = _createObjectUrl(image.bytes);
      final JSFunction recognize = tesseract.getProperty<JSFunction>(
        'recognize'.toJS,
      );
      final JSPromise<JSAny?> promise = recognize.callAsFunction(
        tesseract,
        objectUrl.toJS,
        'rus+eng'.toJS,
      ) as JSPromise<JSAny?>;
      final JSAny? result = await promise.toDart.timeout(
        const Duration(seconds: 120),
      );
      final JSObject data = (result as JSObject).getProperty<JSObject>(
        'data'.toJS,
      );
      final String text = data.getProperty<JSString>('text'.toJS).toDart;
      return OcrResult(text: text, engine: engineName);
    } catch (error) {
      return OcrResult(
        text: '',
        engine: engineName,
        error: 'Не удалось распознать текст: $error',
      );
    } finally {
      if (objectUrl != null) {
        try {
          web.URL.revokeObjectURL(objectUrl);
        } catch (_) {}
      }
    }
  }

  String _createObjectUrl(Uint8List bytes) {
    final web.Blob blob = web.Blob(
      <JSAny>[bytes.toJS].toJS,
      web.BlobPropertyBag(type: 'image/jpeg'),
    );
    return web.URL.createObjectURL(blob);
  }

  Future<JSObject> _loadEngine() {
    return _loading ??= _injectScript();
  }

  Future<JSObject> _injectScript() {
    final Completer<JSObject> completer = Completer<JSObject>();
    final JSObject? existing = _globalTesseract;
    if (existing != null) return Future<JSObject>.value(existing);

    final web.HTMLScriptElement script = web.HTMLScriptElement()
      ..src = _cdn
      ..async = true;
    script.onload = ((web.Event event) {
      final JSObject? loaded = _globalTesseract;
      if (loaded == null) {
        completer.completeError('движок загрузился, но не инициализировался');
      } else {
        completer.complete(loaded);
      }
    }).toJS;
    script.onerror = ((web.Event event) {
      if (!completer.isCompleted) {
        completer.completeError(
          'нет доступа к CDN. Проверьте интернет и попробуйте снова',
        );
      }
    }).toJS;
    web.document.head!.append(script);
    return completer.future.timeout(const Duration(seconds: 45));
  }

  @override
  Future<void> dispose() async {}
}

@JS('Tesseract')
external JSObject? get _globalTesseract;
