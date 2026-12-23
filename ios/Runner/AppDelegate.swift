import Flutter
import ImageIO
import UIKit
import Vision

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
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
