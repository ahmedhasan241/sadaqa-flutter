import AVFoundation
import Flutter
import UIKit
import UserNotifications
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // The adhan and the reminders also show (and sound) while the app is open
    // (flutter_local_notifications answers through FlutterAppDelegate).
    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AdhanPlugin") {
      AdhanPlugin.register(with: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "WidgetPlugin") {
      WidgetPlugin.register(with: registrar)
    }
  }
}

/// The iPhone side of the «sadaqa/adhan» channel (lib/services/adhan.dart): listening to a muezzin before
/// choosing him, the rest of the adhan after its alert is tapped, and turning a downloaded adhan into an
/// alert sound. iOS plays an alert's own sound only from the app or from Library/Sounds, only as Linear PCM,
/// IMA4, µLaw or aLaw in a caf, aiff or wav file, and only when it is shorter than 30 seconds (a longer one
/// is replaced by the phone's default sound).
final class AdhanPlugin: NSObject, FlutterPlugin {
  private let channel: FlutterMethodChannel
  private var player: AVPlayer?
  private var endObserver: NSObjectProtocol?
  private var statusObserver: NSKeyValueObservation?

  init(channel: FlutterMethodChannel) {
    self.channel = channel
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "sadaqa/adhan", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(AdhanPlugin(channel: channel), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "preview":
      let volume = (args["volume"] as? NSNumber)?.intValue ?? -1
      let start = (args["start"] as? NSNumber)?.doubleValue ?? 0
      preview(args["sound"] as? String ?? "", volume: volume, start: start)
      result(true)
    case "stopPreview":
      stop()
      result(true)
    case "makeSound":
      guard let src = args["src"] as? String, let dst = args["dst"] as? String else {
        result(false)
        return
      }
      let seconds = (args["seconds"] as? NSNumber)?.doubleValue ?? 29
      DispatchQueue.global(qos: .userInitiated).async {
        let ok = AdhanPlugin.makeSound(src: src, dst: dst, seconds: seconds)
        DispatchQueue.main.async { result(ok) }
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// raw:adhan (the app's own adhan, in full) | raw:chime | raw:salawat | file:PATH | url:URL
  private static func url(for sound: String) -> URL? {
    if sound.hasPrefix("file:") { return URL(fileURLWithPath: String(sound.dropFirst(5))) }
    if sound.hasPrefix("url:") { return URL(string: String(sound.dropFirst(4))) }
    switch sound {
    case "raw:adhan":
      let key = FlutterDartProject.lookupKey(forAsset: "assets/sounds/adhan.mp3")
      if let path = Bundle.main.path(forResource: key, ofType: nil) { return URL(fileURLWithPath: path) }
      return Bundle.main.url(forResource: "adhan", withExtension: "caf")
    case "raw:chime":
      return Bundle.main.url(forResource: "chime", withExtension: "caf")
    case "raw:salawat", "raw:salawat_sheikh":
      return Bundle.main.url(forResource: "salawat", withExtension: "caf")
    default:
      return nil
    }
  }

  /// Plays [sound] from [start] seconds and tells Dart «playing», «ended» or «error».
  private func preview(_ sound: String, volume: Int, start: Double) {
    stop()
    guard let url = AdhanPlugin.url(for: sound) else {
      channel.invokeMethod("preview", arguments: "error")
      return
    }
    let session = AVAudioSession.sharedInstance()
    try? session.setCategory(.playback, mode: .default)
    try? session.setActive(true)
    let item = AVPlayerItem(url: url)
    let p = AVPlayer(playerItem: item)
    if volume >= 0 { p.volume = Float(min(volume, 100)) / 100 }
    statusObserver = item.observe(\.status, options: [.new]) { [weak self] item, _ in
      DispatchQueue.main.async {
        guard let self = self, self.player === p else { return }
        if item.status == .readyToPlay {
          // A seek is only taken once the item is ready.
          if start > 0 {
            p.seek(to: CMTime(seconds: start, preferredTimescale: 600)) { _ in p.play() }
          }
          self.channel.invokeMethod("preview", arguments: "playing")
        } else if item.status == .failed {
          self.stop()
          self.channel.invokeMethod("preview", arguments: "error")
        }
      }
    }
    endObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
      guard let self = self, self.player === p else { return }
      self.stop()
      self.channel.invokeMethod("preview", arguments: "ended")
    }
    player = p
    if start <= 0 { p.play() }
  }

  private func stop() {
    player?.pause()
    player = nil
    statusObserver?.invalidate()
    statusObserver = nil
    if let o = endObserver { NotificationCenter.default.removeObserver(o) }
    endObserver = nil
  }

  /// The first [seconds] of the recording at [src] as a mono 16-bit Linear PCM caf at [dst], fading out over
  /// its last two seconds so the alert doesn't stop in the middle of a word.
  private static func makeSound(src: String, dst: String, seconds: Double) -> Bool {
    let out = URL(fileURLWithPath: dst)
    let tmp = out.deletingPathExtension().appendingPathExtension("tmp.caf")
    do {
      let input = try AVAudioFile(forReading: URL(fileURLWithPath: src))
      let format = input.processingFormat
      let rate = format.sampleRate
      let want = AVAudioFrameCount(max(0, min(Double(input.length), seconds * rate)))
      guard want > 0, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: want) else { return false }
      try input.read(into: buffer, frameCount: want)
      let n = Int(buffer.frameLength)
      let channels = Int(format.channelCount)
      guard n > 0, channels > 0, let data = buffer.floatChannelData,
            let mono = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: rate, channels: 1, interleaved: false),
            let sound = AVAudioPCMBuffer(pcmFormat: mono, frameCapacity: AVAudioFrameCount(n)),
            let monoData = sound.floatChannelData else { return false }
      sound.frameLength = AVAudioFrameCount(n)
      let fade = min(n, Int(rate * 2))
      for i in 0..<n {
        var v: Float = 0
        for c in 0..<channels { v += data[c][i] }
        v /= Float(channels)
        if i >= n - fade { v *= Float(n - i) / Float(fade) }
        monoData[0][i] = v
      }
      try FileManager.default.createDirectory(at: out.deletingLastPathComponent(), withIntermediateDirectories: true)
      try? FileManager.default.removeItem(at: tmp)
      let settings: [String: Any] = [
        AVFormatIDKey: kAudioFormatLinearPCM,
        AVSampleRateKey: rate,
        AVNumberOfChannelsKey: 1,
        AVLinearPCMBitDepthKey: 16,
        AVLinearPCMIsFloatKey: false,
        AVLinearPCMIsBigEndianKey: false,
        AVLinearPCMIsNonInterleaved: false,
      ]
      try write(sound, to: tmp, settings: settings)
      try? FileManager.default.removeItem(at: out)
      try FileManager.default.moveItem(at: tmp, to: out)
      return true
    } catch {
      NSLog("adhan sound failed: \(error)")
      try? FileManager.default.removeItem(at: tmp)
      return false
    }
  }

