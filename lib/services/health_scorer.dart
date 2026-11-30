import 'dart:math' as math;

import '../models/additive.dart';
import '../models/scan.dart';

/// Прозрачная эвристика «вредности» состава.
///
/// Каждая добавка даёт баллы: 0 / 1 / 3 / 7 / 12 для уровней 0–4.
/// Сумма баллов превращается в индекс 0–100 с насыщением, а уровень самой
/// опасной добавки задаёт нижнюю границу: один диоксид титана не должен
/// выглядеть «чистым» составом.
class HealthScorer {
  const HealthScorer();

  static const List<double> points = <double>[0, 1, 3, 7, 12];
  static const List<int> floors = <int>[0, 8, 22, 45, 65];

  HealthReport score(List<DetectedAdditive> detected) {
    final List<Additive> additives = detected
        .map((DetectedAdditive d) => d.additive)
        .toList(growable: false);

    double raw = 0;
    int maxRisk = 0;
    int unknown = 0;
    final Map<int, int> byRisk = <int, int>{0: 0, 1: 0, 2: 0, 3: 0, 4: 0};
    final Map<String, int> byGroup = <String, int>{};

    for (final Additive a in additives) {
      if (!a.isKnown || a.risk < 0) {
        unknown++;
        raw += 0.5;
        continue;
      }
      raw += points[a.risk];
      maxRisk = math.max(maxRisk, a.risk);
      byRisk[a.risk] = (byRisk[a.risk] ?? 0) + 1;
      byGroup[a.groupLabel] = (byGroup[a.groupLabel] ?? 0) + 1;
    }

    int score = (100 * (1 - math.exp(-raw / 16))).round();
    score = math.max(score, floors[maxRisk]);
    score = score.clamp(0, 100);

    final List<HealthFlag> flags = _flags(additives, unknown);
    final bool ultraProcessed = _looksUltraProcessed(additives);

    final List<Additive> sorted = List<Additive>.of(additives)
      ..sort((Additive a, Additive b) {
        final int byRisk = b.risk.compareTo(a.risk);
        if (byRisk != 0) return byRisk;
        return a.code.compareTo(b.code);
      });

    final Map<String, int> sortedGroups = Map<String, int>.fromEntries(
      byGroup.entries.toList()..sort(
        (MapEntry<String, int> a, MapEntry<String, int> b) =>
            b.value.compareTo(a.value),
      ),
    );

    return HealthReport(
      score: score,
      rawPoints: raw,
      maxRisk: maxRisk,
      byRisk: byRisk,
      byGroup: sortedGroups,
      flags: flags,
      ultraProcessed: ultraProcessed,
      unknownCount: unknown,
      additives: sorted,
    );
  }

  bool _looksUltraProcessed(List<Additive> additives) {
    const Set<String> markers = <String>{
      'color',
      'flavor',
      'sweetener',
      'emulsifier',
      'stabilizer',
      'flour',
    };
    final int count = additives
        .where((Additive a) => markers.contains(a.group) && a.risk >= 1)
        .length;
    return count >= 4;
  }

