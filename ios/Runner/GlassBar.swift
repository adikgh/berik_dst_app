import Flutter
import UIKit

/// Төменгі мәзір: iOS-тың өз UITabBar-ы. iOS 26-да жүйе оны Liquid Glass етіп өзі салады.
/// Flutter жағы: lib/widgets/glass_bar.dart
final class GlassBarFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger
  init(messenger: FlutterBinaryMessenger) { self.messenger = messenger }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol { FlutterStandardMessageCodec.sharedInstance() }

  func create(withFrame frame: CGRect, viewIdentifier id: Int64, arguments args: Any?) -> FlutterPlatformView {
    GlassBar(frame: frame, id: id, args: args, messenger: messenger)
  }
}

final class GlassBar: NSObject, FlutterPlatformView, UITabBarDelegate {
  private let box: UIView
  private let bar = UITabBar()
  private let channel: FlutterMethodChannel

  init(frame: CGRect, id: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    box = UIView(frame: frame)
    channel = FlutterMethodChannel(name: "berik/glassbar_\(id)", binaryMessenger: messenger)
    super.init()
    box.backgroundColor = .clear
    // Программа тек жарық түсте
    box.overrideUserInterfaceStyle = .light
    bar.delegate = self
    bar.translatesAutoresizingMaskIntoConstraints = false
    box.addSubview(bar)
    NSLayoutConstraint.activate([
      bar.leadingAnchor.constraint(equalTo: box.leadingAnchor), bar.trailingAnchor.constraint(equalTo: box.trailingAnchor),
      bar.topAnchor.constraint(equalTo: box.topAnchor), bar.bottomAnchor.constraint(equalTo: box.bottomAnchor),
    ])
    set(args)
    channel.setMethodCallHandler { [weak self] call, done in
      if call.method == "set" { self?.set(call.arguments) }
      done(nil)
    }
  }

  func view() -> UIView { box }

  private func set(_ a: Any?) {
    guard let a = a as? [String: Any], let list = a["items"] as? [[String: Any]] else { return }
    if let c = (a["tint"] as? NSNumber)?.uint32Value {
      bar.tintColor = UIColor(
        red: CGFloat(c >> 16 & 255) / 255, green: CGFloat(c >> 8 & 255) / 255, blue: CGFloat(c & 255) / 255, alpha: 1)
    }
    if bar.items?.count != list.count {
      bar.items = list.indices.map { UITabBarItem(title: nil, image: nil, tag: $0) }
    }
    for (i, x) in list.enumerated() {
      guard let t = bar.items?[i] else { continue }
      let title = x["title"] as? String
      if t.title != title {
        t.title = title
        t.image = UIImage(systemName: x["symbol"] as? String ?? "circle")
      }
      let n = (x["badge"] as? NSNumber)?.intValue ?? 0
      t.badgeValue = n > 0 ? "\(n)" : nil
    }
    let i = (a["index"] as? NSNumber)?.intValue ?? 0
    if let items = bar.items, items.indices.contains(i), bar.selectedItem !== items[i] { bar.selectedItem = items[i] }
  }

  func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) { channel.invokeMethod("tap", arguments: item.tag) }
}
