import 'additive.dart';

enum MatchSource { code, codeRepaired, alias }

/// Найденная в тексте добавка.
class DetectedAdditive {
  const DetectedAdditive({
    required this.additive,
    required this.code,
    required this.source,
    this.start = -1,
    this.end = -1,
  });

  final Additive additive;
  final String code;
  final MatchSource source;
  final int start;
  final int end;

  double get confidence {
    switch (source) {
      case MatchSource.code:
        return 1;
      case MatchSource.codeRepaired:
        return 0.75;
      case MatchSource.alias:
        return 0.7;
    }
  }
}

/// Участок исходного текста с кодом добавки — для подсветки.
class CodeSpan {
  const CodeSpan({
    required this.start,
    required this.end,
    required this.code,
    required this.risk,
  });

  final int start;
  final int end;
  final String code;
  final int risk;
}

class ParsedLabel {
  const ParsedLabel({
    required this.text,
    required this.detected,
    required this.codeSpans,
  });

  final String text;
  final List<DetectedAdditive> detected;
  final List<CodeSpan> codeSpans;

  List<Additive> get additives =>
      detected.map((DetectedAdditive d) => d.additive).toList(growable: false);
}

enum FlagLevel { info, warning, danger }

class HealthFlag {
  const HealthFlag({
    required this.id,
    required this.title,
    required this.description,
    required this.level,
    this.codes = const <String>[],
  });

  final String id;
  final String title;
  final String description;
  final FlagLevel level;
  final List<String> codes;
}

enum ScanSource { camera, gallery, text, demo, barcode }

class ScanRecord {
  const ScanRecord({
    required this.id,
    required this.createdAt,
    required this.score,
    required this.rating,
    required this.codes,
    required this.source,
    required this.preview,
    this.sampleId,
    this.barcode,
    this.productName,
  });

  final String id;
  final DateTime createdAt;
  final int score;
  final String rating;
  final List<String> codes;
  final ScanSource source;
  final String preview;
  final String? sampleId;
  final String? barcode;
  final String? productName;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'createdAt': createdAt.toIso8601String(),
    'score': score,
    'rating': rating,
    'codes': codes,
    'source': source.name,
    'preview': preview,
    if (sampleId != null) 'sampleId': sampleId,
    if (barcode != null) 'barcode': barcode,
    if (productName != null) 'productName': productName,
  };

  factory ScanRecord.fromJson(Map<String, dynamic> json) => ScanRecord(
    id: json['id'] as String,
    createdAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
    score: (json['score'] as num?)?.toInt() ?? 0,
    rating: json['rating'] as String? ?? '',
    codes: (json['codes'] as List<dynamic>? ?? const <dynamic>[])
        .map((dynamic e) => e.toString())
        .toList(growable: false),
    source: ScanSource.values.firstWhere(
      (ScanSource s) => s.name == json['source'],
      orElse: () => ScanSource.text,
    ),
    preview: json['preview'] as String? ?? '',
    sampleId: json['sampleId'] as String?,
    barcode: json['barcode'] as String?,
    productName: json['productName'] as String?,
  );
}

/// Итоговая оценка состава.
class HealthReport {
  const HealthReport({
    required this.score,
    required this.rawPoints,
    required this.maxRisk,
    required this.byRisk,
    required this.byGroup,
    required this.flags,
    required this.ultraProcessed,
    required this.unknownCount,
    required this.additives,
  });

  final int score;
  final double rawPoints;
  final int maxRisk;
  final Map<int, int> byRisk;
  final Map<String, int> byGroup;
  final List<HealthFlag> flags;
  final bool ultraProcessed;
  final int unknownCount;
  final List<Additive> additives;

  int get total => additives.length;
  int get highRiskCount => (byRisk[3] ?? 0) + (byRisk[4] ?? 0);

  String get rating {
    if (score >= 75) return 'Высокий риск';
    if (score >= 55) return 'Повышенный риск';
    if (score >= 35) return 'Умеренный риск';
    if (score >= 15) return 'Низкий риск';
    return 'Чистый состав';
  }

  String get advice {
    if (score >= 75) {
      return 'В составе несколько добавок с серьёзными ограничениями. '
          'Если продукт можно заменить — лучше найти аналог.';
    }
    if (score >= 55) {
      return 'Несколько проблемных добавок. Для ежедневного употребления '
          'лучше выбрать продукт с более коротким составом.';
    }
    if (score >= 35) {
      return 'Есть добавки с известными ограничениями. Умеренное потребление '
          'и разнообразный рацион снижают риски.';
    }
    if (score >= 15) {
      return 'Состав в целом спокойный: всего пара добавок с невысоким риском.';
    }
    return 'Опасных для здоровья добавок не найдено.';
  }
}
