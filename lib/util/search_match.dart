import 'ar.dart';

/// Arabic-insensitive matching shared by the app's searches.
///
/// Both sides go through [plain] (no tashkeel, one alef, ه for ة, ي for ى). The query is cut into
/// words; one-letter words are ignored and «ال» is dropped from longer words, so «الميت» also finds
/// «ميت» and «للميت». An entry matches when it holds every word, in any order.
final _gaps = RegExp(r'[\s،,.؟?!«»"()\[\]﴿﴾:؛-]+');

List<String> searchWords(String query) => plain(query)
    .toLowerCase()
    .split(_gaps)
    .where((w) => w.length > 1)
    .map((w) => w.startsWith('ال') && w.length > 4 ? w.substring(2) : w)
    .toList();

/// The normalised form an entry is searched in (also used for the whole-phrase check).
String searchKey(String s) => plain(s).toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// Letters in the query (spaces and punctuation aside) — online searches wait for three.
int queryLetters(String query) => plain(query).replaceAll(RegExp(r'[\s\p{P}]', unicode: true), '').length;

bool matchesAll(String key, List<String> words) => words.isNotEmpty && words.every(key.contains);

/// Entries holding every word, best first: the title holding the whole [phrase] (the query as typed,
/// normalised), then the title holding every word, then the rest — each band in its original order.
/// [total] counts all the matches (after [dedupe]), [items] keeps at most [limit] of them.
({int total, List<T> items}) findIn<T>(
  Iterable<T> all,
  List<String> words, {
  required String Function(T) key,
  String Function(T)? title,
  String? Function(T)? dedupe,
  String? phrase,
  int limit = 200,
}) {
  if (words.isEmpty) return (total: 0, items: <T>[]);
  final whole = (phrase == null || phrase.trim().isEmpty) ? words.join(' ') : phrase.trim();
  final bands = [<T>[], <T>[], <T>[]];
  final seen = <String>{};
  var total = 0;
  for (final x in all) {
    if (!words.every(key(x).contains)) continue;
    final d = dedupe?.call(x);
    if (d != null && !seen.add(d)) continue;
    total++;
    final t = title?.call(x);
    final band = t == null ? 2 : (t.contains(whole) ? 0 : (words.every(t.contains) ? 1 : 2));
    if (bands[band].length < limit) bands[band].add(x);
  }
  return (total: total, items: [...bands[0], ...bands[1], ...bands[2]].take(limit).toList());
}

/// A short excerpt of [text] around the first place one of [words] occurs (matched like the search,
/// ignoring tashkeel), with «…» where it was cut. Falls back to the start of the text.
String snippetOf(String text, List<String> words, {int before = 45, int length = 150}) {
  final (flat, from) = _flatten(text);
  var at = -1;
  for (final w in words) {
    final i = flat.indexOf(w);
    if (i >= 0 && (at < 0 || i < at)) at = i;
  }
  final clean = text.replaceAll(RegExp(r'\s+'), ' ');
  if (at < 0 || from.isEmpty) return clean.length <= length ? clean : '${clean.substring(0, length).trimRight()}…';
  var start = (from[at] - before).clamp(0, text.length);
  // Start on a word boundary.
  if (start > 0) {
    final sp = text.indexOf(' ', start);
    if (sp >= 0 && sp < from[at]) start = sp + 1;
  }
  var end = (start + length).clamp(0, text.length);
  if (end < text.length) {
    final sp = text.lastIndexOf(' ', end);
    if (sp > from[at]) end = sp;
  }
  final body = text.substring(start, end).replaceAll(RegExp(r'\s+'), ' ').trim();
  return '${start > 0 ? '…' : ''}$body${end < text.length ? '…' : ''}';
}

/// Plain form of [text] (same rules as [plain], lower case), and where each plain letter came from.
(String, List<int>) _flatten(String text) {
  final out = <int>[];
  final from = <int>[];
  for (var i = 0; i < text.length; i++) {
    var c = text.codeUnitAt(i);
    if (_isMark(c)) continue;
    if (c == 0x0623 || c == 0x0625 || c == 0x0622 || c == 0x0671) c = 0x0627;
    if (c == 0x0629) c = 0x0647;
    if (c == 0x0649) c = 0x064A;
    if (c >= 0x41 && c <= 0x5A) c += 32;
    out.add(c);
    from.add(i);
  }
  return (String.fromCharCodes(out), from);
}

bool _isMark(int c) => (c >= 0x064B && c <= 0x0652) || c == 0x0670 || c == 0x0640 || (c >= 0x06D6 && c <= 0x06ED);

/// Where each of [words] (plain, see [highlightWords]) occurs in [text], as sorted, non-overlapping
/// [start, end) ranges of the original text, the vowel marks on the matched letters included.
List<(int, int)> matchRanges(String text, List<String> words) {
  final (flat, from) = _flatten(text);
  final hits = <(int, int)>[];
  for (final w in words) {
    if (w.isEmpty) continue;
    for (var i = flat.indexOf(w); i >= 0; i = flat.indexOf(w, i + w.length)) {
      var end = from[i + w.length - 1] + 1;
      while (end < text.length && _isMark(text.codeUnitAt(end))) {
        end++;
      }
      hits.add((from[i], end));
    }
  }
  hits.sort((a, b) => a.$1.compareTo(b.$1));
  final out = <(int, int)>[];
  for (final h in hits) {
    if (out.isNotEmpty && h.$1 <= out.last.$2) {
      if (h.$2 > out.last.$2) out[out.length - 1] = (out.last.$1, h.$2);
    } else {
      out.add(h);
    }
  }
  return out;
}

/// The words of a typed query as the server matches them inside a book (plain, all kept).
List<String> highlightWords(String query) => plain(query).toLowerCase().split(_gaps).where((w) => w.isNotEmpty).toList();
