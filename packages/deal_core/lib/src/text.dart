/// Text helpers for Vietnamese promo copy.
library;

const _accents = {
  'a': 'àáạảãâầấậẩẫăằắặẳẵ',
  'e': 'èéẹẻẽêềếệểễ',
  'i': 'ìíịỉĩ',
  'o': 'òóọỏõôồốộổỗơờớợởỡ',
  'u': 'ùúụủũưừứựửữ',
  'y': 'ỳýỵỷỹ',
  'd': 'đ',
};

final Map<String, String> _accentMap = {
  for (final e in _accents.entries)
    for (final ch in e.value.split('')) ch: e.key,
};

/// Lowercases and strips Vietnamese diacritics: "Phúc Long" -> "phuc long".
String fold(String input) {
  final lower = input.toLowerCase();
  final buf = StringBuffer();
  for (final rune in lower.runes) {
    final ch = String.fromCharCode(rune);
    buf.write(_accentMap[ch] ?? ch);
  }
  return buf.toString();
}

/// Turns HTML into readable plain text (one block per line).
String htmlToText(String html) {
  var s = html
      .replaceAll(RegExp(r'<(script|style)[^>]*>[\s\S]*?</\1>', caseSensitive: false), ' ')
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</(p|div|li|h\d|tr)>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<li[^>]*>', caseSensitive: false), '\n- ')
      .replaceAll(RegExp(r'<[^>]+>'), ' ');
  s = decodeEntities(s);
  s = s.replaceAll(RegExp(r'[ \t ]+'), ' ');
  s = s.replaceAll(RegExp(r' *\n[ \n]*'), '\n');
  return s.trim();
}

/// Decodes the HTML entities that show up in Vietnamese promo pages.
String decodeEntities(String s) {
  const named = {
    'amp': '&',
    'lt': '<',
    'gt': '>',
    'quot': '"',
    'apos': "'",
    'nbsp': ' ',
    'ndash': '–',
    'mdash': '—',
    'hellip': '…',
    'ldquo': '“',
    'rdquo': '”',
    'lsquo': '‘',
    'rsquo': '’',
    // Accented letters some Vietnamese sites still write as entities
    // ("nhập m&atilde; …").
    'Aacute': 'Á',
    'Acirc': 'Â',
    'Agrave': 'À',
    'Atilde': 'Ã',
    'Auml': 'Ä',
    'Eacute': 'É',
    'Ecirc': 'Ê',
    'Egrave': 'È',
    'Euml': 'Ë',
    'Iacute': 'Í',
    'Icirc': 'Î',
    'Igrave': 'Ì',
    'Iuml': 'Ï',
    'Ntilde': 'Ñ',
    'Oacute': 'Ó',
    'Ocirc': 'Ô',
    'Ograve': 'Ò',
    'Otilde': 'Õ',
    'Ouml': 'Ö',
    'Uacute': 'Ú',
    'Ucirc': 'Û',
    'Ugrave': 'Ù',
    'Uuml': 'Ü',
    'Yacute': 'Ý',
    'aacute': 'á',
    'acirc': 'â',
    'agrave': 'à',
    'atilde': 'ã',
    'auml': 'ä',
    'eacute': 'é',
    'ecirc': 'ê',
    'egrave': 'è',
    'euml': 'ë',
    'iacute': 'í',
    'icirc': 'î',
    'igrave': 'ì',
    'iuml': 'ï',
    'ntilde': 'ñ',
    'oacute': 'ó',
    'ocirc': 'ô',
    'ograve': 'ò',
    'otilde': 'õ',
    'ouml': 'ö',
    'uacute': 'ú',
    'ucirc': 'û',
    'ugrave': 'ù',
    'uuml': 'ü',
    'yacute': 'ý',
    'yuml': 'ÿ',
  };
  return s.replaceAllMapped(RegExp(r'&(#x[0-9a-fA-F]+|#\d+|[a-zA-Z]+);'), (m) {
    final code = m[1]!;
    if (code.startsWith('#x') || code.startsWith('#X')) {
      return String.fromCharCode(int.parse(code.substring(2), radix: 16));
    }
    if (code.startsWith('#')) {
      return String.fromCharCode(int.parse(code.substring(1)));
    }
    return named[code] ?? m[0]!;
  });
}
