// v1.62.6: a name added to «أحبابي» is written in full: three parts at least (the name, the father's, the
// grandfather's). «عبد…», «أبو…», «أم…» and «آل…» make one part with the word after them, and «…الدين» or
// «…الله» one part with the word before; «بن» and «بنت» are not parts, nor titles or relation words before
// the name («المرحوم»، «الحاج»، «أبي»…); a dua after it («رحمه الله») ends it. The same rule is on the
// server (server/app.js nameParts) and the site (src/names.ts).

const _link = {'بن', 'ابن', 'بنت', 'bin', 'ibn', 'bint'};
const _lead = {
  'المرحوم', 'المرحومه', 'المغفور', 'المغفوره', 'له', 'لها', 'الحاج', 'الحاجه', 'حاج', 'حاجه', 'الشيخ', 'الشيخه', 'شيخ', //
  'الدكتور', 'الدكتوره', 'دكتور', 'دكتوره', 'الاستاذ', 'الاستاذه', 'استاذ', 'استاذه', 'المهندس', 'المهندسه', 'مهندس', 'مهندسه', //
  'الشهيد', 'الشهيده', 'الفقيد', 'الفقيده', 'ابي', 'امي', 'جدي', 'جدتي', 'اخي', 'اختي', 'ابني', 'ابنتي', 'زوجي', 'زوجتي', //
  'عمي', 'عمتي', 'خالي', 'خالتي', 'صديقي', 'صديقتي', 'والدي', 'والدتي', 'dr', 'mr', 'mrs', 'ms', 'haj', 'hajj', 'sheikh',
};
const _joinNext = {'عبد', 'ابو', 'ام', 'ال', 'abd', 'abdel', 'abdul', 'abdal', 'abu', 'abou', 'el', 'al'};
const _joinPrev = {'الدين', 'الله', 'الاسلام', 'الحق', 'الرب', 'الرحمن', 'allah', 'ullah', 'eldin', 'eddin', 'uddin', 'aldin'};
const _dua = {'رحمه', 'رحمها', 'يرحمه', 'يرحمها', 'رحمهما', 'رحمهم'};

String _word(String w) => w
    .replaceAll(RegExp('[ً-ْٰـ]'), '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي')
    .toLowerCase();

/// How many parts a name has (see above): «محمد أحمد علي» 3, «محمد عبد الله» 2.
int nameParts(String name) {
  final words = name.replaceAll(RegExp(r'''[.,،؛;:_/\\()«»"'\-]'''), ' ').split(RegExp(r'\s+')).map(_word).where((w) => w.isNotEmpty).toList();
  var parts = 0;
  for (var i = 0; i < words.length; i++) {
    final w = words[i];
    if (_dua.contains(w)) break;
    if (w.length < 2 || _link.contains(w) || (parts == 0 && _lead.contains(w))) continue;
    if (parts > 0 && _joinPrev.contains(w)) continue;
    if (_joinNext.contains(w) && i + 1 < words.length) i++;
    parts++;
  }
  return parts;
}

bool isFullName(String name) => nameParts(name) >= 3;

/// Said when a name is not in full.
const nameNotFull = 'اكتب الاسم ثلاثيًا: الاسم واسم الأب واسم الجد، مثل: محمد أحمد علي';
