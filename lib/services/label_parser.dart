import '../data/additive_repository.dart';
import '../models/additive.dart';
import '../models/scan.dart';

/// Разбирает распознанный текст состава: находит коды Е и названия добавок.
class LabelParser {
  LabelParser(this.repository);

  final AdditiveRepository repository;

  static final RegExp _codePattern = RegExp(
    r'(?<![0-9a-zA-Zа-яА-ЯёЁ])[EeЕе]\s?[-–—−]?\s?'
    // В числовой части допускаем символы, которые OCR путает с цифрами.
    // Хотя бы одна настоящая цифра обязательна, чтобы не ловить слова.
    r'((?=[0-9OoIl|SBZG]*[0-9])[0-9OoIl|SBZG]{3,4})([a-zA-Z])?'
    r'(?![0-9a-zA-Zа-яА-ЯёЁ])'
    r'(?:\s?\(\s*([ivxIVX]{1,4})\s*\))?',
  );

  static final RegExp _tokenPattern = RegExp(r'[0-9a-zA-Zа-яА-ЯёЁ]+');

  static const Map<String, String> _digitFixes = <String, String>{
    'O': '0',
    'o': '0',
    'I': '1',
    'l': '1',
    '|': '1',
    'S': '5',
    'B': '8',
    'Z': '2',
    'G': '6',
  };

  ParsedLabel parse(String source) {
    final String text = source;
    final Map<String, DetectedAdditive> found = <String, DetectedAdditive>{};
    final List<CodeSpan> spans = <CodeSpan>[];

    for (final RegExpMatch match in _codePattern.allMatches(text)) {
      final String digits = match.group(1)!;
      String? letter = match.group(2)?.toLowerCase();
      if (letter != null && !RegExp(r'^[a-g]$').hasMatch(letter)) {
        letter = null;
      }

      Additive? additive;
      MatchSource source = MatchSource.code;
      String code = 'E$digits${letter ?? ''}';

      additive = repository.byCode(code);
      if (additive == null && letter != null) {
        // иногда буква теряется при OCR: E150 вместо E150d
        additive = repository.byCode('E$digits');
        if (additive != null) code = additive.code;
      }
      if (additive == null) {
        final String repaired = _repairDigits(digits);
        if (repaired != digits) {
          additive = repository.byCode('E$repaired${letter ?? ''}');
          if (additive == null && letter != null) {
            additive = repository.byCode('E$repaired');
          }
          if (additive != null) {
            code = additive.code;
            source = MatchSource.codeRepaired;
          }
        }
      }
      if (additive == null) {
        final String fallbackCode = 'E${_repairDigits(digits)}${letter ?? ''}';
        additive = Additive.unknown(fallbackCode);
        code = fallbackCode;
        source = MatchSource.codeRepaired;
      }

      spans.add(
        CodeSpan(
          start: match.start,
          end: match.end,
          code: code,
          risk: additive.risk,
        ),
      );

      found.putIfAbsent(
        additive.code,
        () => DetectedAdditive(
          additive: additive!,
          code: additive.code,
          source: source,
          start: match.start,
          end: match.end,
        ),
      );
    }

    // Поиск по названиям: «глутамат натрия», «тартразин», «аспартам» и т.д.
    final List<_Token> tokens = <_Token>[];
    for (final RegExpMatch m in _tokenPattern.allMatches(text)) {
      tokens.add(
        _Token(
          value: m.group(0)!.toLowerCase().replaceAll('ё', 'е'),
          start: m.start,
          end: m.end,
        ),
      );
    }

    for (int i = 0; i < tokens.length; i++) {
      final int maxLen = (tokens.length - i).clamp(1, 6);
      for (int n = maxLen; n >= 1; n--) {
        final List<_Token> slice = tokens.sublist(i, i + n);
        final String key = slice.map((_Token t) => t.value).join(' ');
        final Additive? additive = repository.aliasIndex[key];
        if (additive == null) continue;
        final int start = slice.first.start;
        final int end = slice.last.end;
        final bool overlaps = spans.any(
          (CodeSpan s) => start < s.end && end > s.start,
        );
        if (!overlaps) {
          found.putIfAbsent(
            additive.code,
            () => DetectedAdditive(
              additive: additive,
              code: additive.code,
              source: MatchSource.alias,
              start: start,
              end: end,
            ),
          );
          i += n - 1;
        }
        break;
      }
    }

    final List<DetectedAdditive> detected = found.values.toList()
      ..sort((DetectedAdditive a, DetectedAdditive b) {
        final int byRisk = b.additive.risk.compareTo(a.additive.risk);
        if (byRisk != 0) return byRisk;
        return _codeNumber(a.code).compareTo(_codeNumber(b.code));
      });

    return ParsedLabel(text: text, detected: detected, codeSpans: spans);
  }

  static String _repairDigits(String digits) {
    final StringBuffer buffer = StringBuffer();
    for (final String char in digits.split('')) {
      buffer.write(_digitFixes[char] ?? char);
    }
    return buffer.toString();
  }

  static int _codeNumber(String code) {
    final String digits = code.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(digits) ?? 0;
  }
}

class _Token {
  const _Token({required this.value, required this.start, required this.end});

  final String value;
  final int start;
  final int end;
}
