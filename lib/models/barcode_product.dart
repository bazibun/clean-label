/// Товар, найденный в Open Food Facts по штрихкоду.
class BarcodeProduct {
  const BarcodeProduct({
    required this.barcode,
    required this.name,
    required this.brand,
    required this.ingredients,
    this.lastModified,
    this.additiveCodes = const <String>[],
  });

  final String barcode;
  final String name;
  final String brand;
  final String ingredients;
  final DateTime? lastModified;

  /// Коды добавок из тегов Open Food Facts (`en:e150d` → `E150d`).
  final List<String> additiveCodes;

  bool get hasIngredients => ingredients.trim().isNotEmpty;

  String get displayName {
    if (name.trim().isNotEmpty) return name.trim();
    if (brand.trim().isNotEmpty) return brand.trim();
    return 'Товар $barcode';
  }

  String get sourceUrl => 'https://world.openfoodfacts.org/product/$barcode';

  factory BarcodeProduct.fromApi(
    Map<String, dynamic> json, {
    required String fallbackBarcode,
  }) {
    String firstString(List<String> keys) {
      for (final String key in keys) {
        final Object? value = json[key];
        if (value is String && value.trim().isNotEmpty) return value.trim();
      }
      return '';
    }

    final Object? timestamp = json['last_modified_t'];
    DateTime? lastModified;
    if (timestamp is num && timestamp > 0) {
      lastModified = DateTime.fromMillisecondsSinceEpoch(
        timestamp.toInt() * 1000,
        isUtc: true,
      );
    }

    final String brands = firstString(<String>['brands']);
    final Object? rawTags = json['additives_tags'];
    final List<String> additiveCodes = rawTags is List
        ? (rawTags
              .map(_codeFromTag)
              .whereType<String>()
              .toSet()
              .toList(growable: false))
        : const <String>[];
    return BarcodeProduct(
      barcode: firstString(<String>['code']).isEmpty
          ? fallbackBarcode
          : firstString(<String>['code']),
      name: firstString(<String>['product_name_ru', 'product_name']),
      brand: brands.split(',').first.trim(),
      ingredients: firstString(<String>[
        'ingredients_text_ru',
        'ingredients_text',
        'ingredients_text_en',
      ]),
      lastModified: lastModified,
      additiveCodes: additiveCodes,
    );
  }

  /// `en:e150d`, `e150d` → `E150d`. Всё остальное отбрасываем.
  static String? _codeFromTag(Object? value) {
    if (value is! String) return null;
    final String tag = value.trim().toLowerCase();
    final String code = tag.contains(':') ? tag.split(':').last : tag;
    if (!RegExp(r'^e\d{3,4}[a-z]?$').hasMatch(code)) return null;
    return 'E${code.substring(1)}';
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'barcode': barcode,
    'name': name,
    'brand': brand,
    'ingredients': ingredients,
    if (lastModified != null) 'lastModified': lastModified!.toIso8601String(),
    if (additiveCodes.isNotEmpty) 'additiveCodes': additiveCodes,
  };

  factory BarcodeProduct.fromJson(Map<String, dynamic> json) {
    return BarcodeProduct(
      barcode: json['barcode'] as String? ?? '',
      name: json['name'] as String? ?? '',
      brand: json['brand'] as String? ?? '',
      ingredients: json['ingredients'] as String? ?? '',
      lastModified: DateTime.tryParse(json['lastModified'] as String? ?? ''),
      additiveCodes:
          (json['additiveCodes'] as List<dynamic>? ?? const <dynamic>[])
              .map((dynamic e) => e.toString())
              .toList(growable: false),
    );
  }
}

/// Результат поиска по штрихкоду.
sealed class BarcodeLookup {
  const BarcodeLookup();
}

final class BarcodeFound extends BarcodeLookup {
  const BarcodeFound(this.product);

  final BarcodeProduct product;
}

final class BarcodeNotFound extends BarcodeLookup {
  const BarcodeNotFound(this.barcode);

  final String barcode;
}

final class BarcodeInvalid extends BarcodeLookup {
  const BarcodeInvalid(this.input);

  final String input;
}

final class BarcodeFailure extends BarcodeLookup {
  const BarcodeFailure(this.barcode, this.message);

  final String barcode;
  final String message;
}
