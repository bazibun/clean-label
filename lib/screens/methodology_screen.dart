import 'package:flutter/material.dart';

import '../models/scan.dart';
import '../services/health_scorer.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Экран «Методика»: честно объясняет, откуда берётся индекс риска.
/// Используется и как вкладка оболочки ([embedded] == true), и как
/// самостоятельный экран из результата проверки.
class MethodologyScreen extends StatelessWidget {
  const MethodologyScreen({super.key, this.embedded = false, this.onStartScan});

  final bool embedded;
  final VoidCallback? onStartScan;

  @override
  Widget build(BuildContext context) {
    final Widget content = SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: EdgeInsets.fromLTRB(20, embedded ? 14 : 4, 20, 32),
            children: <Widget>[
              if (embedded) ...<Widget>[
                const Text(
                  'Методика',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Как считается индекс риска состава',
                  style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
                ),
                const SizedBox(height: 16),
              ],
              const _FormulaCard(),
              const SizedBox(height: 18),
              const SectionHeader(
                title: 'Баллы за добавку',
                subtitle: 'Чем выше уровень риска, тем больше вклад в сумму S',
              ),
              SoftCard(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Column(
                  children: <Widget>[
                    for (int risk = 0; risk < 5; risk++)
                      _RiskPointsRow(
                        risk: risk,
                        points: HealthScorer.points[risk],
                        floor: HealthScorer.floors[risk],
                        last: risk == 4,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              SectionHeader(
                title: 'Как получается оценка',
                subtitle: 'Три шага, без скрытых коэффициентов',
              ),
              const _StepCard(
                number: '1',
                title: 'Суммируем баллы',
                description:
                    'Каждая найденная добавка даёт 0, 1, 3, 7 или 12 баллов '
                    'в зависимости от уровня риска. Сумма обозначается S.',
              ),
              const SizedBox(height: 10),
              const _StepCard(
                number: '2',
                title: 'Сжимаем сумму в шкалу 0–100',
                description:
                    'Формула 100 × (1 − e^(−S / 16)) сглаживает сумму: первые '
                    'баллы заметны сильнее, а очень длинный состав не уходит '
                    'в бесконечность.',
              ),
              const SizedBox(height: 10),
              const _StepCard(
                number: '3',
                title: 'Добавляем нижнюю границу',
                description:
                    'Даже одна добавка уровня 4 не должна выглядеть «чистым» '
                    'составом. Поэтому итог не может быть ниже границы, '
                    'заданной самой опасной добавкой.',
              ),
              const SizedBox(height: 18),
              const SectionHeader(
                title: 'Пороги рейтинга',
                subtitle: 'Одна и та же шкала во всём приложении',
              ),
              SoftCard(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                child: Column(
                  children: <Widget>[
                    _ThresholdRow(
                      range: '75–100',
                      label: 'Высокий риск',
                      risk: 4,
                    ),
                    _ThresholdRow(
                      range: '55–74',
                      label: 'Повышенный риск',
                      risk: 3,
                    ),
                    _ThresholdRow(
                      range: '35–54',
                      label: 'Умеренный риск',
                      risk: 2,
                    ),
                    _ThresholdRow(
                      range: '15–34',
                      label: 'Низкий риск',
                      risk: 1,
                    ),
                    _ThresholdRow(
                      range: '0–14',
                      label: 'Чистый состав',
                      risk: 0,
                      last: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              SectionHeader(
                title: 'Дополнительные флаги',
                subtitle: 'Они не меняют балл, но важны для решения',
              ),
              const SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Флаги показывают свойства, которые легко пропустить '
                      'в длинном составе. Цвет означает серьёзность:',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.45,
                        color: AppColors.inkSoft,
                      ),
                    ),
                    SizedBox(height: 12),
                    _FlagLine(
                      level: FlagLevel.danger,
                      title: 'Красные',
                      text: 'не разрешено в ЕС, нитриты, фенилаланин.',
                    ),
                    SizedBox(height: 8),
                    _FlagLine(
                      level: FlagLevel.warning,
                      title: 'Жёлтые',
                      text:
                          'Саутгемптонская шестёрка, сульфиты, фосфаты, '
                          'алюминий, признаки ультрапереработки.',
                    ),
                    SizedBox(height: 8),
                    _FlagLine(
                      level: FlagLevel.info,
                      title: 'Бирюзовые',
                      text: 'глутаматы, подсластители, полиолы, добавки вне базы.',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(
                          Icons.info_outline_rounded,
                          size: 17,
                          color: AppColors.inkSoft,
                        ),
                        SizedBox(width: 7),
                        Text(
                          'Границы методики',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 8),
                    _Bullet(
                      'Количество продукта в рационе и размер порции не '
                      'учитываются — оценивается только состав.',
                    ),
                    _Bullet(
                      'Индивидуальные особенности, аллергии и лекарства не '
                      'моделируются: это задача врача, а не приложения.',
                    ),
                    _Bullet(
                      'Добавка без кода в базе получает 0,5 балла и флаг '
                      '«нет данных»: мы не делаем вид, что знаем её свойства.',
                    ),
                    _Bullet(
                      'Повторяющиеся коды считаются один раз, чтобы дубликаты '
                      'в тексте не завышали оценку.',
                    ),
                    _Bullet(
                      'Состав по штрихкоду берётся из Open Food Facts: он '
                      'может быть неполным или устаревшим — сверяйтесь '
                      'с упаковкой.',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const SoftCard(
                color: AppColors.lime,
                border: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Источники',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: AppColors.brandDeep,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'EFSA Journal (переоценки добавок 2016–2024), Регламент '
                      '(ЕС) № 1333/2008 и список разрешённых добавок ЕС, '
                      'IARC Monographs, FDA, WHO, Open Food Facts (ODbL) — '
                      'для состава по штрихкоду. База приложения — '
                      'информационная выжимка, а не юридически точная копия '
                      'нормативных документов.',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: AppColors.brandDeep,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (onStartScan != null)
                FilledButton.icon(
                  onPressed: onStartScan,
                  icon: const Icon(Icons.document_scanner_outlined, size: 19),
                  label: const Text('Проверить состав'),
                )
              else if (!embedded)
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.check_rounded, size: 19),
                  label: const Text('Понятно'),
                ),
            ],
          ),
        ),
      ),
    );

    if (embedded) return content;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Методика оценки')),
      body: content,
    );
  }
}

class _FormulaCard extends StatelessWidget {
  const _FormulaCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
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
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'ИНДЕКС РИСКА',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              color: Color(0xFFB9D9C5),
            ),
          ),
          SizedBox(height: 10),
          Text(
            '100 × (1 − e^(−S/16))',
            style: TextStyle(
              fontSize: 26,
              height: 1.1,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
              color: Colors.white,
            ),
          ),
          SizedBox(height: 10),
          Text(
            'S — сумма баллов добавок. Итог округляется и не может быть ниже '
            'границы, которую задаёт самая рискованная добавка.',
            style: TextStyle(
              fontSize: 12,
              height: 1.5,
              color: Color(0xFFCFE7D6),
            ),
          ),
          SizedBox(height: 14),
          Row(
            children: <Widget>[
              _HeroPill(text: '0–100'),
              SizedBox(width: 8),
              _HeroPill(text: 'прозрачно'),
              SizedBox(width: 8),
              _HeroPill(text: 'без ИИ-магии'),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  const _HeroPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: Color(0xFFD7F5DF),
        ),
      ),
    );
  }
}

