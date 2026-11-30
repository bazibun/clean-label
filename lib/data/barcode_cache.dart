import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/barcode_product.dart';

/// Кэш товаров по штрихкоду, чтобы не дёргать Open Food Facts повторно.
abstract class BarcodeCache {
  Future<BarcodeProduct?> read(String barcode);

  Future<void> write(BarcodeProduct product);

  Future<void> clear();
}

class PrefsBarcodeCache implements BarcodeCache {
  PrefsBarcodeCache({
    this.ttl = const Duration(days: 14),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  static const String _prefix = 'barcode_product_v1_';

  final Duration ttl;
  final DateTime Function() _now;

  String _key(String barcode) => '$_prefix$barcode';

  @override
  Future<BarcodeProduct?> read(String barcode) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_key(barcode));
    if (raw == null || raw.isEmpty) return null;
    try {
      final Map<String, dynamic> wrapper =
          jsonDecode(raw) as Map<String, dynamic>;
      final DateTime? fetchedAt = DateTime.tryParse(
        wrapper['fetchedAt'] as String? ?? '',
      );
      if (fetchedAt == null || _now().difference(fetchedAt) > ttl) {
        await prefs.remove(_key(barcode));
        return null;
      }
      final Object? product = wrapper['product'];
      if (product is! Map<String, dynamic>) return null;
      return BarcodeProduct.fromJson(product);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(BarcodeProduct product) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key(product.barcode),
      jsonEncode(<String, dynamic>{
        'fetchedAt': _now().toIso8601String(),
        'product': product.toJson(),
      }),
    );
  }

  @override
  Future<void> clear() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<String> keys = prefs
        .getKeys()
        .where((String key) => key.startsWith(_prefix))
        .toList(growable: false);
    for (final String key in keys) {
      await prefs.remove(key);
    }
  }
}
