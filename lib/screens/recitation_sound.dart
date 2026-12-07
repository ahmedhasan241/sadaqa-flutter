import 'dart:async';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import '../services/reciters.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'prophets.dart' show surahName;

/// «تلاوة من القرآن» as the sound of an alarm or an alert: a reciter and a surah, downloaded once into
/// the app (so it rings without internet). Returns `{ref: file:PATH, name}` or null.
Future<Map<String, String>?> pickRecitation(BuildContext context) =>
    Navigator.of(context).push<Map<String, String>>(MaterialPageRoute(builder: (_) => const _ReciterPick()));

/// Short surahs first: an alert is a few minutes at most, and they download in seconds.
const _short = [1, 112, 113, 114, 103, 108, 97, 110, 93, 94, 87, 67, 36, 55, 56, 18];

String _plain(String s) => plain(s).replaceAll(RegExp('[أإآ]'), 'ا').replaceAll('ة', 'ه').replaceAll('ى', 'ي');

/// A Hafs murattal recitation of [r] if there is one (the usual for an alert), else its first.
Moshaf _main(Reciter r) => r.moshaf.firstWhere((m) => isHafs(m) && styleOf(m) == 'murattal', orElse: () => r.moshaf.first);

class _ReciterPick extends StatefulWidget {
  const _ReciterPick();
  @override
  State<_ReciterPick> createState() => _ReciterPickState();
}

class _ReciterPickState extends State<_ReciterPick> {
  List<Reciter>? all;
  String? err;
  String q = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final a = await Reciters.all();
      if (mounted) setState(() => all = a);
    } catch (_) {
      if (mounted) setState(() => err = 'تعذّر تحميل قائمة القرّاء — تأكد من الاتصال بالإنترنت ثم أعد المحاولة');
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = all;
    final key = _plain(q.trim());
    final list = a == null ? const <Reciter>[] : [for (final r in a) if (key.isEmpty || _plain(r.name).contains(key)) r];
    return Scaffold(
      appBar: AppBar(title: const Text('تلاوة من القرآن')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, S.sm),
          child: TextField(
            onChanged: (x) => setState(() => q = x),
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search_rounded), hintText: 'ابحث عن قارئ…'),
          ),
        ),
        if (err != null)
          Padding(
            padding: const EdgeInsets.all(S.lg),
            child: Column(children: [
              Text(err!, textAlign: TextAlign.center, style: mutedStyle),
              const SizedBox(height: S.md),
              AppButton('أعد المحاولة', outline: true, icon: Icons.refresh_rounded, onPressed: () {
                setState(() => err = null);
                _load();
              }),
            ]),
          )
        else if (a == null)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(S.md, 0, S.md, S.xl),
              itemCount: list.length,
              itemBuilder: (_, i) {
                final r = list[i];
                return ListTile(
                  leading: IconCircle(Icons.record_voice_over_rounded, bg: C.goldSoft, color: C.primary),
                  title: Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(_main(r).name, maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle.copyWith(fontSize: 12)),
                  onTap: () async {
                    final got = await Navigator.of(context).push<Map<String, String>>(MaterialPageRoute(builder: (_) => _SurahPick(reciter: r)));
                    if (got != null && context.mounted) Navigator.of(context).pop(got);
                  },
                );
              },
            ),
          ),
      ]),
    );
  }
}

class _SurahPick extends StatefulWidget {
  final Reciter reciter;
  const _SurahPick({required this.reciter});
  @override
  State<_SurahPick> createState() => _SurahPickState();
}

class _SurahPickState extends State<_SurahPick> {
  late Moshaf m = _main(widget.reciter);
  List<int>? surahs;
  int? loading; // the surah being downloaded
  double? progress;
  String? msg;
  http.Client? _client;

  @override
  void initState() {
    super.initState();
    _surahs();
  }

  @override
  void dispose() {
    _client?.close();
    super.dispose();
  }

  Future<void> _surahs() async {
    var s = m.surahs;
    if (m.qa != null) {
      try {
        s = await Reciters.qaSurahs(m.qa!);
      } catch (_) {}
    }
    if (mounted) setState(() => surahs = s);
  }

  Future<void> _get(int n) async {
    if (loading != null) return;
    setState(() => (loading = n, progress = null, msg = null));
    final r = widget.reciter;
    final name = '${r.name} — ${m.partial ? 'من ' : ''}سورة ${surahName(n)}';
    try {
      final dir = Directory('${(await getApplicationSupportDirectory()).path}/sounds')..createSync(recursive: true);
      final f = File('${dir.path}/quran_${r.id}_${m.id}_$n.mp3');
      if (!f.existsSync() || f.lengthSync() == 0) {
        final tmp = File('${f.path}.part');
        final c = _client = http.Client();
        final res = await c.send(http.Request('GET', Uri.parse(m.url(n)))).timeout(const Duration(seconds: 30));
        if (res.statusCode != 200) throw 'HTTP ${res.statusCode}';
        final total = res.contentLength ?? 0;
        var got = 0;
        final sink = tmp.openWrite();
        try {
          await for (final chunk in res.stream.timeout(const Duration(seconds: 30))) {
            sink.add(chunk);
            got += chunk.length;
            if (total > 0 && mounted) setState(() => progress = got / total);
          }
        } finally {
          await sink.close();
        }
        if (got == 0) throw 'empty';
        tmp.renameSync(f.path);
      }
      if (mounted) Navigator.of(context).pop({'ref': 'file:${f.path}', 'name': name});
    } catch (_) {
      if (mounted) setState(() => (loading = null, msg = 'تعذّر تحميل السورة — تأكد من الاتصال بالإنترنت ثم أعد المحاولة'));
    }
  }

  Widget _tile(int n) => ListTile(
        leading: CircleAvatar(backgroundColor: C.primarySoft, child: Text(toAr(n), style: TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 13))),
        title: Text('${m.partial ? 'من ' : ''}سورة ${surahName(n)}', style: const TextStyle(fontWeight: FontWeight.w700)),
        trailing: loading == n
            ? SizedBox(width: 28, height: 28, child: CircularProgressIndicator(value: progress, strokeWidth: 3))
            : Icon(Icons.download_rounded, color: C.muted),
        onTap: loading == null ? () => _get(n) : null,
      );

  @override
  Widget build(BuildContext context) {
    final r = widget.reciter, s = surahs;
    final short = s == null ? const <int>[] : [for (final n in _short) if (s.contains(n)) n];
    return Scaffold(
      appBar: AppBar(title: Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: s == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.fromLTRB(S.md, S.sm, S.md, S.xl), children: [
              if (r.moshaf.length > 1)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: S.sm, vertical: S.xs),
                  child: ChipBar<int>(
                    items: [for (final x in r.moshaf) (x.id, x.name)],
                    value: m.id,
                    onChanged: (id) {
                      setState(() => (m = r.moshaf.firstWhere((x) => x.id == id), surahs = null));
                      _surahs();
                    },
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(S.sm),
                child: Text('تُحمَّل السورة مرة واحدة فتعمل بلا إنترنت، ويتكرر صوتها حتى توقفه. السور القصيرة أنسب للتنبيه.', style: mutedStyle.copyWith(fontSize: 12.5, height: 1.6)),
              ),
              if (msg != null) AppCard(color: C.goldSoft, child: Text(msg!)),
              if (short.isNotEmpty) ...[
                const SectionTitle('سور قصيرة مناسبة'),
                for (final n in short) _tile(n),
              ],
              const SectionTitle('كل السور'),
              for (final n in s) _tile(n),
            ]),
    );
  }
}
