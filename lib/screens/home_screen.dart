import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../data/demo_samples.dart';
import '../models/barcode_product.dart';
import '../models/scan.dart';
import '../services/barcode/barcode_lookup_service.dart';
import '../services/ocr/ocr_factory.dart';
import '../services/ocr/ocr_service.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'barcode_scanner_screen.dart';
import 'result_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.ocr, this.barcodeService});

  /// Позволяет подменить OCR в тестах; в приложении движок создаётся сам.
  final OcrService? ocr;

  /// Позволяет подменить поиск по штрихкоду в тестах.
  final BarcodeLookupService? barcodeService;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ImagePicker _picker = ImagePicker();
  OcrService? _ocr;
  late final BarcodeLookupService _barcodeService;
  late final bool _ownsBarcodeService;
  bool _busyDialogOpen = false;
  Map<String, HealthReport> _demoReports = <String, HealthReport>{};

  @override
  void initState() {
    super.initState();
    _ocr = widget.ocr ?? createOcrService();
    _ownsBarcodeService = widget.barcodeService == null;
    _barcodeService = widget.barcodeService ?? BarcodeLookupService();
    final AppState state = context.read<AppState>();
    _demoReports = <String, HealthReport>{
      for (final DemoLabel sample in kDemoLabels)
        sample.id: state.analyze(sample.text),
    };
  }

  @override
  void dispose() {
    _ocr?.dispose();
    if (_ownsBarcodeService) _barcodeService.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        maxWidth: 2400,
        imageQuality: 92,
      );
      if (file == null) return;
      await _runOcr(file, source);
    } catch (error) {
      _showError('Не удалось открыть изображение: $error');
    }
  }

  Future<void> _runOcr(XFile file, ImageSource source) async {
    final OcrService? ocr = _ocr;
    if (ocr == null || !ocr.isSupported) {
      await _openTextInput();
      return;
    }
    _showBusy(
      ocr.needsNetwork
          ? 'Загружаем OCR-движок и читаем этикетку…'
          : 'Распознаём текст на этикетке…',
    );
    try {
      final Uint8List bytes = await file.readAsBytes();
      final OcrResult result = await ocr.recognize(
        OcrImage(bytes: bytes, path: kIsWeb ? null : file.path),
      );
      _hideBusy();
      if (!mounted) return;
      if (!result.isSuccess) {
        _showError(result.error ?? 'Текст на фото не распознан');
        await _openTextInput();
        return;
      }
      await _analyze(
        result.text,
        source == ImageSource.camera ? ScanSource.camera : ScanSource.gallery,
      );
    } catch (error) {
      _hideBusy();
      _showError('Ошибка распознавания: $error');
    }
  }

  Future<void> _analyze(
    String text,
    ScanSource source, {
    String? sampleId,
  }) async {
    final AppState state = context.read<AppState>();
    final ParsedLabel parsed = state.parser.parse(text);
    final HealthReport report = state.scorer.score(parsed.detected);
    final ScanRecord record = await state.record(
      report: report,
      text: text,
      source: source,
      sampleId: sampleId,
    );
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ResultScreen(
          report: report,
          text: text,
          spans: parsed.codeSpans,
          record: record,
        ),
      ),
    );
  }

  Future<void> _openTextInput() async {
    final String? text = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      builder: (_) => const _TextInputSheet(),
    );
    if (!mounted) return;
    if (text != null && text.trim().isNotEmpty) {
      await _analyze(text, ScanSource.text);
    }
  }

  Future<void> _openBarcodeOptions() async {
    final _BarcodeAction? action = await showModalBottomSheet<_BarcodeAction>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      builder: (_) => const _BarcodeOptionsSheet(),
    );
    if (!mounted || action == null) return;
    if (action == _BarcodeAction.camera) {
      await _scanBarcode();
    } else {
      await _enterBarcode();
    }
  }

  Future<void> _scanBarcode() async {
    final BarcodeScanOutcome? outcome = await Navigator.of(context)
        .push<BarcodeScanOutcome>(
          MaterialPageRoute<BarcodeScanOutcome>(
            builder: (_) => const BarcodeScannerScreen(),
          ),
        );
    if (!mounted || outcome == null) return;
    if (outcome.manual || outcome.code == null) {
      await _enterBarcode();
      return;
    }
    await _lookupBarcode(outcome.code!);
  }

  Future<void> _enterBarcode() async {
    final String? code = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      builder: (_) => const _BarcodeInputSheet(),
    );
    if (!mounted || code == null) return;
    await _lookupBarcode(code);
  }

  Future<void> _lookupBarcode(String code) async {
    _showBusy('Ищем состав в Open Food Facts…');
    BarcodeLookup lookup;
    try {
      lookup = await _barcodeService.lookup(code);
    } catch (error) {
      _hideBusy();
      _showError('Не удалось выполнить поиск: $error');
      return;
    }
    _hideBusy();
    if (!mounted) return;

    switch (lookup) {
      case BarcodeFound(product: final BarcodeProduct product):
        if (!product.hasIngredients) {
          await _showBarcodeMiss(product: product);
          return;
        }
        await _analyzeProduct(product);
      case BarcodeNotFound(:final String barcode):
        await _showBarcodeMiss(barcode: barcode);
      case BarcodeInvalid():
        _showError('Штрихкод должен содержать 8–14 цифр.');
      case BarcodeFailure(:final String message):
        _showError(message);
    }
  }

  Future<void> _analyzeProduct(BarcodeProduct product) async {
    final AppState state = context.read<AppState>();
    final ParsedLabel parsed = state.parser.parse(product.ingredients);

    // Теги Open Food Facts помогают, когда в тексте добавка названа словами
    // («сахарный колер»), а кода Е рядом нет.
    final List<DetectedAdditive> detected = List<DetectedAdditive>.of(
      parsed.detected,
    );
    final Set<String> known = detected
        .map((DetectedAdditive d) => d.additive.code)
        .toSet();
    for (final String code in product.additiveCodes) {
      final additive = state.repository.byCode(code);
      if (additive != null && known.add(additive.code)) {
        detected.add(
          DetectedAdditive(
            additive: additive,
            code: additive.code,
            source: MatchSource.code,
          ),
        );
      }
    }

    final HealthReport report = state.scorer.score(detected);
    final ScanRecord record = await state.record(
      report: report,
      text: product.ingredients,
      source: ScanSource.barcode,
      barcode: product.barcode,
      productName: product.displayName,
    );
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ResultScreen(
          report: report,
          text: product.ingredients,
          spans: parsed.codeSpans,
          record: record,
          barcode: product.barcode,
          productName: product.displayName,
        ),
      ),
    );
  }

  Future<void> _showBarcodeMiss({
    String? barcode,
    BarcodeProduct? product,
  }) async {
    final _BarcodeFallback? fallback =
        await showModalBottomSheet<_BarcodeFallback>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          backgroundColor: Colors.white,
          builder: (_) => _BarcodeMissSheet(barcode: barcode, product: product),
        );
    if (!mounted || fallback == null) return;
    switch (fallback) {
      case _BarcodeFallback.camera:
        await _pick(ImageSource.camera);
      case _BarcodeFallback.text:
        await _openTextInput();
    }
  }

  void _showBusy(String label) {
    _busyDialogOpen = true;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      useRootNavigator: true,
      builder: (_) => PopScope(
        canPop: false,
        child: Dialog(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(strokeWidth: 2.6),
                ),
                const SizedBox(width: 18),
                Flexible(
                  child: Text(
                    label,
                    style: const TextStyle(fontSize: 14, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _hideBusy() {
    if (!_busyDialogOpen || !mounted) return;
    _busyDialogOpen = false;
    Navigator.of(context, rootNavigator: true).pop();
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _openDemo(DemoLabel sample) {
    final HealthReport? report = _demoReports[sample.id];
    if (report != null) {
      final AppState state = context.read<AppState>();
      final ParsedLabel parsed = state.parser.parse(sample.text);
      state
          .record(
            report: report,
            text: sample.text,
            source: ScanSource.demo,
            sampleId: sample.id,
          )
          .then((ScanRecord record) {
            if (!mounted) return;
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ResultScreen(
                  report: report,
                  text: sample.text,
                  spans: parsed.codeSpans,
                  record: record,
                ),
              ),
            );
          });
    }
  }

  void _openFromHistory(ScanRecord record) {
    final AppState state = context.read<AppState>();
    final HealthReport report = state.reportForRecord(record);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ResultScreen(
          report: report,
          text: record.preview,
          spans: const <CodeSpan>[],
          record: record,
          fromHistory: true,
          barcode: record.barcode,
          productName: record.productName,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = context.watch<AppState>();
    final bool ocrSupported = _ocr?.isSupported ?? false;

    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
            children: <Widget>[
              const _Header(),
              const SizedBox(height: 18),
              _Hero(
                ocrSupported: ocrSupported,
                needsNetwork: _ocr?.needsNetwork ?? false,
                onCamera: () => _pick(ImageSource.camera),
                onGallery: () => _pick(ImageSource.gallery),
                onText: _openTextInput,
              ),
              const SizedBox(height: 14),
              _BarcodeCard(onTap: _openBarcodeOptions),
              const SizedBox(height: 24),
              const SectionHeader(
                title: 'Попробовать на примере',
                subtitle: 'Настоящие составы с типичными добавками',
              ),
              SizedBox(
                height: 158,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  itemCount: kDemoLabels.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (BuildContext context, int index) {
                    final DemoLabel sample = kDemoLabels[index];
                    return _DemoCard(
                      sample: sample,
                      report: _demoReports[sample.id],
                      onTap: () => _openDemo(sample),
                    );
                  },
                ),
              ),
              const SizedBox(height: 26),
              SectionHeader(
                title: 'Недавние проверки',
                action: state.history.isEmpty
                    ? null
                    : TextButton(
                        onPressed: () => _showHistorySheet(context, state),
                        child: const Text('Все'),
                      ),
              ),
              if (state.history.isEmpty)
                const EmptyState(
                  icon: Icons.document_scanner_outlined,
                  title: 'Пока пусто',
                  description:
                      'Сканируйте этикетку или разберите демо-состав — '
                      'история появится здесь.',
                )
              else
                ...state.history
                    .take(3)
                    .map(
                      (ScanRecord record) => _HistoryRow(
                        record: record,
                        onTap: () => _openFromHistory(record),
                      ),
                    ),
              const SizedBox(height: 22),
              const _Disclaimer(),
            ],
          ),
        ),
      ),
    );
  }

  void _showHistorySheet(BuildContext context, AppState state) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.92,
        builder: (BuildContext ctx, ScrollController controller) {
          return Column(
            children: <Widget>[
              const SizedBox(height: 10),
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.line,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const Padding(
                padding: EdgeInsets.all(18),
                child: Text(
                  'История проверок',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  controller: controller,
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                  itemCount: state.history.length,
                  itemBuilder: (BuildContext context, int index) {
                    final ScanRecord record = state.history[index];
                    return _HistoryRow(
                      record: record,
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _openFromHistory(record);
                      },
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: <Color>[AppColors.brand, AppColors.teal],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(15),
          ),
          child: const Icon(Icons.eco_outlined, color: Colors.white, size: 26),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Чистая этикетка',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              Text(
                'разбор состава и Е-добавок',
                style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: AppColors.line),
          ),
          child: const Text(
            'beta',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.inkSoft,
            ),
          ),
        ),
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.ocrSupported,
    required this.needsNetwork,
    required this.onCamera,
    required this.onGallery,
    required this.onText,
  });

  final bool ocrSupported;
  final bool needsNetwork;
  final VoidCallback onCamera;
  final VoidCallback onGallery;
  final VoidCallback onText;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          colors: <Color>[
            Color(0xFF0A3B21),
            Color(0xFF166534),
            Color(0xFF0F766E),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x33166B3F),
            blurRadius: 26,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Stack(
        children: <Widget>[
          Positioned(
            right: -40,
            top: -50,
            child: Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.06),
              ),
            ),
          ),
          Positioned(
            right: 40,
            bottom: -70,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.05),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.bolt_rounded,
                        size: 14,
                        color: Color(0xFFB9F6CA),
                      ),
                      SizedBox(width: 4),
                      Text(
                        '5 секунд на проверку',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFD7F5DF),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Проверьте состав\nза 5 секунд',
                  style: TextStyle(
                    fontSize: 26,
                    height: 1.12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Наведите камеру на этикетку — приложение найдёт '
                  'Е-добавки и оценит риск состава.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: Color(0xFFCFE7D6),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: onCamera,
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.brandDeep,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                        ),
                        icon: const Icon(Icons.photo_camera_outlined, size: 20),
                        label: Text(
                          ocrSupported ? 'Сканировать' : 'Ввести текст',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    _GlassButton(
                      icon: Icons.photo_library_outlined,
                      tooltip: 'Из галереи',
                      onTap: onGallery,
                    ),
                    const SizedBox(width: 8),
                    _GlassButton(
                      icon: Icons.keyboard_alt_outlined,
                      tooltip: 'Вставить текст',
                      onTap: onText,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Icon(
                      ocrSupported
                          ? Icons.lock_outline_rounded
                          : Icons.info_outline_rounded,
                      size: 13,
                      color: Colors.white54,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        !ocrSupported
                            ? 'На этой платформе OCR недоступен — вставьте текст вручную.'
                            : needsNetwork
                            ? 'OCR работает в браузере: один раз нужен интернет.'
                            : 'Фото обрабатывается на устройстве и никуда не отправляется.',
                        style: const TextStyle(
                          fontSize: 10.5,
                          height: 1.35,
                          color: Colors.white54,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassButton extends StatelessWidget {
  const _GlassButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(15),
          child: SizedBox(
            width: 50,
            height: 50,
            child: Icon(icon, color: Colors.white, size: 22),
          ),
        ),
      ),
    );
  }
}

