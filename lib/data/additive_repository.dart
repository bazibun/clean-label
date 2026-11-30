import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import '../models/additive.dart';

class AdditiveRepository {
  AdditiveRepository._(this.all, this._byCode, this.aliasIndex, this.version);

  final List<Additive> all;
  final Map<String, Additive> _byCode;
  final Map<String, Additive> aliasIndex;
  final String version;

  int get size => all.length;

  static Future<AdditiveRepository> load({AssetBundle? bundle}) async {
    final String source = await (bundle ?? rootBundle).loadString(
      'assets/data/additives.json',
    );
    return AdditiveRepository.fromJsonString(source);
  }

  factory AdditiveRepository.fromJsonString(String source) {
    final Map<String, dynamic> root =
        jsonDecode(source) as Map<String, dynamic>;
    final List<dynamic> raw =
        root['additives'] as List<dynamic>? ?? <dynamic>[];
    final List<Additive> items = raw
        .map((dynamic e) => Additive.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
    final Map<String, Additive> byCode = <String, Additive>{};
    for (final Additive a in items) {
      byCode[a.code] = a;
    }
    final Map<String, Additive> aliasIndex = <String, Additive>{};
    for (final Additive a in items) {
      for (final String alias in a.aliases) {
        final String? key = _aliasKey(alias);
        if (key == null) continue;
        // Более длинный псевдоним важнее: «глутамат натрия» точнее, чем «глутамат».
        aliasIndex.putIfAbsent(key, () => a);
      }
    }
    return AdditiveRepository._(
      items,
      byCode,
      aliasIndex,
      (root['version'] as String?) ?? '1.0',
    );
  }

  /// Ключ для поиска по названию: только буквы/цифры в нижнем регистре.
  /// Слишком короткие и чисто цифровые псевдонимы отбрасываем.
  static String? _aliasKey(String alias) {
    final String normalized = alias
        .toLowerCase()
        .replaceAll('ё', 'е')
        .replaceAll(RegExp(r'[^a-zа-я0-9]+'), ' ')
        .trim();
    if (normalized.isEmpty) return null;
    if (RegExp(r'^[еe]?\s?\d{3,4}[a-z]?$').hasMatch(normalized)) return null;
    final String letters = normalized.replaceAll(RegExp(r'[^a-zа-я]'), '');
    if (letters.length < 5) return null;
    return normalized;
  }

  Additive? byCode(String code) => _byCode[normalizeCode(code)];

  static String normalizeCode(String code) {
    String value = code
        .trim()
        .toUpperCase()
        .replaceAll('Е', 'E')
        .replaceAll(RegExp(r'[\s\-–—−]'), '');
    if (!value.startsWith('E')) value = 'E$value';
    if (value.length > 1) {
      value = 'E${value.substring(1).toLowerCase()}';
    }
    return value;
  }

  List<Additive> search(String query) {
    final String q = query.trim().toLowerCase().replaceAll('ё', 'е');
    if (q.isEmpty) return all;
    final String digits = q.replaceAll(RegExp(r'[^0-9a-z]'), '');
    return all
        .where((Additive a) {
          if (a.code.toLowerCase().contains(digits) && digits.isNotEmpty) {
            return true;
          }
          if (a.name.toLowerCase().replaceAll('ё', 'е').contains(q)) {
            return true;
          }
          if (a.nameEn.toLowerCase().contains(q)) return true;
          if (a.groupLabel.toLowerCase().contains(q)) return true;
          return a.aliases.any((String alias) => alias.contains(q));
        })
        .toList(growable: false);
  }

  List<Additive> byGroup(String group) =>
      all.where((Additive a) => a.group == group).toList(growable: false);
}
