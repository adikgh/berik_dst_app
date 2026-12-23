import CoreText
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
  private let box: GlassBox
  private var bar: UITabBar?
  private var data: [String: Any] = [:]
  private var titles: [String] = []
  private var mini = false
  private let channel: FlutterMethodChannel

  init(frame: CGRect, id: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
    box = GlassBox(frame: frame)
    channel = FlutterMethodChannel(name: "berik/glassbar_\(id)", binaryMessenger: messenger)
    super.init()
    box.backgroundColor = .clear
    box.onSize = { [weak self] in self?.build() }
    set(args)
    channel.setMethodCallHandler { [weak self] call, done in
      if call.method == "set" { self?.set(call.arguments) }
      if call.method == "mini" { self?.shrink(call.arguments as? Bool ?? false) }
      done(nil)
    }
  }

  func view() -> UIView { box }

  private var list: [[String: Any]] { data["items"] as? [[String: Any]] ?? [] }

  private func set(_ a: Any?) {
    guard let a = a as? [String: Any] else { return }
    data = a
    // Түсі программадағы таңдалған тақырыппен бірге ауысады
    let style: UIUserInterfaceStyle = a["dark"] as? Bool == true ? .dark : .light
    if box.overrideUserInterfaceStyle != style {
      if box.window == nil { box.overrideUserInterfaceStyle = style } else {
        UIView.transition(with: box, duration: 0.42, options: [.transitionCrossDissolve, .allowUserInteraction]) { self.box.overrideUserInterfaceStyle = style }
      }
    }
    // Атаулары өзгерсе (тіл, рөл), мәзір жаңадан салынады
    if bar == nil || titles != list.map({ $0["title"] as? String ?? "" }) { build() } else { update() }
  }

  /// UITabBar жазуларды бірінші өлшеміне қарай орналастырады да, кейін түзетпейді: 0 өлшемде салынса, олар қиылып қалады.
  /// Сондықтан ол нақты өлшем белгілі болғанда ғана салынады
  private func build() {
    guard box.bounds.width > 0, box.bounds.height > 0, !list.isEmpty else { return }
    bar?.removeFromSuperview()
    let b = UITabBar(frame: box.bounds)
    b.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    b.delegate = self
    titles = list.map { $0["title"] as? String ?? "" }
    b.items = list.enumerated().map { i, x in
      UITabBarItem(title: titles[i], image: FaIcon.image((x["icon"] as? NSNumber)?.uint16Value ?? 0), tag: i)
    }
    fit(b)
    bar = b
    update()
    box.addSubview(b)
    if mini { b.transform = small }
  }

  /// 5 батырмада ұзын атау (басқа тілде) қиылмасын: сыймаса, барлық жазу бірдей кішірейеді
  private func fit(_ b: UITabBar) {
    let slot = (b.bounds.width - 44) / CGFloat(max(titles.count, 1)) - 6
    let wide = titles.map { ($0 as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: 10, weight: .semibold)]).width }.max() ?? 0
    guard wide > slot else { return }
    let font = UIFont.systemFont(ofSize: max(7.5, 10 * slot / wide), weight: .medium)
    b.items?.forEach { t in
      t.setTitleTextAttributes([.font: font], for: .normal)
      t.setTitleTextAttributes([.font: font], for: .selected)
    }
  }

  /// Астыңғы шетіне қарай кішірейген күйі
  private var small: CGAffineTransform {
    let k: CGFloat = 0.8
    return CGAffineTransform(translationX: 0, y: box.bounds.height * (1 - k) / 2).scaledBy(x: k, y: k)
  }

  private func shrink(_ on: Bool) {
    guard on != mini else { return }
    mini = on
    UIView.animate(withDuration: 0.42, delay: 0, usingSpringWithDamping: 0.82, initialSpringVelocity: 0.2, options: [.allowUserInteraction, .beginFromCurrentState]) {
      self.bar?.transform = on ? self.small : .identity
    }
  }

  private func update() {
    guard let bar, let items = bar.items else { return }
    if let c = (data["tint"] as? NSNumber)?.uint32Value {
      bar.tintColor = UIColor(
        red: CGFloat(c >> 16 & 255) / 255, green: CGFloat(c >> 8 & 255) / 255, blue: CGFloat(c & 255) / 255, alpha: 1)
    }
    for (t, x) in zip(items, list) {
      let n = (x["badge"] as? NSNumber)?.intValue ?? 0
      t.badgeValue = n > 0 ? "\(n)" : nil
    }
    let i = (data["index"] as? NSNumber)?.intValue ?? 0
    if items.indices.contains(i), bar.selectedItem !== items[i] { bar.selectedItem = items[i] }
  }

  /// Батырма ауысқандағы iPhone-ның жеңіл «тық» дірілі (user 2026-12-23)
  private let tick = UISelectionFeedbackGenerator()

  func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
    if item.tag != (data["index"] as? NSNumber)?.intValue { tick.selectionChanged() }
    tick.prepare()
    channel.invokeMethod("tap", arguments: item.tag)
  }
}

/// Вебтегі иконка (Font Awesome) суретке айналады: түсін мәзірдің өзі береді. Қаріп Flutter-дің assets ішінде тұр (tools/fonts.sh)
private enum FaIcon {
  private static let font: CTFont? = {
    guard let path = Bundle.main.path(forResource: FlutterDartProject.lookupKey(forAsset: "assets/fa/fa-light-300.ttf"), ofType: nil),
      let data = CGDataProvider(filename: path), let cg = CGFont(data)
    else { return nil }
    return CTFontCreateWithGraphicsFont(cg, 22, nil, nil)
  }()

  static func image(_ code: UInt16) -> UIImage? {
    guard let font else { return UIImage(systemName: "circle") }
    var char = code
    var glyph = CGGlyph()
    guard CTFontGetGlyphsForCharacters(font, &char, &glyph, 1) else { return UIImage(systemName: "circle") }
    let r = CTFontGetBoundingRectsForGlyphs(font, .default, &glyph, nil, 1)
    let size = CGSize(width: 30, height: 26)
    return UIGraphicsImageRenderer(size: size).image { x in
      let c = x.cgContext
      c.translateBy(x: 0, y: size.height)
      c.scaleBy(x: 1, y: -1)
      var at = CGPoint(x: (size.width - r.width) / 2 - r.minX, y: (size.height - r.height) / 2 - r.minY)
      CTFontDrawGlyphs(font, &glyph, &at, 1, c)
    }.withRenderingMode(.alwaysTemplate)
  }
}

/// Өлшемі өзгергенде хабарлайтын қорап
private final class GlassBox: UIView {
  var onSize: (() -> Void)?
  private var last = CGSize.zero

  override func layoutSubviews() {
    super.layoutSubviews()
    if bounds.size != last {
      last = bounds.size
      onSize?()
    }
  }
}