class _BarcodeCard extends StatelessWidget {
  const _BarcodeCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.line),
          ),
          padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
          child: Row(
            children: <Widget>[
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.lime,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.qr_code_scanner_rounded,
                  color: AppColors.brand,
                  size: 24,
                ),
              ),
              const SizedBox(width: 13),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Проверить по штрихкоду',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Состав из Open Food Facts — без фото этикетки',
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.3,
                        color: AppColors.inkSoft,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.inkFaint,
                size: 21,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DemoCard extends StatelessWidget {
  const _DemoCard({
    required this.sample,
    required this.report,
    required this.onTap,
  });

  final DemoLabel sample;
  final HealthReport? report;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final int score = report?.score ?? 0;
    return SizedBox(
      width: 178,
      child: Material(
        color: sample.background,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(sample.emoji, style: const TextStyle(fontSize: 24)),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Text(
                        '$score',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: sample.foreground,
                        ),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Text(
                  sample.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    color: sample.foreground,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  sample.subtitle,
                  style: TextStyle(
                    fontSize: 11,
                    color: sample.foreground.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.record, required this.onTap});

  final ScanRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color color = riskColor(
      record.score >= 75
          ? 4
          : record.score >= 55
          ? 3
          : record.score >= 35
          ? 2
          : record.score >= 15
          ? 1
          : 0,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.line),
            ),
            padding: const EdgeInsets.all(14),
            child: Row(
              children: <Widget>[
                Container(
                  width: 46,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    '${record.score}',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: color,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        record.productName ??
                            (record.preview.isEmpty
                                ? 'Без текста'
                                : record.preview),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          height: 1.35,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${formatDate(record.createdAt)} · '
                        '${record.codes.length} добавок'
                        '${record.barcode == null ? '' : ' · штрихкод'}',
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: AppColors.inkFaint,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.inkFaint,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Disclaimer extends StatelessWidget {
  const _Disclaimer();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.info_outline_rounded, size: 16, color: AppColors.inkFaint),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Оценка риска — информационная эвристика на основе открытых '
              'данных EFSA, ЕС и IARC. Штрихкоды ищутся в Open Food Facts '
              '(ODbL). Приложение не заменяет консультацию врача '
              'и не учитывает количество продукта в рационе.',
              style: TextStyle(
                fontSize: 10.8,
                height: 1.4,
                color: AppColors.inkSoft,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Отдельный stateful-виджет, чтобы контроллер жил ровно столько же,
/// сколько и нижняя панель: закрытие анимируется, и раньше поле успевало
/// обратиться к уже освобождённому контроллеру.
class _TextInputSheet extends StatefulWidget {
  const _TextInputSheet();

  @override
  State<_TextInputSheet> createState() => _TextInputSheetState();
}

class _TextInputSheetState extends State<_TextInputSheet> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final String value = _controller.text.trim();
    if (value.isEmpty) return;
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Center(
            child: Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.line,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Вставьте текст состава',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          const Text(
            'Скопируйте состав с сайта магазина или перепишите с упаковки. '
            'Коды Е можно писать как угодно: Е621, e-621, E 621.',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: AppColors.inkSoft,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            minLines: 4,
            maxLines: 7,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            decoration: const InputDecoration(
              hintText: 'Например: сахар, Е102, Е211, ароматизатор…',
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _submit,
              icon: const Icon(Icons.auto_awesome_outlined, size: 19),
              label: const Text('Оценить состав'),
            ),
          ),
        ],
      ),
    );
  }
}

enum _BarcodeAction { camera, manual }

enum _BarcodeFallback { camera, text }

class _BarcodeOptionsSheet extends StatelessWidget {
  const _BarcodeOptionsSheet();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const _SheetHandle(),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppColors.lime,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.qr_code_scanner_rounded,
                  color: AppColors.brand,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Проверка по штрихкоду',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Найдём товар в Open Food Facts и возьмём состав '
                      'из открытой базы. Штрихкод — это только код товара.',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: AppColors.inkSoft,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => Navigator.of(context).pop(_BarcodeAction.camera),
              icon: const Icon(Icons.photo_camera_outlined, size: 19),
              label: const Text('Сканировать камерой'),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => Navigator.of(context).pop(_BarcodeAction.manual),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.brand,
                side: const BorderSide(color: AppColors.line),
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: const Icon(Icons.keyboard_alt_outlined, size: 19),
              label: const Text('Ввести код вручную'),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Данные: Open Food Facts (ODbL). Введённый код отправляется '
            'в сервис, фото и история остаются на устройстве.',
            style: TextStyle(
              fontSize: 10.5,
              height: 1.4,
              color: AppColors.inkFaint,
            ),
          ),
        ],
      ),
    );
  }
}

