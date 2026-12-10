import SwiftUI
import WidgetKit

// «غَرْس» home-screen widgets. The app writes into the shared App Group (AppDelegate's WidgetPlugin):
//  - "widgetData": the coming days' prayer times, already worked out with the user's own method,
//    Asr and minute adjustments: {"city": "...", "days": [{"t": [6 × ms since 1970], "h": "hijri"}]}
//  - "nowPlaying": what plays in the app: {"title", "subtitle", "playing", "live"} (or nothing).

let appGroup = "group.com.sadaqa.ghars"
let olive = Color(red: 0.23, green: 0.29, blue: 0.11)
let oliveDeep = Color(red: 0.15, green: 0.19, blue: 0.07)
let cream = Color(red: 0.96, green: 0.92, blue: 0.83)
let clay = Color(red: 0.85, green: 0.62, blue: 0.42)

func sharedJSON(_ key: String) -> [String: Any]? {
  guard let s = UserDefaults(suiteName: appGroup)?.string(forKey: key), let d = s.data(using: .utf8) else { return nil }
  return (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
}

func arabicDigits(_ s: String) -> String {
  let ar: [Character] = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"]
  return String(s.map { c in c.wholeNumberValue.map { ar[$0] } ?? c })
}

func clock(_ d: Date) -> String {
  let c = Calendar.current.dateComponents([.hour, .minute], from: d)
  let h = c.hour ?? 0, m = c.minute ?? 0
  let h12 = h % 12 == 0 ? 12 : h % 12
  return arabicDigits("\(h12):\(String(format: "%02d", m))")
}

extension View {
  @ViewBuilder func widgetBackground(_ color: Color) -> some View {
    if #available(iOSApplicationExtension 17.0, *) {
      containerBackground(for: .widget) { color }
    } else {
      background(color)
    }
  }
}

// MARK: - Prayer times

let prayerNames = ["الفجر", "الشروق", "الظهر", "العصر", "المغرب", "العشاء"]
let fivePrayers = [0, 2, 3, 4, 5]

struct PrayerEntry: TimelineEntry {
  let date: Date
  let city: String
  let hijri: String
  let times: [Date] // the day's six times (sunrise included), empty when the app hasn't written any yet
  let nextName: String
  let nextAt: Date?
}

struct PrayerProvider: TimelineProvider {
  func placeholder(in context: Context) -> PrayerEntry {
    PrayerEntry(date: Date(), city: "مكة المكرمة", hijri: "", times: [], nextName: "المغرب", nextAt: Date().addingTimeInterval(3600))
  }

  func getSnapshot(in context: Context, completion: @escaping (PrayerEntry) -> Void) {
    completion(entry(at: Date()) ?? placeholder(in: context))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<PrayerEntry>) -> Void) {
    let now = Date()
    var entries: [PrayerEntry] = []
    if let first = entry(at: now) {
      entries.append(first)
      // A new entry at each prayer time over the next day, so the "next prayer" moves on by itself.
      for at in upcoming(after: now).prefix(8) {
        if let e = entry(at: at.addingTimeInterval(1)) { entries.append(e) }
      }
    } else {
      entries.append(PrayerEntry(date: now, city: "", hijri: "", times: [], nextName: "", nextAt: nil))
    }
    completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(6 * 3600))))
  }

  private func days() -> (String, [(times: [Date], hijri: String)]) {
    guard let j = sharedJSON("widgetData") else { return ("", []) }
    let city = j["city"] as? String ?? ""
    let list = (j["days"] as? [[String: Any]] ?? []).compactMap { d -> (times: [Date], hijri: String)? in
      guard let t = d["t"] as? [NSNumber], t.count == 6 else { return nil }
      return (t.map { Date(timeIntervalSince1970: $0.doubleValue / 1000) }, d["h"] as? String ?? "")
    }
    return (city, list)
  }

  private func upcoming(after now: Date) -> [Date] {
    days().1.flatMap { d in fivePrayers.map { d.times[$0] } }.filter { $0 > now }.sorted()
  }

  private func entry(at now: Date) -> PrayerEntry? {
    let (city, list) = days()
    guard let today = list.first(where: { Calendar.current.isDate($0.times[0], inSameDayAs: now) }) ?? list.first else { return nil }
    var nextName = "", nextAt: Date?
    outer: for d in list {
      for i in fivePrayers where d.times[i] > now {
        nextName = prayerNames[i]
        nextAt = d.times[i]
        break outer
      }
    }
    return PrayerEntry(date: now, city: city, hijri: today.hijri, times: today.times, nextName: nextName, nextAt: nextAt)
  }
}

struct PrayerWidgetView: View {
  @Environment(\.widgetFamily) var family
  let entry: PrayerEntry

