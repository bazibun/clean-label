import 'package:flutter/material.dart';

import '../models/additive.dart';
import '../theme.dart';
import '../widgets/common.dart';

class AdditiveDetailScreen extends StatelessWidget {
  const AdditiveDetailScreen({super.key, required this.additive});

  final Additive additive;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(additive.code, style: const TextStyle(letterSpacing: 0.3)),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
            children: <Widget>[
              _Header(additive: additive),
              const SizedBox(height: 16),
              if (additive.bannedInEu) ...<Widget>[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.danger.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.danger.withValues(alpha: 0.2),
                    ),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(Icons.block, color: AppColors.danger, size: 20),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Эта добавка запрещена или не одобрена для '
                          'пищевого применения в Европейском союзе.',
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.4,
                            color: AppColors.danger,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],
              _Block(
                title: 'Что это',
                child: Text(
                  additive.summary,
                  style: const TextStyle(fontSize: 13.5, height: 1.55),
                ),
              ),
              if (additive.effects.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                _Block(
                  title: 'Возможные эффекты',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: additive.effects
                        .map(
                          (String effect) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Container(
                                  margin: const EdgeInsets.only(top: 6),
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: additive.color,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Text(
                                    effect,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      height: 1.45,
                                      color: AppColors.inkSoft,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                        .toList(growable: false),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              _Block(
                title: 'Допустимое суточное потребление',
                trailing: const Text(
                  'ДСП',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.inkFaint,
                  ),
                ),
                child: Text(
                  additive.adi.isEmpty
                      ? 'Не установлено или не ограничено.'
                      : additive.adi,
                  style: const TextStyle(fontSize: 13, height: 1.5),
                ),
              ),
              const SizedBox(height: 12),
              _Block(
                title: 'Статус',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      additive.status,
                      style: const TextStyle(fontSize: 13, height: 1.5),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        _Tag(text: additive.groupLabel),
                        _Tag(text: additive.originLabel),
                        if (additive.isSouthampton)
                          const _Tag(
                            text: 'Саутгемптонская шестёрка',
                            warn: true,
                          ),
                        if (additive.isAllergen)
                          const _Tag(text: 'Возможный аллерген', warn: true),
                      ],
                    ),
                  ],
                ),
              ),
              if (additive.aliases.any(
                (String a) => a.toUpperCase() != additive.code.toUpperCase(),
              )) ...<Widget>[
                const SizedBox(height: 12),
                _Block(
                  title: 'Другие названия',
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: additive.aliases
                        .where(
                          (String a) =>
                              !RegExp(r'^[еe]?\s?\d{3,4}[a-z]?$')
                                  .hasMatch(a.trim()),
                        )
                        .map((String a) => _Tag(text: a))
                        .toList(growable: false),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              const Text(
                'Источники: EFSA Journal (переоценки 2016–2024), Регламент (ЕС) '
                '№ 1333/2008, IARC Monographs, FDA, WHO. Оценка риска в '
                'приложении — агрегированная и информационная, не медицинская '
                'рекомендация.',
                style: TextStyle(
                  fontSize: 10.8,
                  height: 1.45,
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

class _Header extends StatelessWidget {
  const _Header({required this.additive});

  final Additive additive;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: additive.softColor,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: additive.color.withValues(alpha: 0.18)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 72,
            height: 72,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              additive.code,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: additive.color,
                letterSpacing: -0.4,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  additive.name,
                  style: const TextStyle(
                    fontSize: 20,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
                if (additive.nameEn.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    additive.nameEn,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.inkSoft,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                RiskBadge(risk: additive.risk),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  letterSpacing: -0.1,
                ),
              ),
              const Spacer(),
              ?trailing,
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, this.warn = false});

  final String text;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: warn ? const Color(0xFFFFF1E0) : Colors.white,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(
          color: warn ? const Color(0xFFF3C48B) : AppColors.line,
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          color: warn ? const Color(0xFF9A5B00) : AppColors.inkSoft,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
