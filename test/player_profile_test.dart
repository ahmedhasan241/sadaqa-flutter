import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/main.dart' show navKey;
import 'package:sadaqa_flutter/screens/listen.dart';
import 'package:sadaqa_flutter/services/player.dart';
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.58: «ملف هذا الصوت» keeps one recording's repeat (and how many times) and speed for it, and
/// the bar's «أوامر» reach every command.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const ch = MethodChannel('com.ryanheise.just_audio.methods');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, (_) async => {});

  const kahf = Track(id: 'r7-18', title: 'الكهف', subtitle: 'القارئ', url: 'https://x/018.mp3', route: '/reciter?id=7');
  const mulk = Track(id: 'r7-67', title: 'الملك', subtitle: 'القارئ', url: 'https://x/067.mp3', route: '/reciter?id=7');

  /// Puts [t] on the bar as the app does when it opens (no sound in tests).
  Future<void> onBar(Track t) async {
    await Player.stop();
    await Store.set('lastPlayed', {'track': t.toJson(), 'queue': [kahf.toJson(), mulk.toJson()], 'pos': 0, 'at': 0});
    await Player.restore();
  }

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a recording with its own «ملف» comes back with its repeat, count and speed', () async {
    await onBar(kahf);
    await Player.setRepeat('one', times: 5);
    await Player.setSpeed(0.75);
    await Player.rememberForThis(true);
    expect(Player.hasProfile.value, isTrue);

    await onBar(mulk); // another one: the settings for everything
    expect(Player.hasProfile.value, isFalse);
    expect(Player.repeat.value, 'one', reason: 'set before the «ملف» was made, so also the setting for everything');

    await Player.setRepeat('off');
    await Player.setSpeed(1);
    await onBar(kahf);
    expect((Player.repeat.value, Player.repeatTimes.value, Player.audio.speed), ('one', 5, 0.75));
    expect(Player.playNo.value, 1);

    await onBar(mulk);
    expect((Player.repeat.value, Player.repeatTimes.value, Player.audio.speed), ('off', null, 1.0), reason: 'the «ملف» did not leak');
  });

  test('changing the repeat of a recording with a «ملف» changes only its «ملف»; forgetting it goes back', () async {
    await onBar(kahf);
    await Player.rememberForThis(true);
    await Player.setRepeat('all');
    await onBar(mulk);
    expect(Player.repeat.value, 'off');
    await onBar(kahf);
    expect(Player.repeat.value, 'all');
    await Player.rememberForThis(false);
    expect((Player.hasProfile.value, Player.repeat.value), (false, 'off'), reason: 'back to the setting for everything');
    expect((await AudioProfiles.all()).containsKey(kahf.id), isFalse);
  });

  testWidgets('the bar opens «أوامر المشغّل», and from there «ملف هذا الصوت»', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    for (final dark in [false, true]) {
      C.dark = dark;
      await t.runAsync(() async {
        await onBar(kahf);
        await Player.setRepeat('off');
      });
      await t.pumpWidget(MaterialApp(
        navigatorKey: navKey,
        theme: buildTheme(),
        builder: (_, child) => Directionality(textDirection: TextDirection.rtl, child: Column(children: [Expanded(child: child!), const MiniPlayer()])),
        home: const Scaffold(body: SizedBox()),
      ));
      await t.pump();
      expect(find.text('الكهف'), findsOneWidget);
      expect(find.bySemanticsLabel('١٠ ثوانٍ للخلف'), findsOneWidget);
      await t.tap(find.bySemanticsLabel('أوامر المشغّل'));
      await t.pumpAndSettle();
      for (final l in ['السابق', 'التالي', '١٠ للخلف', '١٠ للأمام', 'بلا تكرار', 'ملف الصوت', 'مؤقت النوم', 'إغلاق']) {
        expect(find.text(l), findsOneWidget, reason: l);
      }
      await t.tap(find.text('بلا تكرار'));
      await t.pump();
      expect(find.text('تكرار الكل'), findsOneWidget, reason: 'the repeat command cycles in place');
      await t.tap(find.text('ملف الصوت'));
      await t.pumpAndSettle();
      expect(find.text('ملف هذا الصوت'), findsOneWidget);
      await t.tap(find.text('كرّر هذا'));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump();
      await t.tap(find.text('٣ مرات'));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump();
      expect(find.textContaining('«الكهف» ٣ مرات'), findsOneWidget);
      // A choice here is for this recording only: it makes its «ملف», the setting for everything stays.
      expect(Player.hasProfile.value, isTrue);
      expect(await t.runAsync(() => Store.get<String>('playerRepeat', 'off')), 'all');
      expect((await t.runAsync(AudioProfiles.all))![kahf.id]?['times'], 3);
      // Off: forgets it and goes back to the setting for everything.
      await t.tap(find.byType(Switch));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump();
      expect((Player.hasProfile.value, Player.repeat.value), (false, 'all'));
      await t.runAsync(() => Player.setRepeat('off'));
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
    }
    C.dark = false;
  });
}
