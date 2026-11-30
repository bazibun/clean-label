import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import '../../data/barcode_cache.dart';
import '../../models/barcode_product.dart';

/// Поиск состава по штрихкоду в Open Food Facts.
///
/// Штрихкод — только идентификатор товара. Состав берётся из открытой базы,
/// поэтому результат зависит от того, заполнен ли товар и его состав.
class BarcodeLookupService {
  BarcodeLookupService({
    http.Client? client,
    BarcodeCache? cache,
    this.timeout = const Duration(seconds: 12),
    Uri Function(String barcode)? endpoint,
  }) : _client = client ?? http.Client(),
       _cache = cache ?? PrefsBarcodeCache(),
       _ownsClient = client == null,
       _endpoint = endpoint ?? _defaultEndpoint;

  static const String _fields =
      'code,product_name,product_name_ru,brands,'
      'ingredients_text,ingredients_text_ru,additives_tags,last_modified_t';

  static const String _userAgent = 'CleanLabel/1.0 (Flutter; barcode lookup)';

  final http.Client _client;
  final BarcodeCache _cache;
  final bool _ownsClient;
  final Uri Function(String barcode) _endpoint;
  final Duration timeout;

  static Uri _defaultEndpoint(String barcode) => Uri.https(
    'world.openfoodfacts.org',
    '/api/v2/product/$barcode.json',
    <String, String>{'fields': _fields},
  );

  Future<BarcodeLookup> lookup(String input) async {
    final String barcode = normalizeBarcode(input);
    if (!RegExp(r'^\d{8,14}$').hasMatch(barcode)) {
      return BarcodeInvalid(input);
    }

    final BarcodeProduct? cached = await _cache.read(barcode);
    if (cached != null) return BarcodeFound(cached);

    try {
      final http.Response response = await _client
          .get(
            _endpoint(barcode),
            headers: <String, String>{
              'Accept': 'application/json',
              'Accept-Language': 'ru,en;q=0.8',
              // Браузер не разрешает подменять User-Agent, на остальных
              // платформах представляемся Open Food Facts явно.
              if (!kIsWeb) 'User-Agent': _userAgent,
            },
          )
          .timeout(timeout);

      if (response.statusCode == 404 || response.statusCode == 410) {
        return BarcodeNotFound(barcode);
      }
      if (response.statusCode == 429) {
        return BarcodeFailure(
          barcode,
          'Open Food Facts ограничил частоту запросов. Попробуйте позже.',
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return BarcodeFailure(
          barcode,
          'Сервис вернул код ${response.statusCode}.',
        );
      }

      final Object? decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) {
        return BarcodeFailure(barcode, 'Неожиданный формат ответа.');
      }
      final Object? status = decoded['status'];
      if (status != 1 && status != '1') {
        return BarcodeNotFound(barcode);
      }
      final Object? rawProduct = decoded['product'];
      if (rawProduct is! Map<String, dynamic>) {
        return BarcodeNotFound(barcode);
      }

      final BarcodeProduct product = BarcodeProduct.fromApi(
        rawProduct,
        fallbackBarcode: barcode,
      );
      if (product.hasIngredients) {
        await _cache.write(product);
      }
      return BarcodeFound(product);
    } on TimeoutException {
      return BarcodeFailure(
        barcode,
        'Open Food Facts не ответил за ${timeout.inSeconds} с.',
      );
    } on FormatException {
      return BarcodeFailure(barcode, 'Не удалось разобрать ответ сервиса.');
    } catch (error) {
      return BarcodeFailure(barcode, 'Ошибка сети: $error');
    }
  }

  static String normalizeBarcode(String input) =>
      input.replaceAll(RegExp(r'\D'), '');

  void dispose() {
    if (_ownsClient) _client.close();
  }
}
