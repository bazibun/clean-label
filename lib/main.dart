import 'package:flutter/material.dart';

import 'app.dart';
import 'data/additive_repository.dart';
import 'data/scan_history_store.dart';
import 'services/health_scorer.dart';
import 'services/label_parser.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final AdditiveRepository repository = await AdditiveRepository.load();
  final AppState state = AppState(
    repository: repository,
    parser: LabelParser(repository),
    scorer: const HealthScorer(),
    store: ScanHistoryStore(),
  );
  await state.init();

  runApp(CleanLabelApp(state: state));
}