class _BarcodeInputSheet extends StatefulWidget {
  const _BarcodeInputSheet();

  @override
  State<_BarcodeInputSheet> createState() => _BarcodeInputSheetState();
}

class _BarcodeInputSheetState extends State<_BarcodeInputSheet> {
  final TextEditingController _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final String code = _controller.text.trim();
    if (!RegExp(r'^\d{8,14}$').hasMatch(code)) {
      setState(() => _error = 'Введите от 8 до 14 цифр.');
      return;
    }
    Navigator.of(context).pop(code);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 22,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const _SheetHandle(),
          const SizedBox(height: 18),
          const Text(
            'Введите штрихкод',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          const Text(
            'Цифры под или над полосками. Обычно это EAN-13 из 13 цифр, '
            'но подойдут EAN-8, UPC и ITF-14.',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: AppColors.inkSoft,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.search,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(14),
            ],
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              hintText: 'Например, 4600000000000',
              errorText: _error,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _submit,
              icon: const Icon(Icons.search_rounded, size: 20),
              label: const Text('Найти состав'),
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Код отправится в Open Food Facts. Если товара нет в базе, '
            'предложим сфотографировать этикетку.',
            style: TextStyle(
              fontSize: 10.5,
              height: 1.4,
              color: AppColors.inkFaint,
            ),
          ),
        ],
      ),
    );
  }
}

