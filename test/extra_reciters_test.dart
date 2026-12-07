import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/services/reciters.dart';

/// The reciters the app carries itself (assets/data/extra_reciters.json).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundled reciters are well formed and include Mohamed Ahmed Hassan', () async {
    final all = await extraReciters();
    expect(all.length, greaterThanOrEqualTo(40));
    expect(all.map((r) => r.id).toSet().length, all.length, reason: 'unique ids');
    final ids = <int>{};
    for (final r in all) {
      expect(r.name.trim(), isNotEmpty);
      expect(sourceName(r.source), isNotNull, reason: '${r.name}: its source is credited');
      for (final m in r.moshaf) {
        expect(ids.add(m.id), isTrue, reason: 'moshaf ids are unique (the reciter screen keys on them)');
        final s = m.surahs;
        expect(s, isNotEmpty);
        expect(s.toSet().length, s.length);
        expect(s.every((n) => n >= 1 && n <= 114), isTrue);
        for (final n in s) {
          final u = m.url(n);
          expect(u.startsWith('https://') && u.endsWith('.mp3'), isTrue, reason: '${r.name} $n: $u');
        }
        if (m.partial || m.files != null) expect(m.complete, isFalse, reason: 'only a whole Quran in order can be the mushaf reciter');
      }
    }
    final mah = all.firstWhere((r) => r.name == 'محمد أحمد حسن');
    final hafs = mah.moshaf.first;
    expect(hafs.surahs, containsAll([1, 2, 36, 55, 56, 67]));
    expect(hafs.url(2), contains('archive.org'), reason: 'his files have their own names: the files map is used');
    expect(hafs.url(1), endsWith('/001.mp3'));
    expect(all.where((r) => r.moshaf.any((m) => m.complete)).length, greaterThanOrEqualTo(15));
  });
}