  var body: some View {
    Group {
      if entry.times.isEmpty {
        VStack(spacing: 6) {
          Image(systemName: "moon.stars.fill").font(.title2).foregroundColor(clay)
          Text("افتح غَرْس مرة لتظهر المواقيت").font(.caption).foregroundColor(cream).multilineTextAlignment(.center)
        }
      } else if family == .systemSmall {
        VStack(alignment: .leading, spacing: 4) {
          Text(entry.city).font(.caption2).bold().foregroundColor(cream.opacity(0.8)).lineLimit(1)
          Spacer(minLength: 0)
          Text("صلاة \(entry.nextName)").font(.headline).foregroundColor(.white)
          if let at = entry.nextAt {
            Text(at, style: .timer).font(.title2.monospacedDigit()).bold().foregroundColor(clay)
            Text("الساعة \(clock(at))").font(.caption2).foregroundColor(cream.opacity(0.8))
          }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
      } else {
        VStack(spacing: 8) {
          HStack {
            Text(entry.city).font(.caption).bold().foregroundColor(cream).lineLimit(1)
            Spacer()
            Text(entry.hijri).font(.caption2).foregroundColor(cream.opacity(0.75)).lineLimit(1)
          }
          HStack(alignment: .firstTextBaseline) {
            Text("صلاة \(entry.nextName) بعد").font(.subheadline).foregroundColor(.white)
            Spacer()
            if let at = entry.nextAt {
              Text(at, style: .timer).font(.title3.monospacedDigit()).bold().foregroundColor(clay).multilineTextAlignment(.trailing)
            }
          }
          HStack(spacing: 4) {
            ForEach(fivePrayers, id: \.self) { i in
              let isNext = entry.nextAt == entry.times[i]
              VStack(spacing: 2) {
                Text(prayerNames[i]).font(.caption2).foregroundColor(isNext ? oliveDeep : cream.opacity(0.85))
                Text(clock(entry.times[i])).font(.caption.monospacedDigit()).bold().foregroundColor(isNext ? oliveDeep : .white)
              }
              .frame(maxWidth: .infinity)
              .padding(.vertical, 5)
              .background(RoundedRectangle(cornerRadius: 10).fill(isNext ? clay : Color.white.opacity(0.08)))
            }
          }
        }
      }
    }
    .environment(\.layoutDirection, .rightToLeft)
    .widgetBackground(olive)
  }
}

struct PrayerTimesWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "GharsPrayer", provider: PrayerProvider()) { entry in
      PrayerWidgetView(entry: entry)
    }
    .configurationDisplayName("مواقيت الصلاة")
    .description("الصلاة القادمة والعدّ التنازلي ومواقيت اليوم")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}

// MARK: - Now playing

struct PlayingEntry: TimelineEntry {
  let date: Date
  let title: String?
  let subtitle: String
  let playing: Bool
  let live: Bool
}

struct PlayingProvider: TimelineProvider {
  func placeholder(in context: Context) -> PlayingEntry {
    PlayingEntry(date: Date(), title: "سورة الكهف", subtitle: "مشاري العفاسي", playing: true, live: false)
  }

  func getSnapshot(in context: Context, completion: @escaping (PlayingEntry) -> Void) {
    completion(current())
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<PlayingEntry>) -> Void) {
    // The app asks for a redraw when the track or play/pause changes.
    completion(Timeline(entries: [current()], policy: .never))
  }

  private func current() -> PlayingEntry {
    let j = sharedJSON("nowPlaying")
    return PlayingEntry(
      date: Date(),
      title: j?["title"] as? String,
      subtitle: j?["subtitle"] as? String ?? "",
      playing: j?["playing"] as? Bool ?? false,
      live: j?["live"] as? Bool ?? false
    )
  }
}

struct PlayingWidgetView: View {
  let entry: PlayingEntry

  var body: some View {
    HStack(spacing: 12) {
      ZStack {
        RoundedRectangle(cornerRadius: 14).fill(clay)
        Image(systemName: entry.live ? "dot.radiowaves.left.and.right" : "waveform").font(.title2).foregroundColor(oliveDeep)
      }
      .frame(width: 54, height: 54)
      VStack(alignment: .leading, spacing: 3) {
        if let title = entry.title {
          Text(entry.playing ? "يُتلى الآن" : "متوقف مؤقتًا").font(.caption2).foregroundColor(clay)
          Text(title).font(.headline).foregroundColor(.white).lineLimit(1)
          Text(entry.subtitle).font(.caption).foregroundColor(cream.opacity(0.8)).lineLimit(1)
        } else {
          Text("لا شيء يُتلى الآن").font(.headline).foregroundColor(.white)
          Text("اضغط لتختار قارئًا أو سورة").font(.caption).foregroundColor(cream.opacity(0.8))
        }
      }
      Spacer(minLength: 0)
      Image(systemName: entry.playing ? "pause.circle.fill" : "play.circle.fill").font(.system(size: 34)).foregroundColor(cream)
    }
    .environment(\.layoutDirection, .rightToLeft)
    .widgetBackground(olive)
  }
}

struct NowPlayingWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "GharsPlaying", provider: PlayingProvider()) { entry in
      PlayingWidgetView(entry: entry)
    }
    .configurationDisplayName("يُتلى الآن")
    .description("ما تستمع إليه في غَرْس؛ اضغط لتكمل من حيث توقفت")
    .supportedFamilies([.systemMedium])
  }
}

@main
struct GharsWidgets: WidgetBundle {
  var body: some Widget {
    PrayerTimesWidget()
    NowPlayingWidget()
  }
}
