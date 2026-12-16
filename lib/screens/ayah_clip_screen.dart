import 'package:material_ui/material_ui.dart';
import '../services/ayah_clip.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ayat_share.dart';
import '../widgets/ui.dart';

/// «مقطع من القرآن»: a surah and a range of its ayat, shared as text, as an image, or as a video recited by
/// a reciter of your choice. The mushaf does the same for ayat picked there («تحديد آيات»).
class AyahClipScreen extends StatefulWidget {
  final int surah, from, to;
  /// Put on the video's first slide, e.g. «صدقة جارية عن روح …» when opened from a dua page.
  final String dedication;
  const AyahClipScreen({super.key, this.surah = 1, this.from = 1, this.to = 7, this.dedication = ''});
  @override
  State<AyahClipScreen> createState() => _AyahClipScreenState();
}

class _AyahClipScreenState extends State<AyahClipScreen> {
  List<String>? names;
  late int surah = widget.surah, from = widget.from, to = widget.to;
  int count = 7;
  List<PickedAyah> ayat = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    names = await AyahTexts.surahNames();
    await _range();
  }

  Future<void> _range() async {
    count = await AyahTexts.ayahCount(surah);
    from = from.clamp(1, count);
    to = to.clamp(from, count);
    final list = await AyahTexts.range(surah, from, surah, to);
    if (mounted) setState(() => ayat = list);
  }

  Widget _number(String label, int value, int min, ValueChanged<int> on) => Expanded(
        child: DropdownButtonFormField<int>(
          initialValue: value,
          isExpanded: true,
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), isDense: true),
          items: [for (var n = min; n <= count; n++) DropdownMenuItem(value: n, child: Text(toAr(n)))],
          onChanged: (v) => v == null ? null : on(v),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final n = names;
    if (n == null || ayat.isEmpty) return const LoadingPage();
    return AppPage(title: 'مقطع من القرآن', children: [
      Text('اختر سورة وآيات منها، ثم شاركها نصًا أو صورة، أو اصنع منها فيديو بصوت القارئ الذي تختاره. ومن المصحف أيضًا: اضغط على آية ثم «تحديد آيات».', style: mutedStyle),
      DropdownButtonFormField<int>(
        initialValue: surah,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'السورة', border: OutlineInputBorder(), isDense: true),
        items: [for (var s = 1; s <= 114; s++) DropdownMenuItem(value: s, child: Text('${toAr(s)}. ${shortSurahName(n[s - 1])}', maxLines: 1))],
        onChanged: (v) {
          if (v == null) return;
          setState(() => (surah = v, from = 1, to = 1 << 20));
          _range();
        },
      ),
      Row(key: ValueKey('range-$surah'), children: [
        _number('من الآية', from, 1, (v) {
          setState(() => (from = v, to = to < v ? v : to));
          _range();
        }),
        const SizedBox(width: S.sm),
        _number('إلى الآية', to, from, (v) {
          setState(() => to = v);
          _range();
        }),
      ]),
      AyatSharePanel(key: ValueKey('$surah-${ayat.first.a}-${ayat.last.a}'), ayat: ayat, names: n, embedded: true, dedication: widget.dedication),
    ]);
  }
}
