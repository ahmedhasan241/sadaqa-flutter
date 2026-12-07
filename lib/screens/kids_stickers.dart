import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/kids_ui.dart';
import '../widgets/motion.dart';
import '../widgets/ui.dart';

/// «ملصقاتي»: a sticker album that fills up as the child collects stars. Each sticker unlocks at a
/// star count and carries one short, true thing to learn. No pictures of people — icons only.

const kidsStickers = <(int, IconData, String, Color, String)>[
  (1, Icons.star_rounded, 'نجمة', Color(0xFFF2B01E), 'النجوم زينة السماء، خلقها الله ليهتدي بها الناس في الظلام.'),
  (2, Icons.nightlight_round, 'هلال', Color(0xFFE0893A), 'برؤية الهلال نعرف بداية الشهر الهجري، ومنه نعرف قدوم رمضان.'),
  (3, Icons.wb_sunny_rounded, 'شمس', Color(0xFFF29B38), 'الشمس تشرق كل يوم بأمر الله، فتمنحنا الضوء والدفء.'),
  (4, Icons.mosque_rounded, 'مسجد', Color(0xFF3FA37A), 'المسجد بيت الله، نصلي فيه ونحافظ على هدوئه ونظافته.'),
  (5, Icons.menu_book_rounded, 'مصحف', Color(0xFF3A86A8), 'القرآن كلام الله، ومن قرأ منه حرفًا فله به حسنة، والحسنة بعشر أمثالها.'),
  (7, Icons.water_drop_rounded, 'قطرة ماء', Color(0xFF4AA8D8), 'قال الله تعالى: «وَجَعَلْنَا مِنَ الْمَاءِ كُلَّ شَيْءٍ حَيٍّ».'),
  (9, Icons.park_rounded, 'شجرة', Color(0xFF4F9D9A), 'من زرع شجرة فأكل منها إنسان أو طير أو حيوان كانت له صدقة.'),
  (11, Icons.local_florist_rounded, 'زهرة', Color(0xFFE06C9F), 'الأزهار بألوانها الجميلة من خلق الله البديع، فسبحان الله!'),
  (13, Icons.cloud_rounded, 'غيمة', Color(0xFF6F8FD8), 'السحاب يحمل المطر، والمطر رحمة من الله يسقي به الأرض.'),
  (15, Icons.favorite_rounded, 'قلب', Color(0xFFD45D79), 'المسلم يحب لأخيه ما يحب لنفسه.'),
  (18, Icons.volunteer_activism_rounded, 'صدقة', Color(0xFF8E6BC4), 'الصدقة تُفرح الفقير، وما نقصت صدقة من مال.'),
  (21, Icons.light_rounded, 'فانوس', Color(0xFFC8963E), 'أنا «نور»! أضيء لك الطريق لتتعلّم وتلعب وتجمع النجوم.'),
  (24, Icons.cruelty_free_rounded, 'أرنب', Color(0xFFA57B5C), 'نرفق بالحيوانات ولا نؤذيها، فالرفق من أخلاق المسلم.'),
  (27, Icons.pets_rounded, 'قطة', Color(0xFFE0A93A), 'نطعم القطط ونسقيها، ففي كل كبد رطبة أجر.'),
  (30, Icons.terrain_rounded, 'جبل', Color(0xFF7A6A58), 'قال الله تعالى: «وَالْجِبَالَ أَوْتَادًا».'),
  (35, Icons.waves_rounded, 'بحر', Color(0xFF2A78A8), 'في البحر مخلوقات كثيرة لا يعلم عددها إلا الله.'),
  (40, Icons.auto_awesome_rounded, 'ابتسامة', Color(0xFFF2B01E), 'ابتسم! تبسّمك في وجه أخيك صدقة.'),
  (45, Icons.handshake_rounded, 'مصافحة', Color(0xFFE0893A), 'نصافح أصدقاءنا ونقول: السلام عليكم ورحمة الله.'),
  (50, Icons.emoji_nature_rounded, 'نحلة', Color(0xFFE5A50A), 'في القرآن سورة اسمها «النحل»، والعسل فيه شفاء للناس.'),
  (60, Icons.eco_rounded, 'ورقة', Color(0xFF3FA37A), 'لا تسقط ورقة من شجرة إلا يعلمها الله.'),
  (70, Icons.rocket_launch_rounded, 'صاروخ', Color(0xFF5468C4), 'السماء واسعة جدًا، وكل ما فيها من خلق الله.'),
  (85, Icons.school_rounded, 'طالب العلم', Color(0xFF33429A), 'من سلك طريقًا يطلب فيه علمًا سهّل الله له به طريقًا إلى الجنة.'),
  (100, Icons.family_restroom_rounded, 'عائلتي', Color(0xFFD45D79), 'برّ الوالدين من أحب الأعمال إلى الله.'),
  (120, Icons.emoji_events_rounded, 'كأس البطل', Color(0xFFF2B01E), 'أنت بطل حقيقي! واصل جمع النجوم لتفتح ملصقات أكثر.'),
  (130, Icons.set_meal_rounded, 'حوت', Color(0xFF2A78A8), 'نجّى الله يونس عليه السلام من بطن الحوت لما دعاه: «لَا إِلَٰهَ إِلَّا أَنتَ سُبْحَانَكَ إِنِّي كُنتُ مِنَ الظَّالِمِينَ».'),
  (140, Icons.sailing_rounded, 'سفينة', Color(0xFF3A86A8), 'أمر الله نوحًا عليه السلام أن يصنع السفينة، فنجّاه ومن آمن معه من الطوفان.'),
  (150, Icons.local_fire_department_rounded, 'نار باردة', Color(0xFFD9692E), 'قال الله للنار التي أُلقي فيها إبراهيم عليه السلام: «يَا نَارُ كُونِي بَرْدًا وَسَلَامًا عَلَىٰ إِبْرَاهِيمَ».'),
  (160, Icons.bedtime_rounded, 'قمر', Color(0xFF5468C4), 'الشمس والقمر يجريان بحساب دقيق قدّره الله: «الشَّمْسُ وَالْقَمَرُ بِحُسْبَانٍ».'),
  (170, Icons.water_rounded, 'نهر', Color(0xFF4AA8D8), 'في الجنة أنهار من ماء ولبن وعسل، أعدّها الله لعباده الصالحين.'),
  (180, Icons.flutter_dash_rounded, 'هدهد', Color(0xFF9E4826), 'الهدهد طائر ذكي جاء سليمانَ عليه السلام بخبر مملكة سبأ.'),
  (190, Icons.bug_report_rounded, 'نملة', Color(0xFF7A6A58), 'نملة حذّرت قومها من جنود سليمان عليه السلام، وفي القرآن سورة اسمها «النمل».'),
  (200, Icons.ac_unit_rounded, 'ثلج', Color(0xFF6FB7E0), 'من دعاء النبي ﷺ: «اللهم اغسل خطاياي بالماء والثلج والبرد».'),
  (210, Icons.thunderstorm_rounded, 'رعد', Color(0xFF6F8FD8), 'في القرآن سورة اسمها «الرعد»، قال الله تعالى: «وَيُسَبِّحُ الرَّعْدُ بِحَمْدِهِ».'),
  (220, Icons.watch_later_rounded, 'ساعة', Color(0xFF237A57), 'الصلاة في وقتها من أحب الأعمال إلى الله، فلا نؤخّرها.'),
  (230, Icons.fitness_center_rounded, 'قوة', Color(0xFFD45D79), 'المؤمن القوي خير وأحب إلى الله من المؤمن الضعيف، وفي كلٍّ خير.'),
  (250, Icons.workspace_premium_rounded, 'وسام الأبطال', Color(0xFFF2B01E), 'جمعتَ كل الملصقات! ما شاء الله، أنت بطل الأبطال، بارك الله فيك.'),
];

