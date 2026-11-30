import 'package:flutter/foundation.dart';

import '../data/additive_repository.dart';
import '../data/scan_history_store.dart';
import '../models/scan.dart';
import '../services/health_scorer.dart';
import '../services/label_parser.dart';

class AppState extends ChangeNotifier {
  AppState({
    required this.repository,
    required this.parser,
    required this.scorer,
    required this.store,
  });

  final AdditiveRepository repository;
  final LabelParser parser;
  final HealthScorer scorer;
  final ScanHistoryStore store;

  List<ScanRecord> history = <ScanRecord>[];
  bool historyLoaded = false;

  Future<void> init() async {
    history = await store.load();
    historyLoaded = true;
    notifyListeners();
  }

  HealthReport analyze(String text) =>
      scorer.score(parser.parse(text).detected);

  Future<ScanRecord> record({
    required HealthReport report,
    required String text,
    required ScanSource source,
    String? sampleId,
    String? barcode,
    String? productName,
  }) async {
    final String preview = text
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .replaceFirst(RegExp(r'^Состав:\s*', caseSensitive: false), '');
    final ScanRecord record = ScanRecord(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      createdAt: DateTime.now(),
      score: report.score,
      rating: report.rating,
      codes: report.additives
          .where((a) => a.isKnown)
          .map((a) => a.code)
          .toList(growable: false),
      source: source,
      preview: preview.length > 160 ? '${preview.substring(0, 160)}…' : preview,
      sampleId: sampleId,
      barcode: barcode,
      productName: productName,
    );
    history = <ScanRecord>[record, ...history];
    await store.save(history);
    notifyListeners();
    return record;
  }

  Future<void> deleteRecord(String id) async {
    history = history.where((ScanRecord r) => r.id != id).toList();
    await store.save(history);
    notifyListeners();
  }

  Future<void> clearHistory() async {
    history = <ScanRecord>[];
    await store.clear();
    notifyListeners();
  }

  HealthReport reportForRecord(ScanRecord record) {
    final List<DetectedAdditive> detected = <DetectedAdditive>[];
    for (final String code in record.codes) {
      final additive = repository.byCode(code);
      if (additive != null) {
        detected.add(
          DetectedAdditive(
            additive: additive,
            code: additive.code,
            source: MatchSource.code,
          ),
        );
      }
    }
    return scorer.score(detected);
  }
}
