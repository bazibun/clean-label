import 'dart:io';

import 'package:clean_label/data/additive_repository.dart';
import 'package:clean_label/data/scan_history_store.dart';
import 'package:clean_label/models/additive.dart';
import 'package:clean_label/models/barcode_product.dart';
import 'package:clean_label/models/scan.dart';
import 'package:clean_label/services/barcode/barcode_lookup_service.dart';
import 'package:clean_label/services/health_scorer.dart';
import 'package:clean_label/services/label_parser.dart';
import 'package:clean_label/services/ocr/ocr_service.dart';
import 'package:clean_label/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

AdditiveRepository? _repository;

/// Настоящая база из assets: тесты проверяют реальные данные, а не заглушку.
AdditiveRepository testRepository() {
  return _repository ??= AdditiveRepository.fromJsonString(
    File('assets/data/additives.json').readAsStringSync(),
  );
}

Future<AppState> createTestState() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AdditiveRepository repository = testRepository();
  final AppState state = AppState(
    repository: repository,
    parser: LabelParser(repository),
    scorer: const HealthScorer(),
    store: ScanHistoryStore(),
  );
  await state.init();
  return state;
}

DetectedAdditive detected(Additive additive) => DetectedAdditive(
  additive: additive,
  code: additive.code,
  source: MatchSource.code,
);

/// Заглушка OCR: тесты не должны трогать ML Kit и image_picker.
class FakeOcr implements OcrService {
  @override
  bool get isSupported => false;

  @override
  String get engineName => 'fake';

  @override
  bool get needsNetwork => false;

  @override
  Future<OcrResult> recognize(OcrImage image) async =>
      const OcrResult(text: '', engine: 'fake', error: 'OCR отключён в тестах');

  @override
  Future<void> dispose() async {}
}

/// Заглушка поиска по штрихкоду: не ходит в сеть.
class FakeBarcodeService implements BarcodeLookupService {
  FakeBarcodeService(this.result);

  final BarcodeLookup result;

  @override
  Duration get timeout => const Duration(seconds: 1);

  @override
  Future<BarcodeLookup> lookup(String input) async => result;

  @override
  void dispose() {}
}
