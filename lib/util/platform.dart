import 'package:flutter/foundation.dart';

/// The adhan the app plays itself, ringing prayer alarms, «تنبيهاتي الخاصة», the alert check and log,
/// the varied adhkar every few minutes and the home-screen widget run on Android's own services
/// (android/app/src/main/kotlin). On iPhone the app has notifications only (at most 64 waiting, each
/// sound at most 30 seconds), so those screens are not offered there.
bool get androidAlerts => defaultTargetPlatform == TargetPlatform.android;

/// iPhone: notifications follow [Notify]'s iOS plan, and pictures are saved with «add to Photos» only.
/// «الأذان والمؤذن» has an iPhone version: the muezzin's first half-minute is the alert's sound.
bool get onIOS => defaultTargetPlatform == TargetPlatform.iOS;

/// The screens that need [androidAlerts]; search leaves them out elsewhere.
const androidOnlyRoutes = {'/alarms', '/alert-sounds', '/custom-alerts', '/alert-check', '/alert-log'};
