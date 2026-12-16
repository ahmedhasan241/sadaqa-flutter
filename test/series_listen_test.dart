import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/services/story_audio.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/widgets/story_listen.dart';

Map _ep(int id, String title) => {'id': id, 'podcastId': 20, 'title': title, 'audioUrl': 'https://cdn.example/$id.mp3', 'podcastTitle': 'نور'};

/// v1.62.1: «استمع إلى السيرة», whole series in one row each, on a phone-sized screen.
void main() {
  testWidgets('each series is one row with its count, credit and «كل الحلقات», without overflowing', (t) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
      home: Scaffold(
        body: ListView(children: [
          SeriesListen(
            title: 'استمع إلى السيرة',
            note: 'سلاسل مسموعة تحكي السيرة من أولها، وتعمل حلقاتها واحدة بعد الأخرى',
            load: () async => [
              StoryEpisodes(seerahSeries[0], [_ep(1, 'Episode 1 - Noor - حلقة 1'), _ep(2, 'Episode 2 - Noor - حلقة 2')]),
              StoryEpisodes(seerahSeries[2], [for (var i = 1; i <= 34; i++) _ep(100 + i, 'الحلقة $i')]),
            ],
          ),
        ]),
      ),
    ));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('استمع إلى السيرة'), findsOneWidget);
    expect(find.text('«نور»، مصطفى حسني'), findsOneWidget);
    expect(find.text('حلقتان'), findsOneWidget);
    expect(find.text('٣٤ حلقة'), findsOneWidget);
    expect(find.text('كل الحلقات'), findsNWidgets(2));
    for (Object? e = t.takeException(); e != null; e = t.takeException()) {
      if (!'$e'.contains('is not supported by all of its localization')) fail('no overflow on a narrow phone: $e');
    }
  });

  testWidgets('nothing shows when no series could be reached', (t) async {
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(body: SeriesListen(title: 'استمع إلى السيرة', note: '', load: () async => const [])),
    ));
    await t.pump();
    expect(find.text('استمع إلى السيرة'), findsNothing);
  });
}
