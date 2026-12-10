import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/services/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.56.0: a value saved while the store reads everything again from the phone is kept, not replaced by
/// the older values the reload brings back (it showed the old score of a quiz for a few seconds).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a value saved during a reload is kept', () async {
    SharedPreferences.setMockInitialValues({});
    await Store.set('a', 1); // the store is open
    Store.invalidate();
    final reading = Store.get<int>('a', 0); // starts a reload
    await Store.set('b', 7);
    await reading;
    expect(await Store.get<int>('b', 0), 7);
  });

  test('values saved before and after a reload read back as saved', () async {
    SharedPreferences.setMockInitialValues({});
    await Store.set('x', {'n': 1});
    Store.invalidate();
    expect(await Store.get<Map<String, dynamic>>('x', {}), {'n': 1});
    await Store.set('x', {'n': 2});
    expect(await Store.get<Map<String, dynamic>>('x', {}), {'n': 2});
  });
}
