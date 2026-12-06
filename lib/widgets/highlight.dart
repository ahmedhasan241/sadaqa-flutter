import 'package:material_ui/material_ui.dart';
import '../theme.dart';
import '../util/search_match.dart';

/// [text] with every place [words] occur marked in gold (ignoring tashkeel), for search results
/// and the reader. Only the background changes, so Arabic letters stay joined across the marks.
TextSpan highlighted(String text, List<String> words, TextStyle style) {
  final ranges = words.isEmpty ? const <(int, int)>[] : matchRanges(text, words);
  if (ranges.isEmpty) return TextSpan(text: text, style: style);
  final mark = TextStyle(backgroundColor: C.gold.withValues(alpha: 0.32));
  final parts = <TextSpan>[];
  var at = 0;
  for (final (s, e) in ranges) {
    if (s > at) parts.add(TextSpan(text: text.substring(at, s)));
    parts.add(TextSpan(text: text.substring(s, e), style: mark));
    at = e;
  }
  if (at < text.length) parts.add(TextSpan(text: text.substring(at)));
  return TextSpan(style: style, children: parts);
}
