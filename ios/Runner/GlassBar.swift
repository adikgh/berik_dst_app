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

  /// Ортадағы жасыл «+» (директорда). Мәзірде оның орнына бос, басылмайтын бөлік тұрады
  private var plus: PlusButton?
  private var hasPlus: Bool { data["plus"] as? Bool == true }

  /// «+» мәзірден қанша биік шығып тұрады (Flutter: GlassBar.rise)
  private let rise: CGFloat = 14

  /// Жүйе мәзірдің екі шетінен 21 бос қалдырады, вебте 10
  private let side: CGFloat = 11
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
    if bar == nil || hasPlus != (plus != nil) || titles != list.map({ $0["title"] as? String ?? "" }) { build() } else { update() }
  }

  /// UITabBar жазуларды бірінші өлшеміне қарай орналастырады да, кейін түзетпейді: 0 өлшемде салынса, олар қиылып қалады.
  /// Сондықтан ол нақты өлшем белгілі болғанда ғана салынады
  private func build() {
    guard box.bounds.width > 0, box.bounds.height > 0, !list.isEmpty else { return }
    bar?.removeFromSuperview()
    plus?.removeFromSuperview()
    plus = nil
    let b = UITabBar(frame: box.bounds.inset(by: UIEdgeInsets(top: hasPlus ? rise : 0, left: -side, bottom: 0, right: -side)))
    b.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    b.delegate = self
    titles = list.map { $0["title"] as? String ?? "" }
    b.items = list.enumerated().map { i, x in
      UITabBarItem(title: titles[i], image: FaIcon.image((x["icon"] as? NSNumber)?.uint16Value ?? 0), tag: i)
    }
    if hasPlus {
      let gap = UITabBarItem(title: nil, image: nil, tag: -1)
      gap.isEnabled = false
      gap.isAccessibilityElement = false
      b.items?.insert(gap, at: titles.count / 2)
      let p = PlusButton(frame: CGRect(x: box.bounds.midX - 29, y: 0, width: 58, height: 58))
      p.autoresizingMask = [.flexibleLeftMargin, .flexibleRightMargin]
      p.addAction(UIAction { [weak self] _ in self?.channel.invokeMethod("plus", arguments: nil) }, for: .touchUpInside)
      plus = p
    }
    if hasPlus { even(b) } else { fit(b) }
    bar = b
    update()
    box.addSubview(b)
    if let plus { box.addSubview(plus) }
    if mini { place(true) }
  }

  /// 5 батырмада ұзын атау (басқа тілде) қиылмасын: сыймаса, барлық жазу бірдей кішірейеді
  private func fit(_ b: UITabBar) {
    let slot = (b.bounds.width - 44) / CGFloat(max(b.items?.count ?? 1, 1)) - 6
    let wide = titles.map { ($0 as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: 10, weight: .semibold)]).width }.max() ?? 0
    guard wide > slot else { return }
    let font = UIFont.systemFont(ofSize: max(7.5, 10 * slot / wide), weight: .medium)
    b.items?.forEach { t in
      t.setTitleTextAttributes([.font: font], for: .normal)
      t.setTitleTextAttributes([.font: font], for: .selected)
    }
  }

  /// Жүйе батырманың енін жазуының ұзындығына қарай береді: «Тапсырыс» «+»-ке тығылып, «Отчет» алыс қалады, ал ұзынын қияды.
  /// Сондықтан «+» барда белгі мен жазу бір өлшемдегі бір сурет болып салынады: батырмалар тең, жазу қиылмайды
  private func even(_ b: UITabBar) {
    let v = data["variant"] as? Int ?? 0
    let slot: CGFloat = v & 8 != 0 ? 74 : 60
    func width(_ s: String, _ size: CGFloat) -> CGFloat { (s as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: size, weight: .semibold)]).width }
    let wide = titles.map { width($0, 10) }.max() ?? 0
    let size = min(10, max(7.5, 10 * 60 / max(wide, 1)))
    for t in b.items ?? [] {
      if t.tag < 0 { if v & 16 == 0 { t.image = UIGraphicsImageRenderer(size: CGSize(width: v & 1 != 0 ? 30 : slot, height: v & 1 != 0 ? 26 : 42)).image { _ in } }; continue }
      t.accessibilityLabel = titles[t.tag]
      guard v & 16 == 0, let icon = t.image else { t.title = nil; continue }
      func tile(_ w: UIFont.Weight) -> UIImage {
        let s = titles[t.tag] as NSString, a: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: size, weight: w)], box = s.size(withAttributes: a)
        var i = UIGraphicsImageRenderer(size: CGSize(width: slot, height: 42)).image { _ in
          icon.withRenderingMode(.alwaysOriginal).draw(at: CGPoint(x: slot / 2 - 15, y: 0))
          s.draw(at: CGPoint(x: (slot - box.width) / 2, y: 29), withAttributes: a)
        }
        if v & 1 != 0 { i = i.withAlignmentRectInsets(UIEdgeInsets(top: 0, left: slot / 2 - 15, bottom: 16, right: slot / 2 - 15)) }
        return i.withRenderingMode(.alwaysTemplate)
      }
      t.title = nil
      t.image = tile(.medium)
      t.selectedImage = tile(.semibold)
      if v & 2 != 0 {
        let look = UITabBarAppearance()
        look.configureWithDefaultBackground()
        for l in [look.stackedLayoutAppearance.normal, look.stackedLayoutAppearance.selected] { l.badgePositionAdjustment = UIOffset(horizontal: 15 - slot / 2, vertical: 0) }
        t.standardAppearance = look
        t.scrollEdgeAppearance = look
      }
      if v & 4 != 0 { t.imageInsets = UIEdgeInsets(top: 4, left: 0, bottom: -4, right: 0) }
    }
  }

  private func dump() {
    guard let bar else { return }
    func go(_ v: UIView) {
      let n = String(describing: type(of: v))
      if n.contains("Button") || n.contains("Label") || n.contains("Image") || n.contains("Badge") || n.contains("Selection") || n.contains("Lens") || n.contains("Platter") {
        let f = v.convert(v.bounds, to: box)
        NSLog("BAR W%.0f v%d i%d %@ x%.1f w%.1f mid%.1f y%.1f %@", box.bounds.width, data["variant"] as? Int ?? 1, (data["index"] as? NSNumber)?.intValue ?? -1, n, f.minX, f.width, f.midX, f.midY, (v is UIImageView ? "h\(f.height)" : nil) ?? (v as? UILabel)?.text ?? "")
      }
      v.subviews.forEach(go)
    }
    go(bar)
  }

  /// Астыңғы шетіне қарай кішірейген күйі
  private func small(_ v: UIView) -> CGAffineTransform {
    let k: CGFloat = 0.8
    return CGAffineTransform(translationX: 0, y: (box.bounds.height - v.center.y) * (1 - k)).scaledBy(x: k, y: k)
  }

  private func place(_ on: Bool) {
    for v in [bar, plus] as [UIView?] { if let v { v.transform = on ? small(v) : .identity } }
  }

  private func shrink(_ on: Bool) {
    guard on != mini else { return }
    mini = on
    UIView.animate(withDuration: 0.42, delay: 0, usingSpringWithDamping: 0.82, initialSpringVelocity: 0.2, options: [.allowUserInteraction, .beginFromCurrentState]) {
      self.place(on)
    }
  }

  private func update() {
    guard let bar, let items = bar.items?.filter({ $0.tag >= 0 }) else { return }
    plus?.set(open: data["open"] as? Bool == true, label: data["plusLabel"] as? String ?? "")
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
    DispatchQueue.main.asyncAfter(deadline: .now() + 6) { [weak self] in self?.dump() }
  }

  /// Батырма ауысқандағы iPhone-ның жеңіл «тық» дірілі (user 2026-12-23)
  private let tick = UISelectionFeedbackGenerator()

  func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
    guard item.tag >= 0 else { return update() }
    if item.tag != (data["index"] as? NSNumber)?.intValue { tick.selectionChanged() }
    tick.prepare()
    channel.invokeMethod("tap", arguments: item.tag)
  }
}

