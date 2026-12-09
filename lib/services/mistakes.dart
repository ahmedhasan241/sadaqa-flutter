import 'store.dart';

/// The quiz questions answered wrongly, kept on the device for «أخطائي». Each is a plain map (see
/// SurahQuestion.toJson): t (the quiz's title), ask, quran, answer, options, note, qo, wo.
class Mistakes {
  static const _key = 'quizMistakes';
  /// The newest questions kept.
  static const keep = 60;

  /// What makes two entries the same question.
  static String id(Map m) => '${m['ask']}|${m['quran'] ?? ''}|${m['answer']}';

  static Future<List<Map<String, dynamic>>> all() async => [
        for (final m in await Store.get<List>(_key, []))
          if (m is Map) Map<String, dynamic>.from(m),
      ];

  /// Puts a question first in the list, once.
  static Future<void> add(Map<String, dynamic> m) async {
    final list = (await all())..removeWhere((x) => id(x) == id(m));
    await Store.set(_key, [m, ...list].take(keep).toList());
  }

  static Future<void> remove(Map m) async => Store.set(_key, (await all())..removeWhere((x) => id(x) == id(m)));

  static Future<void> clear() => Store.set(_key, []);
}
