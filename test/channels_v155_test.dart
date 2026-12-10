import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/data/repo.dart';

/// 27 more Islamic YouTube channels, each checked against its public feed before it was added.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('27 more channels, each listed once, in their groups', () async {
    final groups = ((await Repo.load('channels'))['CHANNEL_GROUPS'] as List).cast<Map>();
    final byId = {
      for (final g in groups)
        for (final c in (g['channels'] as List).cast<Map>()) '${c['id']}': '${g['title']}',
    };
    final all = [for (final g in groups) for (final c in (g['channels'] as List).cast<Map>()) '${c['id']}'];
    expect(all.length, greaterThanOrEqualTo(396));
    expect(all.toSet().length, all.length);
    const added = {
      'العلماء والدعاة': ['UCSDQaCZKO9SqoqjrfDZ5jJQ', 'UC3ZeMI_oHM5-xcmPL2D0Ggg', 'UCcDi8j-OLjMIWuvvy6StVEQ', 'UCfKBjna7EE-j4CBa1VuJ3vA', 'UCLj8UFOcdFrvlh24Lw7jrgA', 'UCLHzVLDTTX3yCMFY7iufbrQ', 'UC6TZAvi8zre26A8EWeNMqew', 'UCUNFQ0Z8HAyEThg27lt6ccA', 'UCcBb5C9Nkbhc8ZsACCZtxYw'],
      'القرّاء والتلاوات': ['UCpvj_tJSCWN9aox2PYGakmw', 'UCshFQafu96mSpSTlNWfCfBw', 'UCIF-QmGKhQEviqnJX40W60A', 'UCYYSUqqAO77UZvjXhxFT37g', 'UCzS0pqY15LmGexMTKtEqfnQ'],
      'المؤسسات الدينية': ['UCaCwKa1zIkt-krrvoQcbceg', 'UC4O3rkq7QPbaswfvgkgJq6A', 'UCY9j0n2-prtlMHUnnLA9dTw', 'UCIjZ6dACy1oG9IBxqbvU7hw'],
      'للأطفال': ['UCSL4Dn-FQlvHZiSKipQZMqw', 'UCoWe2pkP6acPoTTJAZh8Hrw'],
      'بالإنجليزية': ['UCeCAQhKbU2ETNWxWxB94HgA', 'UCXHz5brnR9qwqvQvF3VJdgQ', 'UCpgJmGV319I-qNm5x40viTQ', 'UCo9HPMSoI3aDsDMn_HVzvtg', 'UCNdUFOtzSx3FS71pHkQLxhQ', 'UC1M2fP-f6HuFCbD2xb7PkRA', 'UC0EkFNXSl7ae4PYr7qW3sfA'],
    };
    expect(added.values.fold<int>(0, (n, l) => n + l.length), 27);
    added.forEach((group, ids) {
      for (final id in ids) {
        expect(byId[id], group, reason: id);
      }
    });
    // A YouTuber with the same name as أ.د. عبد الرحمن الشهري was checked and left out.
    expect(byId.containsKey('UCY6GP4EreBJ2O_DhKo4JPcw'), isFalse);
    for (final g in groups) {
      for (final c in (g['channels'] as List).cast<Map>()) {
        expect('${c['id']}', matches(RegExp(r'^UC[\w-]{22}$')));
        expect('${c['name']}'.trim(), isNotEmpty);
        expect('${c['about']}'.trim(), isNotEmpty);
      }
    }
  });

  test('11 more channels in a second round, each in its group', () async {
    final groups = ((await Repo.load('channels'))['CHANNEL_GROUPS'] as List).cast<Map>();
    final byId = {
      for (final g in groups)
        for (final c in (g['channels'] as List).cast<Map>()) '${c['id']}': '${g['title']}',
    };
    const added = {
      'العلماء والدعاة': ['UCNyetjghJRoqWo1aorkgfmQ', 'UCbkzavzzJcD73gMVZgEds-w', 'UCWYCGN5KEsXpdE_hnSAH1Jw'],
      'القرّاء والتلاوات': ['UCmb05qivP5akVlpmzIaie4w', 'UC0ePm0pDEu7AdDGrIldBuAA', 'UC65HWQTahVD2xIH6eE9P5vQ', 'UC9l5nIwph5-cHDMw1FkLb_Q'],
      'المؤسسات الدينية': ['UCyTqZeqrWDgfsTv_rtkBhhg'],
      'للأطفال': ['UCYWrwtr-Usp0ql3jpZ8VBZA'],
      'بالإنجليزية': ['UCYnQI_snuhVf_fu5nKlLNVg', 'UC4O2AL-X9uq7YGDZp6CFxHw'],
    };
    added.forEach((group, ids) {
      for (final id in ids) {
        expect(byId[id], group, reason: id);
      }
    });
  });

  test('9 more channels in a third round, each in its group', () async {
    final groups = ((await Repo.load('channels'))['CHANNEL_GROUPS'] as List).cast<Map>();
    final byId = {
      for (final g in groups)
        for (final c in (g['channels'] as List).cast<Map>()) '${c['id']}': '${g['title']}',
    };
    const added = {
      'العلماء والدعاة': ['UCGEJcCqmA3XejNm-S7jxQ7g', 'UCQPQtAxx45gjN44ZOw4cqmw'],
      'القرّاء والتلاوات': ['UCUpxkUV_QQl8NOTxSWWFB5Q', 'UCbGt43eMtjikJSoA_SPWAnw', 'UCrZPor9irmUnAjmospeQ-yA'],
      'المؤسسات الدينية': ['UC4iyVFODnhV_oJPXVlxaVpw', 'UCu0dh-FKUAna8eAcM3b_HMw', 'UCpo2MvFPnWAOVeEIf3WlfGA'],
      'بالإنجليزية': ['UCHC1c8i5RMDE-2GhNBCQeVw'],
    };
    added.forEach((group, ids) {
      for (final id in ids) {
        expect(byId[id], group, reason: id);
      }
    });
  });
}