/// Жасыл «+» (вебтегі .bm_plus, Flutter: PlusButton): жиегінде жұқа жарық, арасында бір рет жай толқиды, ашылғанда «×» болып бұрылады
private final class PlusButton: UIControl {
  private let face = CAGradientLayer()
  private let rim = CAGradientLayer()
  private let cross = UIView()
  private var isOpen = false
  private var wave: Timer?

  override init(frame: CGRect) {
    super.init(frame: frame)
    let box = bounds, r = box.width / 2
    layer.shadowColor = UIColor(red: 8 / 255, green: 121 / 255, blue: 75 / 255, alpha: 1).cgColor
    layer.shadowOpacity = 0.3
    layer.shadowRadius = 10
    layer.shadowOffset = CGSize(width: 0, height: 8)
    layer.shadowPath = UIBezierPath(ovalIn: box).cgPath

    face.frame = box
    face.cornerRadius = r
    face.colors = [UIColor(red: 0.07, green: 0.70, blue: 0.44, alpha: 1), UIColor(red: 0.055, green: 0.655, blue: 0.408, alpha: 1), UIColor(red: 0.07, green: 0.72, blue: 0.455, alpha: 1)].map(\.cgColor)
    face.locations = [0, 0.55, 1]
    layer.addSublayer(face)

    rim.type = .conic
    rim.frame = box
    rim.startPoint = CGPoint(x: 0.5, y: 0.5)
    rim.endPoint = CGPoint(x: 0.5, y: 0)
    let mint = UIColor(red: 0.59, green: 1, blue: 0.83, alpha: 1)
    rim.colors = [UIColor(white: 1, alpha: 0.55), UIColor(white: 1, alpha: 0.95), mint.withAlphaComponent(0.25), mint.withAlphaComponent(0), mint.withAlphaComponent(0.5), mint.withAlphaComponent(0.95), mint.withAlphaComponent(0.3), UIColor(white: 1, alpha: 0), UIColor(white: 1, alpha: 0.55)].map(\.cgColor)
    rim.locations = [0, 0.125, 0.29, 0.417, 0.514, 0.625, 0.778, 0.903, 1]
    let ring = CAShapeLayer()
    ring.path = UIBezierPath(ovalIn: box.insetBy(dx: 1, dy: 1)).cgPath
    ring.fillColor = nil
    ring.strokeColor = UIColor.black.cgColor
    ring.lineWidth = 2
    rim.mask = ring
    layer.addSublayer(rim)

    cross.frame = box
    cross.isUserInteractionEnabled = false
    let line = CAShapeLayer(), path = UIBezierPath()
    path.move(to: CGPoint(x: r, y: r - 9.7))
    path.addLine(to: CGPoint(x: r, y: r + 9.7))
    path.move(to: CGPoint(x: r - 9.7, y: r))
    path.addLine(to: CGPoint(x: r + 9.7, y: r))
    line.path = path.cgPath
    line.strokeColor = UIColor.white.cgColor
    line.lineWidth = 2
    line.lineCap = .round
    cross.layer.addSublayer(line)
    addSubview(cross)

    isAccessibilityElement = true
    accessibilityTraits = .button
  }