class _BarcodeMissSheet extends StatelessWidget {
  const _BarcodeMissSheet({this.barcode, this.product});

  final String? barcode;
  final BarcodeProduct? product;

  @override
  Widget build(BuildContext context) {
    final bool foundProduct = product != null;
    final String displayBarcode = product?.barcode ?? barcode ?? '';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const _SheetHandle(),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppColors.amber.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.search_off_rounded,
                  color: AppColors.amber,
                  size: 25,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      foundProduct ? 'В базе нет состава' : 'Товар не найден',
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (foundProduct) ...<Widget>[
                      const SizedBox(height: 3),
                      Text(
                        product!.displayName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.inkSoft,
                        ),
                      ),
                    ],
                    if (displayBarcode.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 3),
                      Text(
                        'Штрихкод $displayBarcode',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.inkFaint,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            foundProduct
                ? 'Карточка товара есть, но поле состава не заполнено. '
                      'Можно сфотографировать этикетку или ввести состав '
                      'вручную.'
                : 'В Open Food Facts нет карточки с этим кодом. База '
                      'пополняется пользователями, и российские товары '
                      'представлены не полностью. Сфотографируйте этикетку '
                      'или введите состав вручную.',
            style: const TextStyle(
              fontSize: 12.5,
              height: 1.45,
              color: AppColors.inkSoft,
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () =>
                  Navigator.of(context).pop(_BarcodeFallback.camera),
              icon: const Icon(Icons.photo_camera_outlined, size: 19),
              label: const Text('Сфотографировать этикетку'),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => Navigator.of(context).pop(_BarcodeFallback.text),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.brand,
                side: const BorderSide(color: AppColors.line),
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: const Icon(Icons.keyboard_alt_outlined, size: 19),
              label: const Text('Ввести состав вручную'),
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Закрыть'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 44,
        height: 4,
        decoration: BoxDecoration(
          color: AppColors.line,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }
}
