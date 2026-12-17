import 'package:material_ui/material_ui.dart';
import '../theme.dart';
import '../widgets/share_card.dart';
import '../widgets/ui.dart';

/// «بطاقات التهنئة والدعاء»: ready greetings and du'as for life's occasions — Ramadan, Eid,
/// marriage, a newborn, visiting the sick, condolence, travel, thanks, success — each from the
/// Sunnah or the Salaf with its source, shared as a designed image (share_card.dart) or as text.
/// Hadith texts and numbers checked against the Arabic editions.
class GreetingsScreen extends StatefulWidget {
  const GreetingsScreen({super.key});
  @override
  State<GreetingsScreen> createState() => _GreetingsScreenState();
}

class _Greeting {
  final String occasion, kind, text, source;
  final IconData icon;
  final List<Color> colors;
  final bool ayah;
  const _Greeting(this.occasion, this.kind, this.icon, this.colors, this.text, this.source, {this.ayah = false});
}

const _greetings = [
  _Greeting('رمضان', 'تهنئة بقدوم رمضان', Icons.nightlight_round, G.night, 'مبارك عليكم الشهر، أعاننا الله وإياكم على صيامه وقيامه، وتقبّله منا ومنكم.', 'قال النبي ﷺ: «أَتَاكُمْ رَمَضَانُ شَهْرٌ مُبَارَكٌ» — رواه النسائي (2106) وصححه الألباني'),
  _Greeting('العيد', 'تهنئة العيد', Icons.celebration_rounded, G.gold, 'تَقَبَّلَ اللَّهُ مِنَّا وَمِنْكُمْ', 'كان أصحاب رسول الله ﷺ إذا التقوا يوم العيد يقول بعضهم لبعض: تقبّل الله منا ومنك — قال ابن حجر: إسناده حسن'),
  _Greeting('الزواج', 'الدعاء للمتزوّج', Icons.favorite_rounded, G.rose, 'بَارَكَ اللَّهُ لَكَ، وَبَارَكَ عَلَيْكَ، وَجَمَعَ بَيْنَكُمَا فِي خَيْرٍ', 'كان النبي ﷺ يقوله للمتزوّج — رواه أبو داود (2130) والترمذي (1091) وصححه الألباني'),
  _Greeting('المولود', 'التهنئة بالمولود', Icons.child_friendly_rounded, G.sky, 'بُورِكَ لَكَ فِي الْمَوْهُوبِ، وَشَكَرْتَ الْوَاهِبَ، وَبَلَغَ أَشُدَّهُ، وَرُزِقْتَ بِرَّهُ', 'من دعاء السلف، يُروى عن الحسن البصري رحمه الله'),
  _Greeting('المريض', 'عند زيارة المريض', Icons.healing_rounded, G.olive, 'لَا بَأْسَ، طَهُورٌ إِنْ شَاءَ اللَّهُ', 'كان النبي ﷺ يقوله إذا دخل على مريض — رواه البخاري (3616)'),
  _Greeting('المريض', 'الدعاء للمريض بالشفاء', Icons.healing_rounded, G.olive, 'أَسْأَلُ اللَّهَ الْعَظِيمَ رَبَّ الْعَرْشِ الْعَظِيمِ أَنْ يَشْفِيَكَ', 'سبع مرات — رواه أبو داود (3106) والترمذي (2083) وصححه الألباني'),
  _Greeting('التعزية', 'تعزية أهل الميت', Icons.spa_rounded, G.oliveDeep, 'إِنَّ لِلَّهِ مَا أَخَذَ، وَلَهُ مَا أَعْطَى، وَكُلٌّ عِنْدَهُ بِأَجَلٍ مُسَمًّى، فَلْتَصْبِرْ وَلْتَحْتَسِبْ', 'من تعزية النبي ﷺ لابنته — متفق عليه: البخاري (1284) ومسلم (923)'),
  _Greeting('السفر', 'توديع المسافر', Icons.flight_takeoff_rounded, G.sky, 'أَسْتَوْدِعُ اللَّهَ دِينَكَ، وَأَمَانَتَكَ، وَخَوَاتِيمَ عَمَلِكَ', 'رواه الترمذي (3443) وصححه الألباني'),
  _Greeting('السفر', 'دعاء للمسافر', Icons.flight_takeoff_rounded, G.sky, 'زَوَّدَكَ اللَّهُ التَّقْوَى، وَغَفَرَ ذَنْبَكَ، وَيَسَّرَ لَكَ الْخَيْرَ حَيْثُمَا كُنْتَ', 'رواه الترمذي (3444) وحسّنه الألباني'),
  _Greeting('الشكر', 'شكر من أحسن إليك', Icons.volunteer_activism_rounded, G.gold, 'جَزَاكَ اللَّهُ خَيْرًا', '«مَنْ صُنِعَ إِلَيْهِ مَعْرُوفٌ فَقَالَ لِفَاعِلِهِ: جَزَاكَ اللَّهُ خَيْرًا، فَقَدْ أَبْلَغَ فِي الثَّنَاءِ» — رواه الترمذي (2035) وصححه الألباني'),
  _Greeting('النجاح', 'الدعاء بالبركة (عمل، بيت، نجاح)', Icons.workspace_premium_rounded, G.olive, 'اللَّهُمَّ أَكْثِرْ مَالَهُ وَوَلَدَهُ، وَبَارِكْ لَهُ فِيمَا أَعْطَيْتَهُ', 'دعاء النبي ﷺ لأنس رضي الله عنه — رواه البخاري (6334)'),
  _Greeting('الدراسة', 'للطالب والامتحانات', Icons.school_rounded, G.night, 'وَقُل رَّبِّ زِدْنِى عِلْمًۭا', 'طه: ١١٤', ayah: true),
  _Greeting('الجمعة', 'تذكير يوم الجمعة', Icons.mosque_rounded, G.oliveDeep, 'أكثروا من الصلاة على النبي ﷺ يوم الجمعة، واقرؤوا سورة الكهف، وتحرّوا ساعة الإجابة.', '«إِنَّ مِنْ أَفْضَلِ أَيَّامِكُمْ يَوْمَ الْجُمُعَةِ… فَأَكْثِرُوا عَلَيَّ مِنَ الصَّلَاةِ فِيهِ» — رواه أبو داود (1047) وصححه الألباني'),
];

