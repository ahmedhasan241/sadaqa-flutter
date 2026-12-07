import '../services/quran_tools.dart' show normalizeAr;

/// Word-by-word matching for «التسميع بالكتابة»: the ayah's words (plain spelling, pause marks
/// dropped) compared with what the person typed, ignoring tashkeel and alef/ya/ta-marbuta/hamza seats.

final _letter = RegExp('[ء-ي]');
final _notLetter = RegExp('[^ء-ي ]');

/// The plain ayah's words, normalised; [dropBasmala] removes the basmala the search text carries
/// on the first ayah of a surah.
List<String> reciteWords(String plainAyah, {bool dropBasmala = false}) {
  var w = normalizeAr(plainAyah).split(' ').where((x) => _letter.hasMatch(x)).toList();
  if (dropBasmala && w.length > 4 && w.take(4).join(' ') == 'بسم الله الرحمن الرحيم') w = w.sublist(4);
  return w;
}

String _clean(String w) => normalizeAr(w).replaceAll(_notLetter, '');

/// How many of [target]'s words the typed text has, in order, from the start. A word still being
/// typed counts only once it is complete (a space after it, or it is the last word of the ayah).
int matchedWords(List<String> target, String typed) {
  final t = typed.replaceAll(RegExp(r'\s+'), ' ');
  final words = t.trim().isEmpty ? <String>[] : t.trim().split(' ').map(_clean).where((x) => x.isNotEmpty).toList();
  final open = !t.endsWith(' ');
  var k = 0;
  while (k < words.length && k < target.length && words[k] == target[k]) {
    // The last word typed without a following space may still be growing — unless it ends the ayah.
    if (k == words.length - 1 && open && k != target.length - 1) break;
    k++;
  }
  return k;
}

/// Whether the typed text so far is still on the right track (every complete word right and the one
/// being typed a beginning of the next word) — used to colour the field.
bool onTrack(List<String> target, String typed) {
  final t = typed.replaceAll(RegExp(r'\s+'), ' ').trimLeft();
  if (t.isEmpty) return true;
  final words = t.split(' ');
  for (var i = 0; i < words.length; i++) {
    final w = _clean(words[i]);
    if (w.isEmpty) continue;
    if (i >= target.length) return false;
    final last = i == words.length - 1 && !t.endsWith(' ');
    if (last ? !target[i].startsWith(w) : target[i] != w) return false;
  }
  return true;
}
