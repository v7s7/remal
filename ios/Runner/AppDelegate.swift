import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var sounds: SoundBank?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    sounds = SoundBank(engineBridge.applicationRegistrar.messenger())
  }
}

/// The sounds of the game (`lib/app/voices_phone.dart`). All lie in memory and all voices run from the start,
/// so a sound begins with the next piece the loudspeaker asks for. Everything happens on one queue of its own.
final class SoundBank {
  private let queue = DispatchQueue(label: "rimal.sounds", qos: .userInteractive)
  private let engine = AVAudioEngine()
  private let format = AVAudioFormat(standardFormatWithSampleRate: 32000, channels: 1)!
  private var voices: [AVAudioPlayerNode] = []
  private var sounds: [String: AVAudioPCMBuffer] = [:]
  private var away = false

  init(_ messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "rimal/sounds", binaryMessenger: messenger).setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(nil) }
      switch call.method {
      case "play":
        if let a = call.arguments as? [Any], a.count == 3, let name = a[0] as? String, let voice = a[1] as? Int, let volume = a[2] as? Double {
          let asked = DispatchTime.now()
          self.queue.async {
            // while the engine had to start: better not heard than heard late
            if DispatchTime.now() < asked + 0.08 { self.play(name, voice, Float(volume)) }
          }
        }
        result(nil)
      case "load":
        let name = call.arguments as? String ?? ""
        self.queue.async {
          let ok = self.load(name)
          DispatchQueue.main.async { result(ok ? nil : FlutterError(code: "sound", message: name, details: nil)) }
        }
      case "wake":
        let count = call.arguments as? Int ?? 0
        self.queue.async {
          self.wake(count)
          DispatchQueue.main.async { result(nil) }
        }
      default: result(FlutterMethodNotImplemented)
      }
    }
  }

  private func wake(_ count: Int) {
    guard voices.isEmpty else { return }
    let session = AVAudioSession.sharedInstance()
    // the silent switch is respected, and the player's own music keeps playing
    try? session.setCategory(.ambient)
    try? session.setPreferredIOBufferDuration(0.01)
    for _ in 0..<count {
      let v = AVAudioPlayerNode()
      engine.attach(v)
      engine.connect(v, to: engine.mainMixerNode, format: format)
      voices.append(v)
    }
    run()
    // headphones come or go, a call ends, the game is opened again: each of them may have stopped it
    let center = NotificationCenter.default
    center.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil) { [weak self] _ in self?.again() }
    center.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: nil) { [weak self] _ in self?.again() }
    center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: nil) { [weak self] _ in
      self?.queue.async { self?.away = false; self?.run() }
    }
    center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: nil) { [weak self] _ in
      self?.queue.async { self?.away = true; self?.engine.stop() }
    }
  }

  private func again() { queue.async { self.run() } }

  /// Starts what stands still. A voice may only begin while the engine runs.
  private func run() {
    guard !away, !voices.isEmpty else { return }
    if !engine.isRunning {
      try? AVAudioSession.sharedInstance().setActive(true)
      for v in voices { v.stop() }
      do { try engine.start() } catch { return }
    }
    for v in voices where engine.isRunning && !v.isPlaying { v.play() }
  }

  private func load(_ name: String) -> Bool {
    if sounds[name] != nil { return true }
    guard let path = Bundle.main.path(forResource: FlutterDartProject.lookupKey(forAsset: name), ofType: nil),
      let file = try? AVAudioFile(forReading: URL(fileURLWithPath: path)), file.processingFormat == format,
      let sound = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(file.length)),
      (try? file.read(into: sound)) != nil
    else { return false }
    sounds[name] = sound
    return true
  }

  private func play(_ name: String, _ voice: Int, _ volume: Float) {
    guard let sound = sounds[name], voices.indices.contains(voice) else { return }
    if !engine.isRunning { return run() }
    let v = voices[voice]
    guard engine.isRunning, v.isPlaying else { return }
    v.volume = volume
    v.scheduleBuffer(sound, at: nil, options: .interrupts)
  }
}
