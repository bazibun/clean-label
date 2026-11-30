import 'package:clean_label/data/additive_repository.dart';
import 'package:clean_label/models/additive.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_app.dart';

void main() {
  final AdditiveRepository repository = testRepository();

  test('база загружается и содержит частые добавки', () {
    expect(repository.size, greaterThanOrEqualTo(300));
    expect(repository.version, isNotEmpty);
    expect(repository.byCode('E102'), isNotNull);
    expect(repository.byCode('E322'), isNotNull);
  });

  test('нормализует код', () {
    expect(AdditiveRepository.normalizeCode('е-621'), 'E621');
    expect(AdditiveRepository.normalizeCode('E 150 d'), 'E150d');
    expect(AdditiveRepository.normalizeCode('102'), 'E102');
    expect(AdditiveRepository.normalizeCode(' e102 '), 'E102');
  });

  test('находит добавку по коду в любом регистре', () {
    expect(repository.byCode('e150D')?.code, 'E150d');
    expect(repository.byCode('Е338')?.code, 'E338');
  });

  test('индекс псевдонимов отбрасывает коды и короткие слова', () {
    expect(repository.aliasIndex['e621'], isNull);
    expect(repository.aliasIndex['msg'], isNull);
    expect(repository.aliasIndex['bha'], isNull);
    expect(repository.aliasIndex['глутамат натрия']?.code, 'E621');
    expect(repository.aliasIndex['тартразин']?.code, 'E102');
  });

  test('поиск работает по названию, коду и группе', () {
    expect(
      repository.search('тартразин').map((Additive a) => a.code),
      contains('E102'),
    );
    expect(
      repository.search('e102').map((Additive a) => a.code),
      contains('E102'),
    );

    final List<Additive> colors = repository.search('краситель');
    expect(colors, isNotEmpty);
    expect(colors.every((Additive a) => a.groupLabel == 'Краситель'), isTrue);
  });

  test('byGroup возвращает только нужную категорию', () {
    final List<Additive> sweeteners = repository.byGroup('sweetener');

    expect(sweeteners, isNotEmpty);
    expect(sweeteners.every((Additive a) => a.group == 'sweetener'), isTrue);
  });
}
