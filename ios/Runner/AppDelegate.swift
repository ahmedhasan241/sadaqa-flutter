import AVFoundation
import Flutter
import UIKit
import UserNotifications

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
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AyahVideoPlugin") {
      AyahVideoPlugin.register(with: registrar)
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

/// The iPhone side of «sadaqa/video» (lib/services/ayah_clip.dart, «مقطع من القرآن»): still slides, each shown
/// for as long as its ayah is recited, written as H.264 by AVAssetWriter, then joined with the recitations by
/// AVAssetExportSession into one MP4 (the MP3s become AAC). A slide without a recitation shows for its time.
final class AyahVideoPlugin: NSObject, FlutterPlugin {
  private let channel: FlutterMethodChannel
  private var cancelled = false
  private var export: AVAssetExportSession?
  private var shown = -1

  struct Segment {
    let image: String
    let audio: String?
    let ms: Int
  }

  enum Failure: Error {
    case cancelled
    case failed(String)
  }

  init(channel: FlutterMethodChannel) {
    self.channel = channel
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "sadaqa/video", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(AyahVideoPlugin(channel: channel), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "make":
      let args = call.arguments as? [String: Any] ?? [:]
      let raw = args["segments"] as? [[String: Any]] ?? []
      let segments = raw.compactMap { d -> Segment? in
        guard let image = d["image"] as? String else { return nil }
        return Segment(image: image, audio: d["audio"] as? String, ms: (d["ms"] as? NSNumber)?.intValue ?? 0)
      }
      guard let out = args["out"] as? String, !segments.isEmpty else {
        result(FlutterError(code: "video", message: "no slides", details: nil))
        return
      }
      let width = (args["width"] as? NSNumber)?.intValue ?? 1080
      let height = (args["height"] as? NSNumber)?.intValue ?? 1920
      let fps = (args["fps"] as? NSNumber)?.int32Value ?? 15
      cancelled = false
      DispatchQueue.global(qos: .userInitiated).async {
        do {
          try self.make(segments, out: out, width: width, height: height, fps: fps)
          DispatchQueue.main.async { result(out) }
        } catch Failure.cancelled {
          DispatchQueue.main.async { result(FlutterError(code: "cancelled", message: nil, details: nil)) }
        } catch {
          DispatchQueue.main.async { result(FlutterError(code: "video", message: "\(error)", details: nil)) }
        }
      }
    case "cancel":
      cancelled = true
      export?.cancelExport()
      result(true)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// Every whole per cent at most.
  private func progress(_ f: Double) {
    let pc = Int(max(0, min(1, f)) * 100)
    if pc == shown { return }
    shown = pc
    DispatchQueue.main.async { self.channel.invokeMethod("progress", arguments: Double(pc) / 100) }
  }

  private func make(_ segments: [Segment], out: String, width: Int, height: Int, fps: Int32) throws {
    shown = -1
    let fm = FileManager.default
    let outURL = URL(fileURLWithPath: out)
    let videoURL = URL(fileURLWithPath: out + ".video.mp4")
    try? fm.removeItem(at: outURL)
    try? fm.removeItem(at: videoURL)
    defer { try? fm.removeItem(at: videoURL) }

    // 1. How long each slide stays: its recitation and a breath after it, or its given time.
    let gap = CMTime(value: 3, timescale: 10)
    var tracks: [AVAssetTrack?] = []
    var durations: [CMTime] = []
    for s in segments {
      if let a = s.audio {
        let asset = AVURLAsset(url: URL(fileURLWithPath: a), options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
        guard let t = asset.tracks(withMediaType: .audio).first else { throw Failure.failed("no audio in \(a)") }
        tracks.append(t)
        durations.append(CMTimeAdd(t.timeRange.duration, gap))
      } else {
        tracks.append(nil)
        durations.append(CMTime(value: CMTimeValue(max(s.ms, 500)), timescale: 1000))
      }
    }
    progress(0.05)

    // 2. The picture: each slide repeated at [fps] for its time.
    let writer = try AVAssetWriter(outputURL: videoURL, fileType: .mp4)
    let settings: [String: Any] = [
      AVVideoCodecKey: AVVideoCodecType.h264,
      AVVideoWidthKey: width,
      AVVideoHeightKey: height,
      AVVideoCompressionPropertiesKey: [
        AVVideoAverageBitRateKey: width * height > 1_500_000 ? 3_000_000 : 2_000_000,
        AVVideoMaxKeyFrameIntervalKey: Int(fps) * 2,
      ],
    ]
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
    input.expectsMediaDataInRealTime = false
    // BGRA buffers from the writer's own pool (IOSurface-backed): what the iPhone's hardware encoder
    // takes as they are. Hand-made 32ARGB buffers worked in tests and failed on phones (v1.60.2).
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
      kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
      kCVPixelBufferWidthKey as String: width,
      kCVPixelBufferHeightKey as String: height,
      kCVPixelBufferIOSurfacePropertiesKey as String: [String: Any](),
      kCVPixelBufferCGImageCompatibilityKey as String: true,
      kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
    ])
    guard writer.canAdd(input) else { throw Failure.failed("video input") }
    writer.add(input)
    guard writer.startWriting() else { throw writer.error ?? Failure.failed("writer") }
    writer.startSession(atSourceTime: .zero)
    let total = max(CMTimeGetSeconds(durations.reduce(CMTime.zero, CMTimeAdd)), 0.1)
    var frame: Int64 = 0
    var end = CMTime.zero
    for (i, s) in segments.enumerated() {
      end = CMTimeAdd(end, durations[i])
      guard let buffer = pixelBuffer(s.image, width: width, height: height, pool: adaptor.pixelBufferPool) else {
        writer.cancelWriting()
        throw Failure.failed("slide \(i)")
      }
      while CMTimeCompare(CMTime(value: frame, timescale: fps), end) < 0 {
        while !input.isReadyForMoreMediaData {
          if cancelled { break }
          Thread.sleep(forTimeInterval: 0.005)
        }
        if cancelled {
          writer.cancelWriting()
          throw Failure.cancelled
        }
        if !adaptor.append(buffer, withPresentationTime: CMTime(value: frame, timescale: fps)) {
          let why = writer.error ?? Failure.failed("append \(writer.status.rawValue)")
          writer.cancelWriting()
          throw why
        }
        frame += 1
        progress(0.05 + 0.6 * Double(frame) / Double(fps) / total)
      }
    }
    input.markAsFinished()
    writer.endSession(atSourceTime: end)
    let written = DispatchSemaphore(value: 0)
    writer.finishWriting { written.signal() }
    written.wait()
    guard writer.status == .completed else { throw writer.error ?? Failure.failed("finish") }

    // 3. The sound: each recitation at its slide's start, silence between, then both into one MP4.
    let comp = AVMutableComposition()
    let video = AVURLAsset(url: videoURL)
    guard let src = video.tracks(withMediaType: .video).first,
          let vTrack = comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)
    else { throw Failure.failed("video track") }
    try vTrack.insertTimeRange(src.timeRange, of: src, at: .zero)
    if tracks.contains(where: { $0 != nil }),
       let aTrack = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
      var at = CMTime.zero
      var filled = CMTime.zero
      for (i, t) in tracks.enumerated() {
        if let t = t {
          if CMTimeCompare(at, filled) > 0 {
            aTrack.insertEmptyTimeRange(CMTimeRange(start: filled, duration: CMTimeSubtract(at, filled)))
          }
          try aTrack.insertTimeRange(t.timeRange, of: t, at: at)
          filled = CMTimeAdd(at, t.timeRange.duration)
        }
        at = CMTimeAdd(at, durations[i])
      }
    }
    if cancelled { throw Failure.cancelled }
    guard let ex = AVAssetExportSession(asset: comp, presetName: AVAssetExportPresetHighestQuality) else { throw Failure.failed("export") }
    ex.outputURL = outURL
    ex.outputFileType = .mp4
    ex.shouldOptimizeForNetworkUse = true
    export = ex
    let exported = DispatchSemaphore(value: 0)
    ex.exportAsynchronously { exported.signal() }
    while exported.wait(timeout: .now() + 0.25) == .timedOut {
      progress(0.65 + 0.35 * Double(ex.progress))
    }
    export = nil
    if cancelled || ex.status == .cancelled { throw Failure.cancelled }
    guard ex.status == .completed else { throw ex.error ?? Failure.failed("export \(ex.status.rawValue)") }
    progress(1)
  }

  /// The PNG slide at [path] drawn into a 32-bit BGRA buffer of the video's size, from the writer's
  /// pool when it has one.
  private func pixelBuffer(_ path: String, width: Int, height: Int, pool: CVPixelBufferPool?) -> CVPixelBuffer? {
    guard let image = UIImage(contentsOfFile: path)?.cgImage else { return nil }
    var made: CVPixelBuffer?
    if let pool = pool {
      CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &made)
    }
    if made == nil {
      let attrs: [String: Any] = [
        kCVPixelBufferIOSurfacePropertiesKey as String: [String: Any](),
        kCVPixelBufferCGImageCompatibilityKey as String: true,
        kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
      ]
      guard CVPixelBufferCreate(kCFAllocatorDefault, width, height, kCVPixelFormatType_32BGRA, attrs as CFDictionary, &made) == kCVReturnSuccess else { return nil }
    }
    guard let buffer = made else { return nil }
    CVPixelBufferLockBaseAddress(buffer, [])
    defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
    guard let ctx = CGContext(
      data: CVPixelBufferGetBaseAddress(buffer), width: width, height: height, bitsPerComponent: 8,
      bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: CGColorSpaceCreateDeviceRGB(),
      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
    ) else { return nil }
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    return buffer
  }
}