class _RiskPointsRow extends StatelessWidget {
  const _RiskPointsRow({
    required this.risk,
    required this.points,
    required this.floor,
    required this.last,
  });

  final int risk;
  final double points;
  final int floor;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: riskColor(risk),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 118,
            child: Text(
              kRiskLabels[risk],
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              '+${points.toInt()} ${_pointsWord(points.toInt())}',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: riskColor(risk),
              ),
            ),
          ),
          Text(
            'нижняя граница $floor',
            style: const TextStyle(fontSize: 10.5, color: AppColors.inkFaint),
          ),
        ],
      ),
    );
  }

  static String _pointsWord(int value) {
    final int mod10 = value % 10;
    final int mod100 = value % 100;
    if (mod10 == 1 && mod100 != 11) return 'балл';
    if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) {
      return 'балла';
    }
    return 'баллов';
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.number,
    required this.title,
    required this.description,
  });

  final String number;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.all(15),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.lime,
              shape: BoxShape.circle,
            ),
            child: Text(
              number,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.brand,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.45,
                    color: AppColors.inkSoft,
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

class _ThresholdRow extends StatelessWidget {
  const _ThresholdRow({
    required this.range,
    required this.label,
    required this.risk,
    this.last = false,
  });

  final String range;
  final String label;
  final int risk;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 66,
            child: Text(
              range,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.inkSoft,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: riskColor(risk),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: riskColor(risk),
              ),
            ),
          ),
          Text(
            '$risk',
            style: const TextStyle(fontSize: 11, color: AppColors.inkFaint),
          ),
        ],
      ),
    );
  }
}

class _FlagLine extends StatelessWidget {
  const _FlagLine({
    required this.level,
    required this.title,
    required this.text,
  });

  final FlagLevel level;
  final String title;
  final String text;

  Color get _color {
    switch (level) {
      case FlagLevel.danger:
        return AppColors.danger;
      case FlagLevel.warning:
        return AppColors.amber;
      case FlagLevel.info:
        return AppColors.teal;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          margin: const EdgeInsets.only(top: 5),
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: _color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: <InlineSpan>[
                TextSpan(
                  text: '$title — ',
                  style: TextStyle(fontWeight: FontWeight.w700, color: _color),
                ),
                TextSpan(text: text),
              ],
            ),
            style: const TextStyle(
              fontSize: 12,
              height: 1.45,
              color: AppColors.inkSoft,
            ),
          ),
        ),
      ],
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            margin: const EdgeInsets.only(top: 7),
            width: 5,
            height: 5,
            decoration: const BoxDecoration(
              color: AppColors.inkFaint,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12,
                height: 1.45,
                color: AppColors.inkSoft,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
