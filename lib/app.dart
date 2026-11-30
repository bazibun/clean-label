import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'screens/shell_screen.dart';
import 'services/barcode/barcode_lookup_service.dart';
import 'services/ocr/ocr_service.dart';
import 'state/app_state.dart';
import 'theme.dart';

/// Корневой виджет: провайдер состояния, тема и оболочка с разделами.
class CleanLabelApp extends StatelessWidget {
  const CleanLabelApp({
    super.key,
    required this.state,
    this.ocr,
    this.barcodeService,
  });

  final AppState state;

  /// Подмена OCR-движка для тестов.
  final OcrService? ocr;

  /// Подмена поиска по штрихкоду для тестов.
  final BarcodeLookupService? barcodeService;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(
        title: 'Чистая этикетка',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: ShellScreen(ocr: ocr, barcodeService: barcodeService),
      ),
    );
  }
}
