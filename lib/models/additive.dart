import 'dart:ui' show Color;

import '../theme.dart';

/// Пищевая добавка из базы. [isKnown] == false для кодов, которых нет в базе.
class Additive {
  const Additive({
    required this.code,
    required this.name,
    required this.nameEn,
    required this.group,
    required this.groupLabel,
    required this.originLabel,
    required this.adi,
    required this.summary,
    required this.effects,
    required this.aliases,
    required this.tags,
    required this.status,
    required this.risk,
    this.isKnown = true,
  });

  final String code;
  final String name;
  final String nameEn;
  final String group;
  final String groupLabel;
  final String originLabel;
  final String adi;
  final String summary;
  final List<String> effects;
  final List<String> aliases;
  final List<String> tags;
  final String status;
  final int risk;
  final bool isKnown;

  String get riskLabel =>
      risk >= 0 && risk < kRiskLabels.length ? kRiskLabels[risk] : 'Нет данных';

  String get riskDescription => risk >= 0 && risk < kRiskDescriptions.length
      ? kRiskDescriptions[risk]
      : 'Добавки нет в базе: мы не знаем её свойств. Проверьте код на упаковке.';

  bool get bannedInEu => tags.contains('eu_banned');
  bool get isSouthampton => tags.contains('southampton');
  bool get isAllergen => tags.contains('allergen');
  bool get isSweetener => group == 'sweetener';

  Color get color => riskColor(risk);
  Color get softColor => riskSoftColor(risk);

  factory Additive.fromJson(Map<String, dynamic> json) {
    List<String> strings(String key) =>
        (json[key] as List<dynamic>? ?? const <dynamic>[])
            .map((dynamic e) => e.toString())
            .toList(growable: false);
    return Additive(
      code: json['code'] as String,
      name: json['name'] as String,
      nameEn: json['nameEn'] as String? ?? '',
      group: json['group'] as String? ?? 'other',
      groupLabel: json['groupLabel'] as String? ?? 'Прочее',
      originLabel: json['originLabel'] as String? ?? '',
      adi: json['adi'] as String? ?? '',
      summary: json['summary'] as String? ?? '',
      effects: strings('effects'),
      aliases: strings('aliases'),
      tags: strings('tags'),
      status: json['status'] as String? ?? '',
      risk: (json['risk'] as num?)?.toInt() ?? -1,
    );
  }

  /// Заглушка для кода, которого нет в базе.
  factory Additive.unknown(String code) => Additive(
    code: code.toUpperCase(),
    name: 'Добавка вне базы',
    nameEn: '',
    group: 'other',
    groupLabel: 'Неизвестная категория',
    originLabel: 'неизвестно',
    adi: '',
    summary:
        'Этого кода нет в нашей базе. Возможно, опечатка в составе или редкая добавка. '
        'Проверьте код на упаковке и официальные источники.',
    effects: const <String>[],
    aliases: const <String>[],
    tags: const <String>[],
    status: 'Нет данных',
    risk: -1,
    isKnown: false,
  );
}