  /// In its own scope, so the file is closed (and flushed) before it is moved into place.
  private static func write(_ buffer: AVAudioPCMBuffer, to url: URL, settings: [String: Any]) throws {
    let file = try AVAudioFile(forWriting: url, settings: settings, commonFormat: .pcmFormatFloat32, interleaved: false)
    try file.write(from: buffer)
  }
}

/// The iPhone side of «sadaqa/widget» (lib/services/home_widget.dart, lib/services/player.dart): the app
/// hands over the prayer times and what plays, as JSON text, for the home-screen widgets (ios/GharsWidget),
/// which read them from the App Group they share with the app.
final class WidgetPlugin: NSObject, FlutterPlugin {
  static let group = "group.com.sadaqa.ghars"

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "sadaqa/widget", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(WidgetPlugin(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let key: String
    switch call.method {
    case "update": key = "widgetData"
    case "playing": key = "nowPlaying"
    default:
      result(FlutterMethodNotImplemented)
      return
    }
    let defaults = UserDefaults(suiteName: WidgetPlugin.group)
    if let json = call.arguments as? String {
      defaults?.set(json, forKey: key)
    } else {
      defaults?.removeObject(forKey: key)
    }
    if #available(iOS 14.0, *) {
      WidgetCenter.shared.reloadTimelines(ofKind: key == "widgetData" ? "GharsPrayer" : "GharsPlaying")
    }
    result(nil)
  }
}
