import AVFoundation
import Flutter
import UIKit

/// Flutter (lib/native.dart) мен iOS арасындағы көпір
enum AttChannel {
  static func register(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "berik/att", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      let args = call.arguments as? [String: Any] ?? [:]
      switch call.method {
      case "face":
        guard let top = topController() else { return result(FlutterError(code: "no_camera", message: nil, details: nil)) }
        let camera = FaceCamera(enroll: args["enroll"] as? Bool ?? false, lang: args["lang"] as? String ?? "kz") { answer in
          switch answer {
          case .success(let data): result(data)
          case .failure(let error): result(FlutterError(code: error.code, message: nil, details: nil))
          }
        }
        camera.modalPresentationStyle = .fullScreen
        top.present(camera, animated: true)
      case "locate":
        GeoMon.shared.locate { answer in
          switch answer {
          case .success(let data): result(data)
          case .failure(let error): result(FlutterError(code: error.code, message: nil, details: nil))
          }
        }
      case "config":
        GeoMon.shared.config(args)
        result(GeoMon.shared.permission)
      case "askAlways":
        GeoMon.shared.askAlways { result(GeoMon.shared.permission) }
      case "openSettings":
        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        result([String: Any]())
      case "glass":
        if #available(iOS 26.0, *) { result(["on": true]) } else { result(["on": false]) }
      case "look":
        let mode = args["mode"] as? String
        let style: UIUserInterfaceStyle = mode == "dark" ? .dark : mode == "light" ? .light : .unspecified
        for scene in UIApplication.shared.connectedScenes {
          (scene as? UIWindowScene)?.windows.forEach { $0.overrideUserInterfaceStyle = style }
        }
        result([String: Any]())
      case "music":
        if let file = args["file"] as? String {
          Calm.shared.play(file, at: args["at"] as? Double ?? 0, volume: Float(args["volume"] as? Double ?? 0))
        } else {
          Calm.shared.stop()
        }
        result([String: Any]())
      case "clear":
        GeoMon.shared.clear()
        result([String: Any]())
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private static func topController() -> UIViewController? {
    let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap { $0.windows }
    var top = (windows.first { $0.isKeyWindow } ?? windows.first)?.rootViewController
    while let next = top?.presentedViewController { top = next }
    return top
  }
}

/// Flutter-ге код болып баратын қате (мәтіні lib/t.dart ішінде)
struct AttError: Error {
  let code: String
}

/// Бастау бетінің тынық әуені. Дыбыссыз режимде (бүйірдегі түйме) үнсіз, адамның өз музыкасы ойнап тұрса, оған кедергі жасамайды
final class Calm {
  static let shared = Calm()
  private var engine: AVAudioEngine?
  private var node: AVAudioPlayerNode?
  private var fade: Timer?
  private var wanted: (file: String, volume: Float)?
  /// Кеш келген жауап жаңа бұйрықты бұзбасын
  private var turn = 0

  private init() {
    let center = NotificationCenter.default
    center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in self?.drop() }
    center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
      guard let self = self, let w = self.wanted, self.engine?.isRunning != true else { return }
      self.play(w.file, at: 0, volume: w.volume)
    }
  }

  func play(_ file: String, at: Double, volume: Float) {
    turn += 1
    let mine = turn
    wanted = (file, volume)
    drop()
    let session = AVAudioSession.sharedInstance()
    if session.secondaryAudioShouldBeSilencedHint { return }
    let key = FlutterDartProject.lookupKey(forAsset: file)
    guard let path = Bundle.main.path(forResource: key, ofType: nil) else { return }
    let began = Date()
    DispatchQueue.global(qos: .userInitiated).async {
      // Файл: 1 секунд кіріспе, 44 секунд айналым, 1 секунд соңы. Тек айналымы алынады, жігі білінбейді
      guard let source = try? AVAudioFile(forReading: URL(fileURLWithPath: path)) else { return }
      let format = source.processingFormat, rate = format.sampleRate
      let length = AVAudioFrameCount(44 * rate)
      source.framePosition = AVAudioFramePosition(rate)
      guard let loop = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: length), (try? source.read(into: loop, frameCount: length)) != nil else { return }
      DispatchQueue.main.async {
        guard self.turn == mine, self.wanted != nil, UIApplication.shared.applicationState != .background else { return }
        let from = (at + Date().timeIntervalSince(began)).truncatingRemainder(dividingBy: 44)
        self.begin(loop, from: AVAudioFrameCount(max(0, from) * rate), volume: volume)
      }
    }
  }

  private func begin(_ loop: AVAudioPCMBuffer, from: AVAudioFrameCount, volume: Float) {
    let session = AVAudioSession.sharedInstance()
    try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
    try? session.setActive(true)
    let engine = AVAudioEngine(), node = AVAudioPlayerNode()
    engine.attach(node)
    engine.connect(node, to: engine.mainMixerNode, format: loop.format)
    engine.mainMixerNode.outputVolume = 0
    guard (try? engine.start()) != nil else { return }
    if from < loop.frameLength, let head = Calm.tail(loop, from: from) { node.scheduleBuffer(head, at: nil, options: []) }
    node.scheduleBuffer(loop, at: nil, options: [.loops])
    node.play()
    self.engine = engine
    self.node = node
    ramp(to: volume, over: 3)
  }

  /// Айналымның [from] кадрынан соңына дейінгі бөлігі
  private static func tail(_ loop: AVAudioPCMBuffer, from: AVAudioFrameCount) -> AVAudioPCMBuffer? {
    let count = loop.frameLength - from
    guard let out = AVAudioPCMBuffer(pcmFormat: loop.format, frameCapacity: count), let a = loop.floatChannelData, let b = out.floatChannelData else { return nil }
    out.frameLength = count
    for channel in 0..<Int(loop.format.channelCount) {
      b[channel].update(from: a[channel] + Int(from), count: Int(count))
    }
    return out
  }

  func stop() {
    turn += 1
    wanted = nil
    ramp(to: 0, over: 2.5) { [weak self] in self?.drop() }
  }

  private func ramp(to target: Float, over seconds: Double, done: (() -> Void)? = nil) {
    fade?.invalidate()
    guard let mixer = engine?.mainMixerNode else { done?(); return }
    let start = mixer.outputVolume, began = Date()
    fade = Timer.scheduledTimer(withTimeInterval: 0.03, repeats: true) { timer in
      let x = Float(min(1, Date().timeIntervalSince(began) / seconds))
      mixer.outputVolume = start + (target - start) * x * x * (3 - 2 * x)
      if x >= 1 {
        timer.invalidate()
        done?()
      }
    }
  }

  private func drop() {
    fade?.invalidate()
    fade = nil
    node?.stop()
    engine?.stop()
    node = nil
    engine = nil
  }
}