int stickersUnlocked(int stars) => kidsStickers.where((s) => stars >= s.$1).length;

class KidsStickersScreen extends StatelessWidget {
  final int stars;
  const KidsStickersScreen({super.key, required this.stars});

  @override
  Widget build(BuildContext context) {
    final n = stickersUnlocked(stars);
    final next = n < kidsStickers.length ? kidsStickers[n] : null;
    return AppPage(title: 'ملصقاتي', children: [
      KidsHello(next == null
          ? 'امتلأ ألبومك كله، ما شاء الله عليك! 🏆'
          : 'معك ${arCount(stars, const Noun('نجمة واحدة', 'نجمتان', 'نجوم', 'نجمة'))}. اجمع ${arCount(next.$1 - stars, const Noun('نجمة واحدة', 'نجمتين', 'نجوم', 'نجمة'))} أخرى لتربح ملصق «${next.$3}»!'),
      Container(
        padding: const EdgeInsets.all(S.md),
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(R.xl), boxShadow: cardShadow, border: C.dark ? Border.all(color: C.border) : null),
        child: Row(children: [
          const Icon(Icons.collections_bookmark_rounded, color: Color(0xFFB46CD6), size: 28),
          const SizedBox(width: S.sm),
          Text('${toAr(n)} من ${toAr(kidsStickers.length)}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: C.text)),
          const SizedBox(width: S.md),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: n / kidsStickers.length),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => LinearProgressIndicator(value: v, minHeight: 12, color: const Color(0xFFB46CD6), backgroundColor: C.border),
              ),
            ),
          ),
        ]),
      ),
      LayoutBuilder(builder: (context, box) {
        const gap = 12.0, cols = 3;
        final w = (box.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(spacing: gap, runSpacing: gap + 4, children: [
          for (final (i, s) in kidsStickers.indexed)
            SizedBox(
              width: w,
              child: Pop(delayMs: math.min(i, 12) * 45, child: _Sticker(s: s, index: i, open: stars >= s.$1, isNext: identical(s, next))),
            ),
        ]);
      }),
    ]);
  }
}