  List<HealthFlag> _flags(List<Additive> additives, int unknown) {
    final List<HealthFlag> flags = <HealthFlag>[];

    List<Additive> withTag(String tag) => additives
        .where((Additive a) => a.tags.contains(tag))
        .toList(growable: false);

    String codes(List<Additive> items) =>
        items.map((Additive a) => a.code).join(', ');

    final List<Additive> banned = additives
        .where((Additive a) => a.bannedInEu)
        .toList(growable: false);
    if (banned.isNotEmpty) {
      flags.add(
        HealthFlag(
          id: 'eu_banned',
          title: 'Не разрешено в ЕС',
          description:
              'Эти добавки запрещены или не одобрены для пищевого применения '
              'в Европейском союзе: ${codes(banned)}.',
          level: FlagLevel.danger,
          codes: banned.map((Additive a) => a.code).toList(growable: false),
        ),
      );
    }

    final List<Additive> southampton = withTag('southampton');
    if (southampton.isNotEmpty) {
      flags.add(
        HealthFlag(
          id: 'southampton',
          title: 'Саутгемптонская шестёрка',
          description:
              'Красители, которые в исследованиях были связаны с гиперактивностью '
              'и дефицитом внимания у детей: ${codes(southampton)}.',
          level: FlagLevel.warning,
          codes: southampton
              .map((Additive a) => a.code)
              .toList(growable: false),
        ),
      );
    }

    final List<Additive> nitrites = withTag('nitrite');
    if (nitrites.isNotEmpty) {
      flags.add(
        HealthFlag(
          id: 'nitrite',
          title: 'Нитриты и нитраты',
          description:
              'Могут превращаться в нитрозамины; ВОЗ относит переработанное мясо '
              'к канцерогенам группы 1. Детям такие продукты не рекомендуются.',
          level: FlagLevel.danger,
          codes: nitrites.map((Additive a) => a.code).toList(growable: false),
        ),
      );
    }

    final List<Additive> glutamates = withTag('glutamate');
    if (glutamates.isNotEmpty) {
      flags.add(
        HealthFlag(
          id: 'glutamate',
          title: 'Усилители вкуса',
          description:
              'Глутаматы и рибонуклеотиды усиливают аппетит и могут вызывать '
              'головную боль у чувствительных людей.',
          level: FlagLevel.info,
          codes: glutamates.map((Additive a) => a.code).toList(growable: false),
        ),
      );
    }

    final List<Additive> sweeteners = additives
        .where((Additive a) => a.isSweetener)
        .toList(growable: false);
    if (sweeteners.isNotEmpty) {
      flags.add(
        HealthFlag(
          id: 'sweetener',
          title: 'Подсластители',
          description:
              'Интенсивные сладкие вещества. У некоторых есть ограничения '
              'по здоровью (например, фенилкетонурия для аспартама).',
          level: FlagLevel.info,
          codes: sweeteners.map((Additive a) => a.code).toList(growable: false),
        ),
      );
    }

    final List<Additive> sulphites = withTag('sulphite');
    if (sulphites.isNotEmpty) {
      flags.add(
        HealthFlag(
          id: 'sulphite',
          title: 'Сульфиты',
          description:
              'Могут провоцировать бронхоспазм у астматиков. Обязательно '
              'указываются в составе как аллергены.',
          level: FlagLevel.warning,
          codes: sulphites.map((Additive a) => a.code).toList(growable: false),
        ),
      );
    }

    final List<Additive> phosphates = withTag('phosphate');
    if (phosphates.length >= 2) {
      flags.add(
        HealthFlag(
          id: 'phosphate',
          title: 'Много фосфатов',
          description:
              'Суммарная фосфорная нагрузка рациона важна для костей и почек. '
              'Фосфаты обнаружены в ${phosphates.length} добавках.',
          level: FlagLevel.warning,
          codes: phosphates.map((Additive a) => a.code).toList(growable: false),
        ),
      );
    }

    final List<Additive> aluminium = withTag('aluminium');
    if (aluminium.isNotEmpty) {
      flags.add(
        HealthFlag(
          id: 'aluminium',
          title: 'Соединения алюминия',
          description:
              'Алюминий накапливается в организме; EFSA ограничила недельное '
              'потребление. Детям и беременным лучше избегать.',
          level: FlagLevel.warning,
          codes: aluminium.map((Additive a) => a.code).toList(growable: false),
        ),
      );
    }

    final List<Additive> laxative = withTag('laxative');
    if (laxative.isNotEmpty) {
      flags.add(
        HealthFlag(
          id: 'laxative',
          title: 'Слабительный эффект',
          description:
              'Многоатомные спирты (полиолы) при дозе выше 15–20 г могут давать '
              'вздутие и послабляющий эффект.',
          level: FlagLevel.info,
          codes: laxative.map((Additive a) => a.code).toList(growable: false),
        ),
      );
    }

    final List<Additive> pkU = withTag('phenylketonuria');
    if (pkU.isNotEmpty) {
      flags.add(
        HealthFlag(
          id: 'phenylketonuria',
          title: 'Фенилаланин',
          description:
              'Аспартам содержит фенилаланин: продукт противопоказан людям '
              'с фенилкетонурией.',
          level: FlagLevel.danger,
          codes: pkU.map((Additive a) => a.code).toList(growable: false),
        ),
      );
    }

    if (_looksUltraProcessed(additives)) {
      flags.add(
        const HealthFlag(
          id: 'ultra',
          title: 'Признаки ультрапереработки',
          description:
              'Сочетание красителей, усилителей вкуса, эмульгаторов и '
              'подсластителей характерно для ультра-обработанных продуктов '
              '(NOVA 4) — их стоит есть реже.',
          level: FlagLevel.warning,
        ),
      );
    }

    if (unknown > 0) {
      flags.add(
        HealthFlag(
          id: 'unknown',
          title: 'Есть добавки вне базы',
          description:
              'Коды, которых нет в нашей базе ($unknown). Возможно, опечатка '
              'распознавания — проверьте состав на упаковке.',
          level: FlagLevel.info,
        ),
      );
    }

    const Map<FlagLevel, int> order = <FlagLevel, int>{
      FlagLevel.danger: 0,
      FlagLevel.warning: 1,
      FlagLevel.info: 2,
    };
    flags.sort(
      (HealthFlag a, HealthFlag b) =>
          order[a.level]!.compareTo(order[b.level]!),
    );
    return flags;
  }
}