  required init?(coder: NSCoder) { fatalError("init(coder:)") }

  override func point(inside p: CGPoint, with event: UIEvent?) -> Bool { hypot(p.x - bounds.midX, p.y - bounds.midY) <= bounds.width / 2 + 4 }

  override var isHighlighted: Bool {
    didSet {
      UIView.animate(withDuration: 0.15, delay: 0, options: [.allowUserInteraction, .beginFromCurrentState]) { self.layer.sublayerTransform = self.isHighlighted ? CATransform3DMakeScale(0.93, 0.93, 1) : CATransform3DIdentity }
      if isHighlighted { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    }
  }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    wave?.invalidate()
    wave = window == nil ? nil : Timer.scheduledTimer(withTimeInterval: 9, repeats: true) { [weak self] _ in self?.ripple() }
  }

  func set(open: Bool, label: String) {
    accessibilityLabel = label
    guard open != isOpen else { return }
    isOpen = open
    UIView.animate(withDuration: 0.42, delay: 0, usingSpringWithDamping: 0.72, initialSpringVelocity: 0.2, options: [.allowUserInteraction, .beginFromCurrentState]) {
      self.cross.transform = open ? CGAffineTransform(rotationAngle: .pi * 0.75) : .identity
    }
  }

  /// Шеңбер сәл ғана созылып, қайта қалпына келеді
  private func ripple() {
    guard !isOpen, !UIAccessibility.isReduceMotionEnabled else { return }
    for (key, v) in [("transform.scale.x", [1, 1.035, 0.985, 1.015, 1]), ("transform.scale.y", [1, 0.985, 1.035, 0.99, 1])] {
      let a = CAKeyframeAnimation(keyPath: key)
      a.values = v
      a.duration = 3.2
      a.timingFunctions = Array(repeating: CAMediaTimingFunction(name: .easeInEaseOut), count: 4)
      face.add(a, forKey: key)
      rim.add(a, forKey: key)
    }
  }
}

/// Вебтегі иконка (Berik жинағы) суретке айналады: түсін мәзірдің өзі береді. Қаріп Flutter-дің assets ішінде тұр
private enum FaIcon {
  private static let font: CTFont? = {
    guard let path = Bundle.main.path(forResource: FlutterDartProject.lookupKey(forAsset: "assets/icons/berik-icons-400.otf"), ofType: nil),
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