class _Sticker extends StatelessWidget {
  final (int, IconData, String, Color, String) s;
  final int index;
  final bool open, isNext;
  const _Sticker({required this.s, required this.index, required this.open, required this.isNext});

  @override
  Widget build(BuildContext context) {
    final (need, icon, name, color, _) = s;
    // A slight tilt, different for each sticker, so the page looks hand-stuck.
    final tilt = ((index * 37) % 9 - 4) * 0.018;
    final badge = Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 104),
      child: AspectRatio(
        aspectRatio: 1,
        child: Container(
          decoration: BoxDecoration(
            color: open ? color : (C.dark ? const Color(0xFF3A3A3A) : const Color(0xFFE6E1D8)),
            shape: BoxShape.circle,
            border: Border.all(color: open ? Colors.white : C.border, width: 5),
            boxShadow: open ? [BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 10, offset: const Offset(0, 5))] : null,
          ),
          child: LayoutBuilder(builder: (_, b) => Icon(open ? icon : Icons.lock_rounded, color: open ? Colors.white : C.muted, size: b.maxWidth * 0.48)),
        ),
      ),
    );
    return Semantics(
      button: open,
      label: open ? 'ملصق $name' : 'ملصق مقفل، يُفتح بعد ${toAr(need)} نجمة',
      child: PressScale(
        scale: 0.92,
        onTap: open ? () => _show(context) : () => HapticFeedback.selectionClick(),
        child: Column(children: [
          Transform.rotate(angle: tilt, child: open ? Float(distance: 3, ms: 2800 + index * 120, child: badge) : (isNext ? Pulse(scale: 1.05, child: badge) : badge)),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(open ? name : '${toAr(need)} ⭐', maxLines: 1, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: open ? C.text : C.muted)),
          ),
        ]),
      ),
    );
  }

  void _show(BuildContext context) {
    final (_, icon, name, color, fact) = s;
    HapticFeedback.lightImpact();
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: name,
      barrierColor: Colors.black.withValues(alpha: 0.5),
      transitionDuration: const Duration(milliseconds: 300),
      transitionBuilder: (_, a, _, child) => Opacity(opacity: a.value, child: child),
      pageBuilder: (ctx, _, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(S.xl),
          child: Material(
            color: C.card,
            borderRadius: BorderRadius.circular(R.xl),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(S.lg, S.xl, S.lg, S.lg),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                // The sticker flips in, like turning a card over.
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.elasticOut,
                  builder: (_, v, child) => Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.0015)
                      ..rotateY((1 - v) * math.pi),
                    child: child,
                  ),
                  child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                    Container(
                      width: 150,
                      height: 150,
                      decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 7), boxShadow: [BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 20, offset: const Offset(0, 8))]),
                      child: Icon(icon, color: Colors.white, size: 76),
                    ),
                    const Positioned.fill(child: IgnorePointer(child: Confetti(trigger: 1, count: 30))),
                  ]),
                ),
                const SizedBox(height: S.lg),
                Text(name, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 24, color: kidInk(color))),
                const SizedBox(height: S.sm),
                Text(fact, textAlign: TextAlign.center, style: TextStyle(fontSize: 16, height: 1.8, color: C.text, fontWeight: FontWeight.w600)),
                const SizedBox(height: S.lg),
                SizedBox(width: double.infinity, child: KidButton('رائع!', color: color, onTap: () => Navigator.pop(ctx))),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
