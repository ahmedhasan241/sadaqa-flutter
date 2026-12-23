/// v1.66: links that open the app on a screen, such as ghars://ramadan. The App Store's event card («ختمة رمضان»)
/// needs one. On iPhone Flutter hands the link to didPushRouteInformation (main.dart); on Android MainActivity
/// passes it with the routes of tapped alerts.
library;

const appScheme = 'ghars';

/// Any web page can offer a link, so only these screens open from one: reading pages that change nothing by opening.
const linkScreens = {'/khatma', '/ramadan', '/seasons', '/plans', '/imsakiya'};

/// The route a ghars:// link opens; null for any other link or screen (the app then just opens).
String? linkRoute(Uri link) {
  if (link.scheme != appScheme) return null;
  // ghars://khatma has the screen as its host, ghars:///khatma as its path.
  final r = '/${[link.host, ...link.pathSegments].where((p) => p.isNotEmpty).join('/')}';
  return linkScreens.contains(r) ? r : null;
}

/// What MainActivity hands over: a tapped alert's route as it is, or an opened link's screen.
String? routeOrLink(String? r) {
  final link = r == null ? null : Uri.tryParse(r);
  return link != null && link.hasScheme ? linkRoute(link) : r;
}
