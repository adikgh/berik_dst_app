import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // iOS программаны жұмыс аймағынан шыққанда/кіргенде фонда оятады: оқиғаны алу үшін осы жерде қосылуы керек
    GeoMon.shared.start()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "BerikAtt") {
      AttChannel.register(registrar.messenger())
      registrar.register(GlassBarFactory(messenger: registrar.messenger()), withId: "berik/glassbar")
    }
  }
}
