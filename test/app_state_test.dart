import 'package:clean_label/data/scan_history_store.dart';
import 'package:clean_label/models/scan.dart';
import 'package:clean_label/services/health_scorer.dart';
import 'package:clean_label/services/label_parser.dart';
import 'package:clean_label/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  AppState newState() {
    final state = AppState(
      repository: testRepository(),
      parser: LabelParser(testRepository()),
      scorer: const HealthScorer(),
      store: ScanHistoryStore(),
    );
    return state;
  }

  test('проверка сохраняется и переживает перезапуск', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});

    final AppState first = newState();
    await first.init();

    final HealthReport report = first.analyze('Состав: сахар, Е102, Е211');
    final ScanRecord record = await first.record(
      report: report,
      text: 'Состав: сахар, Е102, Е211',
      source: ScanSource.demo,
      sampleId: 'soda',
    );

    expect(first.history, hasLength(1));
    expect(record.score, report.score);
    expect(record.codes, containsAll(<String>['E102', 'E211']));
    expect(record.preview, 'сахар, Е102, Е211');

    final AppState second = newState();
    await second.init();

    expect(second.history, hasLength(1));
    expect(second.history.single.id, record.id);
    expect(second.history.single.sampleId, 'soda');

    final HealthReport restored = second.reportForRecord(second.history.single);
    expect(restored.total, report.total);
    expect(restored.score, report.score);
  });

  test('штрихкод и название товара сохраняются в истории', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});

    final AppState first = newState();
    await first.init();
    final HealthReport report = first.analyze('вода, краситель Е150d');
    await first.record(
      report: report,
      text: 'вода, краситель Е150d',
      source: ScanSource.barcode,
      barcode: '5449000000996',
      productName: 'Coca-Cola Original',
    );

    final AppState second = newState();
    await second.init();

    final ScanRecord restored = second.history.single;
    expect(restored.source, ScanSource.barcode);
    expect(restored.barcode, '5449000000996');
    expect(restored.productName, 'Coca-Cola Original');
    expect(restored.preview, 'вода, краситель Е150d');
  });

  test('удаление и очистка истории пишутся в хранилище', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});

    final AppState state = newState();
    await state.init();
    final HealthReport report = state.analyze('Е621, Е102');
    await state.record(
      report: report,
      text: 'Е621, Е102',
      source: ScanSource.text,
    );
    await state.record(report: report, text: 'Е621', source: ScanSource.text);

    expect(state.history, hasLength(2));

    await state.deleteRecord(state.history.first.id);
    expect(state.history, hasLength(1));

    await state.clearHistory();
    expect(state.history, isEmpty);

    final AppState second = newState();
    await second.init();
    expect(second.history, isEmpty);
  });

  test('превью длинного текста обрезается', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = newState();
    await state.init();

    final String longText = 'Состав: ${'сахар, ' * 60}';
    final ScanRecord record = await state.record(
      report: state.analyze(longText),
      text: longText,
      source: ScanSource.text,
    );

    expect(record.preview.length, lessThanOrEqualTo(161));
    expect(record.preview.endsWith('…'), isTrue);
  });
}