class _GreetingsScreenState extends State<GreetingsScreen> {
  String occasion = 'all';
  final name = TextEditingController();

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  ShareContent _content(_Greeting g) {
    final to = name.text.trim();
    return ShareContent(
      label: to.isEmpty ? g.kind : 'إلى $to',
      text: g.text,
      source: g.source,
      font: g.ayah ? CardFont.quran : CardFont.serif,
    );
  }

  @override
  Widget build(BuildContext context) {
    final occasions = <String>{for (final g in _greetings) g.occasion};
    final list = _greetings.where((g) => occasion == 'all' || g.occasion == occasion).toList();
    return AppPage(title: 'بطاقات التهنئة والدعاء', children: [
      HeroBanner(
        kicker: 'من السنة وهدي السلف',
        title: 'بطاقات التهنئة والدعاء',
        subtitle: 'هنّئ وادعُ لأحبابك بما ورد، وأرسله صورةً جميلة أو نصًّا — بدل العبارات المنقولة بلا أصل.',
        icon: Icons.card_giftcard_rounded,
        colors: G.dusk,
        stats: [(_greetings.length, 'بطاقة'), (occasions.length, 'مناسبة')],
      ),
      TextField(
        controller: name,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(hintText: 'اسم من ستُرسل إليه (اختياري) — يظهر على البطاقة', prefixIcon: Icon(Icons.person_outline_rounded)),
      ),
      ChipBar<String>(
        items: [('all', 'الكل'), for (final o in occasions) (o, o)],
        value: occasion,
        onChanged: (v) => setState(() => occasion = v),
      ),
      for (final g in list)
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(
              padding: const EdgeInsets.fromLTRB(S.md, S.sm, S.md, S.sm),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: g.colors),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(R.lg)),
              ),
              child: Row(children: [
                Icon(g.icon, color: Colors.white, size: 20),
                const SizedBox(width: S.sm),
                Expanded(child: Text(g.kind, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15))),
                if (name.text.trim().isNotEmpty) Text('إلى ${name.text.trim()}', style: const TextStyle(color: C.onFillSoft, fontSize: 12.5)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.lg, 0),
              child: Text(g.text, textAlign: TextAlign.center, style: g.ayah ? quranStyle.copyWith(fontSize: 23) : serifStyle.copyWith(fontSize: 21)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(S.lg, S.xs, S.lg, 0),
              child: Text(g.source, textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
            ),
            Padding(
              padding: const EdgeInsets.all(S.sm),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: g.colors.first, visualDensity: VisualDensity.compact),
                  onPressed: () => shareCard(context, _content(g)),
                  icon: const Icon(Icons.ios_share_rounded, size: 18),
                  label: const Text('أرسلها بطاقة', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ]),
            ),
          ]),
        ),
      Text('لم نضع عبارات لا أصل لها كتهاني الجمعة ورأس السنة؛ اخترنا ما ورد عن النبي ﷺ وأصحابه والسلف.', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}
