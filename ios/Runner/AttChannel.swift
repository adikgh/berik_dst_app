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
