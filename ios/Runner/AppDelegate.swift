import AVFoundation
import Flutter
import ImageIO
import Speech
import UIKit
import Vision

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let speech = SpeechInput()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "OfflineOcr") else {
      return
    }
    let channel = FlutterMethodChannel(
      name: "halal_ingredient_checker/ocr", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      guard call.method == "recognize" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let args = call.arguments as? [String: Any], let path = args["path"] as? String else {
        result(FlutterError(code: "bad_args", message: "path is required", details: nil))
        return
      }
      OfflineOcr.recognize(path: path, result: result)
    }
    FlutterMethodChannel(
      name: "halal_ingredient_checker/speech", binaryMessenger: registrar.messenger()
    ).setMethodCallHandler { [speech] call, result in speech.handle(call, result) }
  }
}

/// Reads text with Apple's Vision framework, which runs on the device.
enum OfflineOcr {
  static func recognize(path: String, result: @escaping FlutterResult) {
    DispatchQueue.global(qos: .userInitiated).async {
      let request = VNRecognizeTextRequest()
      request.recognitionLevel = .accurate
      request.recognitionLanguages = ["en-US"]
      request.usesLanguageCorrection = true
      let outcome: Any?
      do {
        let url = URL(fileURLWithPath: path)
        let photo = try PhotoInfo(url)
        try VNImageRequestHandler(url: url, orientation: photo.orientation, options: [:])
          .perform([request])
        outcome = [[
          "width": photo.width,
          "height": photo.height,
          "lines": (request.results ?? []).compactMap { line -> [String: Any]? in
            guard let text = line.topCandidates(1).first?.string else { return nil }
            // Vision counts from the bottom left, from 0 to 1.
            let corners = [line.topLeft, line.topRight, line.bottomRight, line.bottomLeft]
              .flatMap { [Double($0.x) * photo.width, (1 - Double($0.y)) * photo.height] }
            return ["text": text, "corners": corners]
          },
        ] as [String: Any]]
      } catch {
        outcome = FlutterError(
          code: "ocr_failed", message: error.localizedDescription, details: nil)
      }
      DispatchQueue.main.async { result(outcome) }
    }
  }
}

/// Phones store the camera's rotation beside the pixels. The size is given as
/// the photo looks after that rotation.
struct PhotoInfo {
  let width: Double
  let height: Double
  let orientation: CGImagePropertyOrientation

  init(_ url: URL) throws {
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
      let info = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
      let w = info[kCGImagePropertyPixelWidth] as? Double,
      let h = info[kCGImagePropertyPixelHeight] as? Double
    else { throw CocoaError(.fileReadCorruptFile) }
    let raw = info[kCGImagePropertyOrientation] as? UInt32 ?? 1
    orientation = CGImagePropertyOrientation(rawValue: raw) ?? .up
    let sideways = raw >= 5
    width = sideways ? h : w
    height = sideways ? w : h
  }
}

/// The phone's own speech recognition. Everything runs on the main thread,
/// except the block that passes sound on.
final class SpeechInput {
  private static let nothing = "nothingHeard"

  private let engine = AVAudioEngine()
  private var request: SFSpeechAudioBufferRecognitionRequest?
  private var task: SFSpeechRecognitionTask?
  private var pending: FlutterResult?
  private var guesses: [String] = []
  private var timer: Timer?

  func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any]
    let language = Locale(identifier: args?["language"] as? String ?? "")
    switch call.method {
    case "support":
      // Asked first, so that an unsupported language needs no permission.
      guard let recognizer = SFSpeechRecognizer(locale: language) else {
        result("none")
        return
      }
      allowed(result) {
        result(recognizer.supportsOnDeviceRecognition ? "offline" : "service")
      }
    case "listen":
      let offline = args?["offline"] as? Bool ?? true
      allowed(result) { self.listen(language, offline: offline, result) }
    case "stop":
      endAudio()
      result(nil)
    case "cancel":
      finish(error: Self.nothing)
      result(nil)
    case "download":
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func allowed(_ result: @escaping FlutterResult, _ action: @escaping () -> Void) {
    SFSpeechRecognizer.requestAuthorization { status in
      AVAudioSession.sharedInstance().requestRecordPermission { microphone in
        DispatchQueue.main.async {
          if status == .authorized && microphone {
            action()
          } else {
            result(FlutterError(code: "denied", message: nil, details: nil))
          }
        }
      }
    }
  }

  private func listen(_ language: Locale, offline: Bool, _ result: @escaping FlutterResult) {
    finish(error: Self.nothing)
    guard let recognizer = SFSpeechRecognizer(locale: language),
      !offline || recognizer.supportsOnDeviceRecognition
    else {
      result(FlutterError(code: "language", message: nil, details: nil))
      return
    }
    guard recognizer.isAvailable else {
      result(FlutterError(code: "network", message: nil, details: nil))
      return
    }
    pending = result
    guesses = []
    let request = SFSpeechAudioBufferRecognitionRequest()
    request.requiresOnDeviceRecognition = offline
    request.taskHint = .search
    self.request = request
    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(.record, mode: .measurement, options: .duckOthers)
      try session.setActive(true, options: .notifyOthersOnDeactivation)
      let input = engine.inputNode
      let format = input.outputFormat(forBus: 0)
      // Installing a tap without a working microphone would crash the app.
      guard format.sampleRate > 0, format.channelCount > 0 else {
        finish(error: "failed")
        return
      }
      input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
        request.append(buffer)
      }
      engine.prepare()
      try engine.start()
    } catch {
      finish(error: "failed")
      return
    }
    task = recognizer.recognitionTask(with: request) { [weak self] answer, error in
      DispatchQueue.main.async {
        guard let self = self, self.request === request else { return }
        if let answer = answer {
          self.guesses = answer.transcriptions.map { $0.formattedString }.filter { !$0.isEmpty }
          if answer.isFinal {
            self.finish(error: Self.nothing)
            return
          }
          self.endAudio(after: 1.5)
        }
        if let error = error as NSError? {
          // Words already recognised still count. 1110 means that no speech
          // was heard.
          self.finish(error: offline || error.code == 1110 ? Self.nothing : "network")
        }
      }
    }
    endAudio(after: 8)
  }

  /// iOS does not notice the end of a sentence, so silence ends it.
  private func endAudio(after seconds: TimeInterval) {
    // Later partial answers must not keep a closed microphone waiting.
    guard engine.isRunning else { return }
    timer?.invalidate()
    timer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
      self?.endAudio()
    }
  }

  private func endAudio() {
    guard engine.isRunning else { return }
    closeMicrophone()
    request?.endAudio()
    timer?.invalidate()
    timer = Timer.scheduledTimer(withTimeInterval: 4, repeats: false) { [weak self] _ in
      self?.finish(error: Self.nothing)
    }
  }

  private func closeMicrophone() {
    engine.stop()
    engine.inputNode.removeTap(onBus: 0)
  }

  /// Answers with the guesses, or with `error` when there are none.
  private func finish(error: String) {
    guard let answer = pending else { return }
    pending = nil
    timer?.invalidate()
    timer = nil
    closeMicrophone()
    request = nil
    task?.cancel()
    task = nil
    try? AVAudioSession.sharedInstance().setActive(
      false, options: .notifyOthersOnDeactivation)
    answer(
      guesses.isEmpty ? FlutterError(code: error, message: nil, details: nil) : guesses)
    guesses = []
  }
}
