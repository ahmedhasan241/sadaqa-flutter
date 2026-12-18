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
    case "noBackup":
      // Saved recitations can always be downloaded again, so iCloud backups skip them (v1.62).
      var url = URL(fileURLWithPath: args["path"] as? String ?? "")
      var values = URLResourceValues()
      values.isExcludedFromBackup = true
      result((try? url.setResourceValues(values)) != nil)
    case "makeSound":
      guard let src = args["src"] as? String, let dst = args["dst"] as? String else {
        result(false)
        return
      }
      let seconds = (args["seconds"] as? NSNumber)?.doubleValue ?? 29
      let gain = (args["gain"] as? NSNumber)?.floatValue ?? 0.5
      let fade = (args["fade"] as? NSNumber)?.doubleValue ?? 2
      // bundle:NAME is one of the app's own sounds (NAME.caf): a quieter copy of it (v1.64).
      let path = src.hasPrefix("bundle:") ? Bundle.main.url(forResource: String(src.dropFirst(7)), withExtension: "caf")?.path : src
      guard let from = path else {
        result(false)
        return
      }
      DispatchQueue.global(qos: .userInitiated).async {
        let ok = AdhanPlugin.makeSound(src: from, dst: dst, seconds: seconds, gain: gain, fadeSeconds: fade)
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
  private static func makeSound(src: String, dst: String, seconds: Double, gain: Float, fadeSeconds: Double) -> Bool {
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
      let fade = max(1, min(n, Int(rate * fadeSeconds)))
      for i in 0..<n {
        var v: Float = 0
        for c in 0..<channels { v += data[c][i] }
        // The adhan: half as loud as the recording (v1.63), people found it too loud.
        v = v / Float(channels) * gain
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
/// for as long as its ayah is recited, written by one AVAssetWriter as H.264 with the recitations as AAC
/// (each MP3 decoded to PCM and laid at its slide's start). A slide without a recitation shows for its time.
final class AyahVideoPlugin: NSObject, FlutterPlugin {
  private let channel: FlutterMethodChannel
  private var cancelled = false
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
    try? fm.removeItem(at: outURL)

    // 1. How long each slide stays: its recitation and a breath after it, or its given time.
    let gap = CMTime(value: 3, timescale: 10)
    var ends: [CMTime] = []
    var at = CMTime.zero
    for s in segments {
      if let a = s.audio {
        let asset = AVURLAsset(url: URL(fileURLWithPath: a), options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
        guard let t = asset.tracks(withMediaType: .audio).first else { throw Failure.failed("no audio in \(a)") }
        at = CMTimeAdd(at, CMTimeAdd(t.timeRange.duration, gap))
      } else {
        at = CMTimeAdd(at, CMTime(value: CMTimeValue(max(s.ms, 500)), timescale: 1000))
      }
      ends.append(at)
    }
    let end = at
    let totalFrames = max(CMTimeGetSeconds(end) * Double(fps), 1)
    progress(0.05)

    // 2. One writer for the picture and the sound. (The sound used to be laid in afterwards with an
    // AVMutableComposition and an AVAssetExportSession, which failed on iOS 26 with -11800/-12780
    // whenever there was a recitation, v1.60.2.)
    let writer = try AVAssetWriter(outputURL: outURL, fileType: .mp4)
    writer.shouldOptimizeForNetworkUse = true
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
    // BGRA buffers from the writer's own pool (IOSurface-backed): what the iPhone's encoder takes as they are.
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

    var sound: (input: AVAssetWriterInput, feed: RecitationFeed)?
    if segments.contains(where: { $0.audio != nil }) {
      var layout = AudioChannelLayout()
      layout.mChannelLayoutTag = kAudioChannelLayoutTag_Stereo
      let a = AVAssetWriterInput(mediaType: .audio, outputSettings: [
        AVFormatIDKey: kAudioFormatMPEG4AAC,
        AVSampleRateKey: RecitationFeed.rate,
        AVNumberOfChannelsKey: 2,
        AVEncoderBitRateKey: 128_000,
        AVChannelLayoutKey: withUnsafeBytes(of: &layout) { Data($0) },
      ])
      a.expectsMediaDataInRealTime = false
      guard writer.canAdd(a) else { throw Failure.failed("audio input") }
      writer.add(a)
      sound = (a, try RecitationFeed(files: segments.map { $0.audio }, ends: ends))
    }
    guard writer.startWriting() else { throw writer.error ?? Failure.failed("writer") }
    writer.startSession(atSourceTime: .zero)

    // 3. Both are fed on their own queues: the writer interleaves them, so it waits for the one
    // that is behind.
    let outcome = Outcome()
    let group = DispatchGroup()
    let pictureQueue = DispatchQueue(label: "ayah-video.picture")
    let soundQueue = DispatchQueue(label: "ayah-video.sound")
    let slides = SlideFeed(images: segments.map { $0.image }, ends: ends, fps: fps, width: width, height: height)
    group.enter()
    input.requestMediaDataWhenReady(on: pictureQueue) { [weak self] in
      while !slides.done && input.isReadyForMoreMediaData {
        if outcome.stopped || self?.cancelled != false {
          slides.done = true
          group.leave()
          return
        }
        do {
          guard let (buffer, t) = try slides.next(pool: adaptor.pixelBufferPool) else {
            slides.done = true
            input.markAsFinished()
            group.leave()
            return
          }
          if !adaptor.append(buffer, withPresentationTime: t) {
            outcome.fail(writer.error ?? Failure.failed("picture, writer \(writer.status.rawValue)"))
            slides.done = true
            group.leave()
            return
          }
          self?.progress(0.05 + 0.9 * Double(slides.frame) / totalFrames)
        } catch {
          outcome.fail(error)
          slides.done = true
          group.leave()
          return
        }
      }
    }
    if let (audioInput, feed) = sound {
      group.enter()
      audioInput.requestMediaDataWhenReady(on: soundQueue) { [weak self] in
        while !feed.done && audioInput.isReadyForMoreMediaData {
          if outcome.stopped || self?.cancelled != false {
            feed.done = true
            group.leave()
            return
          }
          do {
            guard let buffer = try feed.next() else {
              feed.done = true
              audioInput.markAsFinished()
              group.leave()
              return
            }
            if !audioInput.append(buffer) {
              outcome.fail(writer.error ?? Failure.failed("sound, writer \(writer.status.rawValue)"))
              feed.done = true
              group.leave()
              return
            }
          } catch {
            outcome.fail(error)
            feed.done = true
            group.leave()
            return
          }
        }
      }
    }
    while group.wait(timeout: .now() + 0.25) == .timedOut {
      if cancelled { outcome.stop() }
      if writer.status == .failed { outcome.fail(writer.error ?? Failure.failed("writer failed")) }
      if outcome.stopped { break }
    }
    if outcome.stopped || cancelled {
      outcome.stop()
      // A feeding block still running sees the stop before the writer goes.
      pictureQueue.sync {}
      soundQueue.sync {}
      writer.cancelWriting()
      try? fm.removeItem(at: outURL)
      if cancelled { throw Failure.cancelled }
      throw outcome.error ?? Failure.failed("stopped")
    }
    writer.endSession(atSourceTime: end)
    let written = DispatchSemaphore(value: 0)
    writer.finishWriting { written.signal() }
    written.wait()
    guard writer.status == .completed else { throw writer.error ?? Failure.failed("finish \(writer.status.rawValue)") }
    progress(1)
  }

  /// The PNG slide at [path] drawn into a 32-bit BGRA buffer of the video's size, from the writer's
  /// pool when it has one.
  static func pixelBuffer(_ path: String, width: Int, height: Int, pool: CVPixelBufferPool?) -> CVPixelBuffer? {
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

/// Whether the video's feeding stopped, and the first failure, from any queue.
private final class Outcome: @unchecked Sendable {
  private let lock = NSLock()
  private var isStopped = false
  private var firstError: Error?

  var stopped: Bool {
    lock.lock()
    defer { lock.unlock() }
    return isStopped
  }

  var error: Error? {
    lock.lock()
    defer { lock.unlock() }
    return firstError
  }

  func stop() {
    lock.lock()
    isStopped = true
    lock.unlock()
  }

  func fail(_ e: Error) {
    lock.lock()
    if firstError == nil { firstError = e }
    isStopped = true
    lock.unlock()
  }
}

/// The picture: each slide's frame, repeated at [fps] until the slide's end. Used on one queue only.
private final class SlideFeed: @unchecked Sendable {
  private let images: [String]
  private let ends: [CMTime]
  private let fps: Int32
  private let width: Int
  private let height: Int
  private var slide = 0
  private var buffer: CVPixelBuffer?
  private(set) var frame: Int64 = 0
  var done = false

  init(images: [String], ends: [CMTime], fps: Int32, width: Int, height: Int) {
    self.images = images
    self.ends = ends
    self.fps = fps
    self.width = width
    self.height = height
  }

  /// The next frame and its time, or nil after the last slide.
  func next(pool: CVPixelBufferPool?) throws -> (CVPixelBuffer, CMTime)? {
    let t = CMTime(value: frame, timescale: fps)
    while slide < ends.count && CMTimeCompare(t, ends[slide]) >= 0 {
      slide += 1
      buffer = nil
    }
    if slide >= ends.count { return nil }
    if buffer == nil {
      buffer = AyahVideoPlugin.pixelBuffer(images[slide], width: width, height: height, pool: pool)
    }
    guard let b = buffer else { throw AyahVideoPlugin.Failure.failed("slide \(slide)") }
    frame += 1
    return (b, t)
  }
}

/// The sound: each slide's recitation decoded to 16-bit stereo PCM at 44.1 kHz and laid at the slide's
/// start, then silence until the slide ends (or the slide's time in silence when it has no recitation).
/// Used on one queue only.
private final class RecitationFeed: @unchecked Sendable {
  static let rate: Double = 44100
  private let files: [String?]
  private let ends: [Int64]
  private let format: CMAudioFormatDescription
  private var slide = 0
  private var pos: Int64 = 0
  private var reader: AVAssetReader?
  private var output: AVAssetReaderTrackOutput?
  private var recited = false
  var done = false

  init(files: [String?], ends: [CMTime]) throws {
    self.files = files
    self.ends = ends.map { CMTimeConvertScale($0, timescale: CMTimeScale(RecitationFeed.rate), method: .roundHalfAwayFromZero).value }
    var asbd = AudioStreamBasicDescription(
      mSampleRate: RecitationFeed.rate, mFormatID: kAudioFormatLinearPCM,
      mFormatFlags: kLinearPCMFormatFlagIsSignedInteger | kLinearPCMFormatFlagIsPacked,
      mBytesPerPacket: 4, mFramesPerPacket: 1, mBytesPerFrame: 4, mChannelsPerFrame: 2, mBitsPerChannel: 16, mReserved: 0
    )
    var made: CMAudioFormatDescription?
    let st = CMAudioFormatDescriptionCreate(
      allocator: kCFAllocatorDefault, asbd: &asbd, layoutSize: 0, layout: nil,
      magicCookieSize: 0, magicCookie: nil, extensions: nil, formatDescriptionOut: &made
    )
    guard st == noErr, let f = made else { throw AyahVideoPlugin.Failure.failed("audio format \(st)") }
    format = f
  }

  /// The next stretch of sound, or nil at the end of the last slide.
  func next() throws -> CMSampleBuffer? {
    while slide < ends.count {
      let end = ends[slide]
      if pos >= end {
        close()
        slide += 1
        recited = false
        continue
      }
      if !recited, let file = files[slide] {
        if reader == nil { try open(file) }
        if let out = output, let sb = out.copyNextSampleBuffer() {
          if let made = try copy(sb, limit: end - pos) { return made }
          continue
        }
        if reader?.status == .failed { throw reader?.error ?? AyahVideoPlugin.Failure.failed("reading \(file)") }
        recited = true
        close()
      }
      // Silence until the slide ends, a tenth of a second at a time.
      let n = Int(min(4410, end - pos))
      return try buffer(Data(count: n * 4), frames: n)
    }
    return nil
  }

  private func open(_ file: String) throws {
    let asset = AVURLAsset(url: URL(fileURLWithPath: file))
    guard let track = asset.tracks(withMediaType: .audio).first else { throw AyahVideoPlugin.Failure.failed("no audio in \(file)") }
    let r = try AVAssetReader(asset: asset)
    let o = AVAssetReaderTrackOutput(track: track, outputSettings: [
      AVFormatIDKey: kAudioFormatLinearPCM,
      AVSampleRateKey: RecitationFeed.rate,
      AVLinearPCMBitDepthKey: 16,
      AVLinearPCMIsFloatKey: false,
      AVLinearPCMIsBigEndianKey: false,
      AVLinearPCMIsNonInterleaved: false,
    ])
    o.alwaysCopiesSampleData = false
    guard r.canAdd(o) else { throw AyahVideoPlugin.Failure.failed("reader output for \(file)") }
    r.add(o)
    guard r.startReading() else { throw r.error ?? AyahVideoPlugin.Failure.failed("reading \(file)") }
    reader = r
    output = o
  }

  private func close() {
    if reader?.status == .reading { reader?.cancelReading() }
    reader = nil
    output = nil
  }

  /// A decoded buffer as 16-bit stereo, at most [limit] frames of it (mono is doubled).
  private func copy(_ sb: CMSampleBuffer, limit: Int64) throws -> CMSampleBuffer? {
    guard let block = CMSampleBufferGetDataBuffer(sb),
          let fd = CMSampleBufferGetFormatDescription(sb),
          let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(fd)?.pointee else { return nil }
    let channels = Int(asbd.mChannelsPerFrame)
    guard asbd.mBitsPerChannel == 16, channels > 0, abs(asbd.mSampleRate - RecitationFeed.rate) < 1 else {
      throw AyahVideoPlugin.Failure.failed("decoded as \(asbd.mSampleRate) Hz, \(channels) ch, \(asbd.mBitsPerChannel) bit")
    }
    let frames = Int(min(Int64(CMSampleBufferGetNumSamples(sb)), limit))
    if frames <= 0 { return nil }
    var data = Data(count: frames * 4)
    if channels == 2 {
      let st = data.withUnsafeMutableBytes { CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: frames * 4, destination: $0.baseAddress!) }
      guard st == kCMBlockBufferNoErr else { throw AyahVideoPlugin.Failure.failed("pcm copy \(st)") }
    } else {
      var src = [Int16](repeating: 0, count: frames * channels)
      let st = src.withUnsafeMutableBytes { CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: frames * channels * 2, destination: $0.baseAddress!) }
      guard st == kCMBlockBufferNoErr else { throw AyahVideoPlugin.Failure.failed("pcm copy \(st)") }
      data.withUnsafeMutableBytes { raw in
        let dst = raw.bindMemory(to: Int16.self)
        for f in 0..<frames {
          let l = src[f * channels]
          dst[f * 2] = l
          dst[f * 2 + 1] = channels > 1 ? src[f * channels + 1] : l
        }
      }
    }
    return try buffer(data, frames: frames)
  }

  /// [frames] of 16-bit stereo PCM in [data], at the current position.
  private func buffer(_ data: Data, frames: Int) throws -> CMSampleBuffer {
    var block: CMBlockBuffer?
    var st = CMBlockBufferCreateWithMemoryBlock(
      allocator: kCFAllocatorDefault, memoryBlock: nil, blockLength: data.count, blockAllocator: kCFAllocatorDefault,
      customBlockSource: nil, offsetToData: 0, dataLength: data.count, flags: kCMBlockBufferAssureMemoryNowFlag, blockBufferOut: &block
    )
    guard st == kCMBlockBufferNoErr, let b = block else { throw AyahVideoPlugin.Failure.failed("audio block \(st)") }
    st = data.withUnsafeBytes { CMBlockBufferReplaceDataBytes(with: $0.baseAddress!, blockBuffer: b, offsetIntoDestination: 0, dataLength: data.count) }
    guard st == kCMBlockBufferNoErr else { throw AyahVideoPlugin.Failure.failed("audio bytes \(st)") }
    var made: CMSampleBuffer?
    let st2 = CMAudioSampleBufferCreateReadyWithPacketDescriptions(
      allocator: kCFAllocatorDefault, dataBuffer: b, formatDescription: format, sampleCount: frames,
      presentationTimeStamp: CMTime(value: pos, timescale: CMTimeScale(RecitationFeed.rate)), packetDescriptions: nil, sampleBufferOut: &made
    )
    guard st2 == noErr, let sb = made else { throw AyahVideoPlugin.Failure.failed("audio buffer \(st2)") }
    pos += Int64(frames)
    return sb
  }
}
