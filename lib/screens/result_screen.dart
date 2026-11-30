import 'package:flutter/material.dart';

import '../models/additive.dart';
import '../models/scan.dart';
import '../theme.dart';
import '../widgets/additive_tile.dart';
import '../widgets/common.dart';
import '../widgets/risk_donut.dart';
import '../widgets/score_gauge.dart';
import 'additive_detail_screen.dart';
import 'methodology_screen.dart';

class ResultScreen extends StatefulWidget {
  const ResultScreen({
    super.key,
    required this.report,
    required this.text,
    required this.spans,
    required this.record,
    this.fromHistory = false,
    this.barcode,
    this.productName,
  });

  final HealthReport report;
  final String text;
  final List<CodeSpan> spans;
  final ScanRecord record;
  final bool fromHistory;
  final String? barcode;
  final String? productName;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  bool _expandedText = false;

  int get _riskLevel {
    final int score = widget.report.score;
    if (score >= 75) return 4;
    if (score >= 55) return 3;
    if (score >= 35) return 2;
    if (score >= 15) return 1;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final HealthReport report = widget.report;
    final Color accent = riskColor(_riskLevel);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Результат проверки'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        actions: <Widget>[
          IconButton(
            tooltip: 'Как мы считаем риск',
            icon: const Icon(Icons.science_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const MethodologyScreen(),
              ),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
            children: <Widget>[
              _ScoreHeader(report: report, accent: accent),
              const SizedBox(height: 18),
              if (widget.barcode != null ||
                  widget.productName != null) ...<Widget>[
                _ProductBanner(
                  barcode: widget.barcode,
                  productName: widget.productName,
                ),
                const SizedBox(height: 18),
              ],
              if (report.flags.isNotEmpty) ...<Widget>[
                ...report.flags.map((HealthFlag f) => FlagCard(flag: f)),
                const SizedBox(height: 8),
              ],
              SoftCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    RiskDonut(byRisk: report.byRisk, total: report.total),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text(
                            'Распределение по риску',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 8),
                          RiskLegend(byRisk: report.byRisk),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (report.byGroup.isNotEmpty) ...<Widget>[
                const SizedBox(height: 18),
                SoftCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        'Категории добавок',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: report.byGroup.entries
                            .map(
                              (MapEntry<String, int> e) => Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.background,
                                  borderRadius: BorderRadius.circular(30),
                                  border: Border.all(color: AppColors.line),
                                ),
                                child: Text(
                                  '${e.key} · ${e.value}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.inkSoft,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            )
                            .toList(growable: false),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 22),
              SectionHeader(
                title: 'Добавки в составе',
                subtitle: report.total == 0
                    ? 'Ни одного кода Е не найдено'
                    : '${report.total} найдено, отсортированы по риску',
              ),
              if (report.total == 0)
                const EmptyState(
                  icon: Icons.check_circle_outline_rounded,
                  title: 'Е-добавок не найдено',
                  description:
                      'В этом составе нет кодов Е. Если текст распознан '
                      'не полностью — попробуйте другое фото или вставьте '
                      'состав вручную.',
                )
              else
                ...report.additives.map(
                  (Additive additive) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AdditiveTile(
                      additive: additive,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              AdditiveDetailScreen(additive: additive),
                        ),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              _RecognizedText(
                text: widget.text,
                spans: widget.spans,
                expanded: _expandedText,
                onToggle: () => setState(() => _expandedText = !_expandedText),
                title: widget.barcode != null
                    ? 'Состав из Open Food Facts'
                    : widget.fromHistory
                    ? 'Сохранённый текст'
                    : 'Распознанный текст',
              ),
              const SizedBox(height: 18),
              Row(
                children: <Widget>[
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(
                        Icons.document_scanner_outlined,
                        size: 19,
                      ),
                      label: const Text('Проверить ещё'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'Оценка носит информационный характер: она не учитывает '
                'количество съеденного и индивидуальные особенности. '
                'Данные — EFSA, Регламент (ЕС) 1333/2008, IARC, FDA. '
                'Составы по штрихкоду — Open Food Facts (ODbL).',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10.5,
                  height: 1.4,
                  color: AppColors.inkFaint,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductBanner extends StatelessWidget {
  const _ProductBanner({this.barcode, this.productName});

  final String? barcode;
  final String? productName;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.lime,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.qr_code_2_rounded,
              color: AppColors.brandDeep,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  productName?.trim().isNotEmpty == true
                      ? productName!
                      : 'Товар по штрихкоду',
                  style: const TextStyle(
                    fontSize: 14.5,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                    color: AppColors.brandDeep,
                  ),
                ),
                if (barcode != null) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    'Штрихкод $barcode · Open Food Facts (ODbL)',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.brandDeep.withValues(alpha: 0.7),
                    ),
                  ),
                ],
                const SizedBox(height: 5),
                Text(
                  'Состав взят из открытой базы и мог измениться — '
                  'сверьтесь с упаковкой.',
                  style: TextStyle(
                    fontSize: 10.5,
                    height: 1.35,
                    color: AppColors.brandDeep.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScoreHeader extends StatelessWidget {
  const _ScoreHeader({required this.report, required this.accent});

  final HealthReport report;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          colors: <Color>[
            Color(0xFF0A3B21),
            Color(0xFF14532D),
            Color(0xFF0F766E),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x33166B3F),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              ScoreGauge(score: report.score, color: accent, size: 132),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Индекс риска состава',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFFB9D9C5),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      report.rating,
                      style: const TextStyle(
                        fontSize: 22,
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      report.advice,
                      style: const TextStyle(
                        fontSize: 11.5,
                        height: 1.45,
                        color: Color(0xFFCFE7D6),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: StatPill(
                  value: '${report.total}',
                  label: 'добавок',
                  light: true,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: StatPill(
                  value: '${report.highRiskCount}',
                  label: 'риск 3–4',
                  light: true,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: StatPill(
                  value: '${report.byGroup.length}',
                  label: 'категорий',
                  light: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RecognizedText extends StatelessWidget {
  const _RecognizedText({
    required this.text,
    required this.spans,
    required this.expanded,
    required this.onToggle,
    required this.title,
  });

  final String text;
  final List<CodeSpan> spans;
  final bool expanded;
  final VoidCallback onToggle;
  final String title;

  @override
  Widget build(BuildContext context) {
    final String shown = text.trim().isEmpty ? '—' : text.trim();
    final bool canExpand = shown.length > 240;

    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.text_snippet_outlined,
                size: 17,
                color: AppColors.inkSoft,
              ),
              const SizedBox(width: 7),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              const Spacer(),
              if (canExpand)
                TextButton(
                  onPressed: onToggle,
                  child: Text(expanded ? 'Свернуть' : 'Показать'),
                ),
            ],
          ),
          const SizedBox(height: 6),
          SelectableText.rich(
            _buildSpan(context, shown, spans, expanded || !canExpand),
            style: const TextStyle(
              fontSize: 12.5,
              height: 1.55,
              color: AppColors.inkSoft,
            ),
          ),
        ],
      ),
    );
  }

  TextSpan _buildSpan(
    BuildContext context,
    String text,
    List<CodeSpan> spans,
    bool full,
  ) {
    final List<CodeSpan> valid =
        spans
            .where(
              (CodeSpan s) =>
                  s.start >= 0 && s.end <= text.length && s.end > s.start,
            )
            .toList(growable: false)
          ..sort((CodeSpan a, CodeSpan b) => a.start.compareTo(b.start));

    final String body;
    final int limit;
    if (!full && text.length > 240) {
      body = '${text.substring(0, 240)}…';
      limit = 240;
    } else {
      body = text;
      limit = text.length;
    }

    final List<TextSpan> children = <TextSpan>[];
    int cursor = 0;
    for (final CodeSpan span in valid) {
      if (span.start >= limit) break;
      if (span.start < cursor) continue;
      if (span.start > cursor) {
        children.add(TextSpan(text: body.substring(cursor, span.start)));
      }
      final int end = span.end > limit ? limit : span.end;
      children.add(
        TextSpan(
          text: body.substring(span.start, end),
          style: TextStyle(
            color: riskColor(span.risk),
            fontWeight: FontWeight.w800,
            backgroundColor: riskSoftColor(span.risk),
          ),
        ),
      );
      cursor = end;
    }
    if (cursor < body.length) {
      children.add(TextSpan(text: body.substring(cursor)));
    }
    return TextSpan(children: children);
  }
}
