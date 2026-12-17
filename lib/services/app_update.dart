import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../screens/about.dart' show appVersion;
import '../util/platform.dart';
import 'review.dart';
import 'store.dart';

/// Tells the person, on opening the app, that a newer version is on the store (v1.63), at most once a day
/// for the same version. Android asks Google Play (android/.../UpdateCheck.kt, which also leaves one
/// notification per version when an adhan is due); the iPhone asks the App Store's lookup.
class AppUpdate {
  static const _ch = MethodChannel('sadaqa/update');
  static const _key = 'updateAsked';
  static const playUrl = 'https://play.google.com/store/apps/details?id=com.sadaqa.sadaqa_flutter';
  static const appStoreUrl = 'https://apps.apple.com/app/id${Review.appStoreId}';

  /// Is [a] a later version than [b] (dotted numbers)?
  static bool newer(String a, String b) {
    List<int> p(String v) => [for (final x in v.split('.')) int.tryParse(x.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0];
    final x = p(a), y = p(b);
    for (var i = 0; i < 3; i++) {
      final m = i < x.length ? x[i] : 0, n = i < y.length ? y[i] : 0;
      if (m != n) return m > n;
    }
    return false;
  }

  /// The newer version waiting on the store (its name or Play's version code), or null.
  static Future<String?> available() async {
    try {
      if (onIOS) {
        final r = await http
            .get(Uri.parse('https://itunes.apple.com/lookup?id=${Review.appStoreId}&country=eg&t=${DateTime.now().millisecondsSinceEpoch}'))
            .timeout(const Duration(seconds: 10));
        final results = (jsonDecode(r.body) as Map)['results'] as List?;
        final v = results == null || results.isEmpty ? null : (results.first as Map)['version'] as String?;
        return v != null && newer(v, appVersion) ? v : null;
      }
      if (androidAlerts) {
        final m = await _ch.invokeMapMethod<String, dynamic>('check');
        return m?['available'] == true ? '${m?['code']}' : null;
      }
    } catch (_) {}
    return null;
  }

  static String _day(DateTime d) => '${d.year}-${d.month}-${d.day}';

  /// Called a moment after the app opens.
  static Future<void> askOnOpen(BuildContext context) async {
    final v = await available();
    if (v == null || !context.mounted) return;
    final mark = '$v|${_day(DateTime.now())}';
    if (await Store.get<String>(_key, '') == mark || !context.mounted) return;
    await Store.set(_key, mark);
    if (!context.mounted) return;
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('نسخة جديدة من «غَرْس»'),
        content: const Text('حدّث التطبيق لتصلك آخر الإصلاحات والتحسينات.', style: TextStyle(height: 1.7)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لاحقًا')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('حدّث الآن')),
        ],
      ),
    );
    if (go == true) await launchUrl(Uri.parse(onIOS ? appStoreUrl : playUrl), mode: LaunchMode.externalApplication);
  }
}
