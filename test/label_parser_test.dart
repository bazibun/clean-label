import 'package:clean_label/data/additive_repository.dart';
import 'package:clean_label/models/scan.dart';
import 'package:clean_label/services/label_parser.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_app.dart';

void main() {
  late AdditiveRepository repository;
  late LabelParser parser;

  setUpAll(() {
    repository = testRepository();
    parser = LabelParser(repository);
  });

  List<String> codes(ParsedLabel parsed) =>
      parsed.detected.map((DetectedAdditive d) => d.code).toList();

  group('поиск кодов Е', () {
    test('понимает разные написания и кириллицу', () {
      final ParsedLabel parsed = parser.parse(
        'Состав: сахар, Е621, e-102, E 211, Е338.',
      );

      expect(
        codes(parsed),
        containsAll(<String>['E621', 'E102', 'E211', 'E338']),
      );
      expect(parsed.detected, hasLength(4));
      expect(
        parsed.detected.every(
          (DetectedAdditive d) => d.source == MatchSource.code,
        ),
        isTrue,
      );
    });

    test('сохраняет буквенный суффикс кода', () {
      final ParsedLabel parsed = parser.parse('краситель Е150d, вода');

      expect(codes(parsed), contains('E150d'));
      expect(parsed.detected.single.additive.name, contains('колер'));
    });

    test('исправляет цифры, перепутанные OCR', () {
      final ParsedLabel parsed = parser.parse('усилитель вкуса E62l');

      expect(codes(parsed), <String>['E621']);
      expect(parsed.detected.single.source, MatchSource.codeRepaired);
      expect(parsed.detected.single.confidence, 0.75);
    });

    test('исправляет O вместо нуля', () {
      final ParsedLabel parsed = parser.parse('антиокислитель E3O2');

      expect(codes(parsed), <String>['E302']);
      expect(parsed.detected.single.source, MatchSource.codeRepaired);
    });

    test('неизвестный код остаётся в результате', () {
      final ParsedLabel parsed = parser.parse('консервант Е1521');

      final DetectedAdditive found = parsed.detected.single;
      expect(found.code, 'E1521');
      expect(found.additive.isKnown, isFalse);
      expect(found.additive.risk, -1);
    });

    test('не дублирует один и тот же код', () {
      final ParsedLabel parsed = parser.parse('Е621, e-621, E 621');

      expect(codes(parsed), <String>['E621']);
    });

    test('не принимает буквы за код без цифр', () {
      final ParsedLabel parsed = parser.parse('E-mail для связи');

      expect(parsed.detected, isEmpty);
    });

    test('подсвечивает найденный код в исходном тексте', () {
      const String text = 'Состав: сахар, E621, соль';
      final ParsedLabel parsed = parser.parse(text);

      final CodeSpan span = parsed.codeSpans.single;
      expect(text.substring(span.start, span.end), 'E621');
      expect(span.risk, repository.byCode('E621')!.risk);
    });
  });

  group('поиск по названиям', () {
    test('находит добавку без кода', () {
      final ParsedLabel parsed = parser.parse('Состав: тартразин, сахар');

      final DetectedAdditive found = parsed.detected.single;
      expect(found.code, 'E102');
      expect(found.source, MatchSource.alias);
      expect(parsed.text.substring(found.start, found.end), 'тартразин');
    });

    test('код важнее названия и не даёт дубликата', () {
      final ParsedLabel parsed = parser.parse(
        'Состав: глутамат натрия, Е621, соль',
      );

      expect(codes(parsed), <String>['E621']);
      expect(parsed.detected.single.source, MatchSource.code);
    });

    test('понимает многословный псевдоним', () {
      final ParsedLabel parsed = parser.parse('мононатрия глутамат');

      expect(codes(parsed), <String>['E621']);
      expect(parsed.detected.single.source, MatchSource.alias);
    });
  });

  test('сортирует найденное по риску', () {
    final ParsedLabel parsed = parser.parse('Е301, Е102, Е338');

    expect(parsed.detected.map((DetectedAdditive d) => d.additive.risk), <int>[
      3,
      2,
      0,
    ]);
  });

  test('пустой текст даёт пустой разбор', () {
    final ParsedLabel parsed = parser.parse('   ');

    expect(parsed.detected, isEmpty);
    expect(parsed.codeSpans, isEmpty);
  });
}
