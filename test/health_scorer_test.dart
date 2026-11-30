import 'package:clean_label/models/additive.dart';
import 'package:clean_label/models/scan.dart';
import 'package:clean_label/services/health_scorer.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_app.dart';

void main() {
  const HealthScorer scorer = HealthScorer();
  final repository = testRepository();

  HealthReport scoreCodes(List<String> codes) => scorer.score(
    codes
        .map((String code) => detected(repository.byCode(code)!))
        .toList(growable: false),
  );

  test('пустой состав — это чистый ноль', () {
    final HealthReport report = scorer.score(const <DetectedAdditive>[]);

    expect(report.score, 0);
    expect(report.rating, 'Чистый состав');
    expect(report.rawPoints, 0);
    expect(report.total, 0);
    expect(report.flags, isEmpty);
    expect(report.ultraProcessed, isFalse);
    expect(report.byRisk.values.every((int count) => count == 0), isTrue);
  });

  test('самая рискованная добавка задаёт нижнюю границу', () {
    final HealthReport report = scoreCodes(<String>['E171']);

    expect(report.maxRisk, 4);
    expect(report.score, HealthScorer.floors[4]);
    expect(report.rating, 'Повышенный риск');
    expect(report.additives.single.code, 'E171');
  });

  test('баллы нескольких добавок суммируются', () {
    final HealthReport report = scoreCodes(<String>['E102', 'E211', 'E338']);

    expect(report.total, 3);
    expect(report.byRisk[3], 1);
    expect(report.byRisk[2], 2);
    expect(report.rawPoints, 7 + 3 + 3);
    expect(report.score, inInclusiveRange(35, 74));
    expect(report.highRiskCount, 1);
  });

  test('неизвестная добавка даёт полбалла и флаг', () {
    final Additive unknown = Additive.unknown('E1521');
    final HealthReport report = scorer.score(<DetectedAdditive>[
      DetectedAdditive(
        additive: unknown,
        code: unknown.code,
        source: MatchSource.code,
      ),
    ]);

    expect(report.rawPoints, 0.5);
    expect(report.unknownCount, 1);
    expect(report.byRisk.values.every((int count) => count == 0), isTrue);
    expect(report.flags.map((HealthFlag f) => f.id), contains('unknown'));
    expect(report.rating, 'Чистый состав');
  });

  test('флаги собираются по тегам добавок', () {
    final HealthReport report = scoreCodes(<String>[
      'E171',
      'E250',
      'E951',
      'E102',
    ]);

    final List<String> ids = report.flags
        .map((HealthFlag f) => f.id)
        .toList(growable: false);
    expect(
      ids,
      containsAll(<String>['eu_banned', 'nitrite', 'phenylketonuria']),
    );
    expect(ids, containsAll(<String>['southampton', 'sweetener']));
    expect(report.flags.first.level, FlagLevel.danger);
  });

  test('два фосфата включают отдельный флаг', () {
    final HealthReport report = scoreCodes(<String>['E338', 'E450']);

    expect(report.flags.map((HealthFlag f) => f.id), contains('phosphate'));
  });

  test('четыре маркера ультрапереработки включают NOVA-флаг', () {
    final HealthReport report = scoreCodes(<String>[
      'E102',
      'E621',
      'E951',
      'E476',
    ]);

    expect(report.ultraProcessed, isTrue);
    expect(report.flags.map((HealthFlag f) => f.id), contains('ultra'));
  });

  test('рейтинг меняется по порогам', () {
    expect(scoreCodes(<String>['E301']).rating, 'Чистый состав');
    expect(scoreCodes(<String>['E621']).rating, 'Низкий риск');
    expect(scoreCodes(<String>['E102']).rating, 'Умеренный риск');
    expect(scoreCodes(<String>['E171']).rating, 'Повышенный риск');
  });
}
