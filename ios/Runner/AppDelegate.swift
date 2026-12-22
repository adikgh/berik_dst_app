import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // iOS программаны жұмыс аймағынан шыққанда/кіргенде фонда оятады: оқиғаны алу үшін осы жерде қосылуы керек
    GeoMon.shared.start()
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  // Келу-кету хабарламалары (GeoMon) өзімізде өңделеді, қалғаны Flutter плагиніне кетеді
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler done: @escaping () -> Void
  ) {
    guard response.notification.request.identifier.hasPrefix("att_") else {
      return super.userNotificationCenter(center, didReceive: response, withCompletionHandler: done)
    }
    GeoMon.shared.answered(response.actionIdentifier, sent: response.notification.date)
    done()
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
    withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    guard notification.request.identifier.hasPrefix("att_") else {
      return super.userNotificationCenter(center, willPresent: notification, withCompletionHandler: done)
    }
    done([.banner, .sound])
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "BerikAtt") {
      AttChannel.register(registrar.messenger())
      registrar.register(GlassBarFactory(messenger: registrar.messenger()), withId: "berik/glassbar")
    }
  }
}
