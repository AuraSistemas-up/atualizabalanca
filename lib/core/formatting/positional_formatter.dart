import 'dart:convert';
import 'dart:typed_data';

/// Utilitários de formatação posicional e codificação ANSI (Windows-1252)
/// garantindo paridade byte-a-byte com o sistema Delphi legado.
class PositionalFormatter {
  PositionalFormatter._();

  static const String crlf = '\r\n';

  /// Formata inteiro com zeros à esquerda, equivalente a Format('%.Nd', [v]).
  static String padLeftZero(int value, int width) {
    final absStr = value < 0 ? '0' : value.toString();
    if (absStr.length >= width) {
      return absStr.substring(absStr.length - width);
    }
    return absStr.padLeft(width, '0');
  }

  /// Equivalente exato a AjustarTexto(ATexto, ATamanho) do Delphi:
  /// faz Trim, trunca em [width] se maior, ou preenche com espaços à direita.
  static String padRightSpace(String text, int width) {
    final trimmed = text.trim();
    if (trimmed.length > width) {
      return trimmed.substring(0, width);
    }
    return trimmed.padRight(width, ' ');
  }

  /// Converte lista de linhas para bytes Windows-1252 (ANSI) com CRLF e sem BOM,
  /// equivalente a TStringList.SaveToFile(..., TEncoding.ANSI) no Delphi.
  static Uint8List encodeLinesWindows1252(List<String> lines) {
    if (lines.isEmpty) {
      return Uint8List(0);
    }
    final content = '${lines.join(crlf)}$crlf';
    return encodeWindows1252(content);
  }

  /// Codifica uma string para bytes Windows-1252 (CP1252) sem BOM.
  static Uint8List encodeWindows1252(String text) {
    final bytes = <int>[];
    for (final codeUnit in text.runes) {
      if (codeUnit <= 0x7F || (codeUnit >= 0xA0 && codeUnit <= 0xFF)) {
        bytes.add(codeUnit);
      } else {
        final cp1252 = _unicodeToCp1252[codeUnit];
        bytes.add(cp1252 ?? 0x3F); // '?' fallback
      }
    }
    return Uint8List.fromList(bytes);
  }

  /// Decodifica bytes Windows-1252 para String Dart.
  static String decodeWindows1252(List<int> bytes) {
    return latin1.decode(bytes, allowInvalid: true);
  }

  /// Remove acentuação e caracteres especiais mantendo ASCII imprimível.
  static String sanitizeAscii(String text) {
    const withAccents = 'ÀÁÂÃÄÅàáâãäåÒÓÔÕÖØòóôõöøÈÉÊËèéêëÇçÌÍÎÏìíîïÙÚÛÜùúûüÿÑñ';
    const withoutAccents = 'AAAAAAaaaaaaOOOOOOooooooEEEEeeeeCcIIIIiiiiUUUUuuuuyNn';
    final buffer = StringBuffer();
    for (var i = 0; i < text.length; i++) {
      final ch = text[i];
      final idx = withAccents.indexOf(ch);
      if (idx != -1) {
        buffer.write(withoutAccents[idx]);
      } else {
        buffer.write(ch);
      }
    }
    return buffer.toString();
  }

  static const Map<int, int> _unicodeToCp1252 = {
    0x20AC: 0x80, // €
    0x201A: 0x82, // ‚
    0x0192: 0x83, // ƒ
    0x201E: 0x84, // „
    0x2026: 0x85, // …
    0x2020: 0x86, // †
    0x2021: 0x87, // ‡
    0x02C6: 0x88, // ˆ
    0x2030: 0x89, // ‰
    0x0160: 0x8A, // Š
    0x2039: 0x8B, // ‹
    0x0152: 0x8C, // Œ
    0x017D: 0x8E, // Ž
    0x2018: 0x91, // ‘
    0x2019: 0x92, // ’
    0x201C: 0x93, // “
    0x201D: 0x94, // ”
    0x2022: 0x95, // •
    0x2013: 0x96, // –
    0x2014: 0x97, // —
    0x02DC: 0x98, // ˜
    0x2122: 0x99, // ™
    0x0161: 0x9A, // š
    0x203A: 0x9B, // ›
    0x0153: 0x9C, // œ
    0x017E: 0x9E, // ž
    0x0178: 0x9F, // Ÿ
  };
}
