import 'dart:convert';

import 'package:clean_label/data/barcode_cache.dart';
import 'package:clean_label/models/barcode_product.dart';
import 'package:clean_label/services/barcode/barcode_lookup_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MemoryBarcodeCache implements BarcodeCache {
  final Map<String, BarcodeProduct> items = <String, BarcodeProduct>{};

  @override
  Future<BarcodeProduct?> read(String barcode) async => items[barcode];

  @override
  Future<void> write(BarcodeProduct product) async {
    items[product.barcode] = product;
  }

  @override
  Future<void> clear() async => items.clear();
}

const BarcodeProduct _coke = BarcodeProduct(
  barcode: '5449000000996',
  name: 'Coca-Cola Original',
  brand: 'Coca-Cola',
  ingredients:
      'очищенная вода, сахар, краситель E150d, '
      'регулятор кислотности E338, кофеин',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('разбор ответа Open Food Facts', () {
    test('берёт русское название и состав', () {
      final BarcodeProduct product = BarcodeProduct.fromApi(<String, dynamic>{
        'code': '5449000000996',
        'product_name': 'Coca-Cola Original',
        'product_name_ru': 'Кока-Кола',
        'brands': 'Coca-Cola, The Coca-Cola Company',
        'ingredients_text': 'water, sugar, colour E150d',
        'ingredients_text_ru': 'вода, сахар, краситель E150d',
        'additives_tags': <String>['en:e150d', 'en:e338', 'e621', 'en:foo'],
        'last_modified_t': 1795343430,
      }, fallbackBarcode: '5449000000996');

      expect(product.name, 'Кока-Кола');
      expect(product.brand, 'Coca-Cola');
      expect(product.ingredients, 'вода, сахар, краситель E150d');
      expect(product.lastModified, isNotNull);
      expect(product.hasIngredients, isTrue);
      expect(product.displayName, 'Кока-Кола');
      expect(
        product.additiveCodes,
        containsAll(<String>['E150d', 'E338', 'E621']),
      );
    });

    test('падает на английский состав, если русского нет', () {
      final BarcodeProduct product = BarcodeProduct.fromApi(<String, dynamic>{
        'product_name': 'Nutella',
        'brands': 'Ferrero',
        'ingredients_text': 'sugar, palm oil, hazelnuts',
      }, fallbackBarcode: '3017620422003');

      expect(product.ingredients, 'sugar, palm oil, hazelnuts');
      expect(product.name, 'Nutella');
      expect(product.barcode, '3017620422003');
    });

    test('подставляет код, если в ответе его нет', () {
      final BarcodeProduct product = BarcodeProduct.fromApi(<String, dynamic>{
        'product_name': 'Тест',
      }, fallbackBarcode: '4600000000000');

      expect(product.barcode, '4600000000000');
      expect(product.displayName, 'Тест');
      expect(product.hasIngredients, isFalse);
    });
  });

  group('поиск по штрихкоду', () {
    test('находит товар и передаёт нужные поля', () async {
      final MemoryBarcodeCache cache = MemoryBarcodeCache();
      final BarcodeLookupService service = BarcodeLookupService(
        cache: cache,
        client: MockClient((http.Request request) async {
          expect(request.url.host, 'world.openfoodfacts.org');
          expect(request.url.path, '/api/v2/product/5449000000996.json');
          expect(
            request.url.queryParameters['fields'],
            contains('ingredients_text_ru'),
          );
          expect(
            request.url.queryParameters['fields'],
            contains('additives_tags'),
          );
          expect(request.headers['User-Agent'], contains('CleanLabel'));

          return http.Response.bytes(
            utf8.encode(
              jsonEncode(<String, dynamic>{
                'status': 1,
                'product': <String, dynamic>{
                  'code': '5449000000996',
                  'product_name': 'Coca-Cola Original',
                  'brands': 'Coca-Cola',
                  'ingredients_text_ru': 'вода, сахар, краситель E150d',
                },
              }),
            ),
            200,
            headers: <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        }),
      );

      final BarcodeLookup result = await service.lookup('544-9000-000996');

      expect(result, isA<BarcodeFound>());
      final BarcodeProduct product = (result as BarcodeFound).product;
      expect(product.name, 'Coca-Cola Original');
      expect(product.ingredients, contains('E150d'));
      expect(cache.items, contains('5449000000996'));
    });

    test('товар не найден при status = 0', () async {
      final BarcodeLookupService service = BarcodeLookupService(
        cache: MemoryBarcodeCache(),
        client: MockClient(
          (_) async => http.Response(
            jsonEncode(<String, dynamic>{
              'status': 0,
              'status_verbose': 'product not found',
            }),
            200,
          ),
        ),
      );

      expect(await service.lookup('4600000000000'), isA<BarcodeNotFound>());
    });

    test('404 тоже считается «не найден»', () async {
      final BarcodeLookupService service = BarcodeLookupService(
        cache: MemoryBarcodeCache(),
        client: MockClient((_) async => http.Response('Not found', 404)),
      );

      expect(await service.lookup('4600000000000'), isA<BarcodeNotFound>());
    });

    test('сетевая ошибка не роняет приложение', () async {
      final BarcodeLookupService service = BarcodeLookupService(
        cache: MemoryBarcodeCache(),
        client: MockClient((_) async => http.Response('boom', 500)),
      );

      final BarcodeLookup result = await service.lookup('5449000000996');

      expect(result, isA<BarcodeFailure>());
      expect((result as BarcodeFailure).message, contains('500'));
    });

    test('слишком короткий код не уходит в сеть', () async {
      var called = false;
      final BarcodeLookupService service = BarcodeLookupService(
        cache: MemoryBarcodeCache(),
        client: MockClient((_) async {
          called = true;
          return http.Response('{}', 200);
        }),
      );

      expect(await service.lookup('123'), isA<BarcodeInvalid>());
      expect(called, isFalse);
    });

    test('повторный запрос берётся из кэша', () async {
      final MemoryBarcodeCache cache = MemoryBarcodeCache();
      final BarcodeLookupService first = BarcodeLookupService(
        cache: cache,
        client: MockClient(
          (_) async => http.Response.bytes(
            utf8.encode(
              jsonEncode(<String, dynamic>{
                'status': 1,
                'product': <String, dynamic>{
                  'code': _coke.barcode,
                  'product_name': _coke.name,
                  'brands': _coke.brand,
                  'ingredients_text_ru': _coke.ingredients,
                },
              }),
            ),
            200,
          ),
        ),
      );

      expect(await first.lookup(_coke.barcode), isA<BarcodeFound>());

      var called = false;
      final BarcodeLookupService second = BarcodeLookupService(
        cache: cache,
        client: MockClient((_) async {
          called = true;
          return http.Response('', 500);
        }),
      );

      final BarcodeLookup cached = await second.lookup(_coke.barcode);
      expect(called, isFalse);
      expect(cached, isA<BarcodeFound>());
      expect((cached as BarcodeFound).product.name, _coke.name);
    });

    test('товар без состава не кэшируется', () async {
      final MemoryBarcodeCache cache = MemoryBarcodeCache();
      final BarcodeLookupService service = BarcodeLookupService(
        cache: cache,
        client: MockClient(
          (_) async => http.Response.bytes(
            utf8.encode(
              jsonEncode(<String, dynamic>{
                'status': 1,
                'product': <String, dynamic>{
                  'code': '5449000000996',
                  'product_name': 'Пустая карточка',
                },
              }),
            ),
            200,
          ),
        ),
      );

      final BarcodeLookup result = await service.lookup('5449000000996');

      expect(result, isA<BarcodeFound>());
      expect((result as BarcodeFound).product.hasIngredients, isFalse);
      expect(cache.items, isEmpty);
    });
  });

  group('кэш штрихкодов', () {
    test('сохраняет товар и уважает срок жизни', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      DateTime now = DateTime(2026, 1, 1);
      final PrefsBarcodeCache cache = PrefsBarcodeCache(now: () => now);

      await cache.write(_coke);
      final BarcodeProduct? restored = await cache.read(_coke.barcode);

      expect(restored, isNotNull);
      expect(restored!.name, _coke.name);
      expect(restored.ingredients, _coke.ingredients);

      now = now.add(const Duration(days: 15));
      expect(await cache.read(_coke.barcode), isNull);
    });

    test('очистка удаляет только товары из кэша', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'scan_history_v1': '[]',
      });
      final PrefsBarcodeCache cache = PrefsBarcodeCache();
      await cache.write(_coke);

      await cache.clear();

      expect(await cache.read(_coke.barcode), isNull);
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('scan_history_v1'), '[]');
    });
  });
}
