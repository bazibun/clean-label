import 'package:flutter/material.dart';

/// Демонстрационные этикетки: тот же разбор, что и для фото, но без OCR.
class DemoLabel {
  const DemoLabel({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.emoji,
    required this.background,
    required this.foreground,
    required this.text,
  });

  final String id;
  final String title;
  final String subtitle;
  final String emoji;
  final Color background;
  final Color foreground;
  final String text;
}

const List<DemoLabel> kDemoLabels = <DemoLabel>[
  DemoLabel(
    id: 'soda',
    title: 'Газировка «Цитрус»',
    subtitle: 'напиток, 0,5 л',
    emoji: '🥤',
    background: Color(0xFFFFE9A8),
    foreground: Color(0xFF6B4E00),
    text:
        'Состав: вода питьевая, сахар, регулятор кислотности '
        'Е338 (ортофосфорная кислота), краситель Е102, ароматизаторы, '
        'консервант Е211, подсластитель Е951, кофеин.',
  ),
  DemoLabel(
    id: 'bar',
    title: 'Батончик «Энергия»',
    subtitle: 'шоколадный, 45 г',
    emoji: '🍫',
    background: Color(0xFFE8D3C0),
    foreground: Color(0xFF4A2E1A),
    text:
        'Состав: сахар, глюкозный сироп, растительный жир (пальмовое масло), '
        'какао-порошок, сухое молоко, эмульгаторы (Е322, Е476), соль, '
        'ароматизатор, краситель Е150d, антиокислитель Е320.',
  ),
  DemoLabel(
    id: 'sausages',
    title: 'Сосиски «Домашние»',
    subtitle: 'охлаждённые, 400 г',
    emoji: '🌭',
    background: Color(0xFFF6C9C1),
    foreground: Color(0xFF5C1E14),
    text:
        'Состав: свинина, вода, соль, стабилизатор Е450, фиксатор окраски '
        'Е250, усилитель вкуса Е621, антиокислитель Е301, экстракт специй.',
  ),
  DemoLabel(
    id: 'yogurt',
    title: 'Йогурт «Клубника»',
    subtitle: '2,5 %, 300 г',
    emoji: '🍓',
    background: Color(0xFFF9D5DF),
    foreground: Color(0xFF6D1B36),
    text:
        'Состав: молоко нормализованное, сахар, клубника, загуститель Е1442, '
        'краситель Е162, ароматизатор, закваска.',
  ),
];
