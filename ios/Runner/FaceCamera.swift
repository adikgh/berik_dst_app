import AVFoundation
import CoreImage
import UIKit

/// Бет түсіретін экран. Кадрлар тек телефонның жадында өңделеді, бейне жазылмайды.
/// Тірі адам екенін тексеру: тік қарау → айтылған жаққа бас бұру → қайта тік қарау, арасында бет кадрдан шықпауы және ауыспауы керек.
final class FaceCamera: UIViewController, AVCaptureVideoDataOutputSampleBufferDelegate {
  typealias Answer = Result<[String: Any], AttError>

  private enum Step: Equatable {
    case front
    case turn(left: Bool)
    case back
  }

  private let enroll: Bool
  private let lang: String
  private var done: ((Answer) -> Void)?

  private let session = AVCaptureSession()
  private let work = DispatchQueue(label: "berik.face", qos: .userInitiated)
  private let ci = CIContext()
  private var preview: AVCaptureVideoPreviewLayer?
  private let ring = CAShapeLayer()
  private let shade = CAShapeLayer()
  private let hint = UILabel()
  private let arrow = UIImageView()
  private var timer: Timer?

  // Төмендегілер тек work кезегінде қолданылады
  private static var engine: FaceEngine?
  private var steps: [Step] = []
  private var stepAt = 0
  private var before: [[Float]] = []
  private var after: [[Float]] = []
  private var base: CGFloat = 0
  private var lastBox: CGRect?
  private var lastSeen = CFAbsoluteTimeGetCurrent()
  private var lastTake: CFAbsoluteTime = 0
  private var photo: Data?
  private var closed = false
  private let need = 4

  init(enroll: Bool, lang: String, done: @escaping (Answer) -> Void) {
    self.enroll = enroll
    self.lang = lang
    self.done = done
    super.init(nibName: nil, bundle: nil)
  }

  required init?(coder: NSCoder) { fatalError("init(coder:) жоқ") }

  override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .portrait }
  override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .black
    buildView()
    restart()
    AVCaptureDevice.requestAccess(for: .video) { [weak self] ok in
      self?.work.async {
        guard let self else { return }
        if ok { self.open() } else { self.finish(.failure(AttError(code: "no_camera"))) }
      }
    }
    timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: false) { [weak self] _ in
      self?.work.async { self?.finish(.failure(AttError(code: "timeout"))) }
    }
  }

  // MARK: көрініс

  private func buildView() {
    shade.fillRule = .evenOdd
    shade.fillColor = UIColor.black.withAlphaComponent(0.6).cgColor
    ring.fillColor = UIColor.clear.cgColor
    ring.strokeColor = UIColor.white.cgColor
    ring.lineWidth = 4
    view.layer.addSublayer(shade)
    view.layer.addSublayer(ring)

    hint.textColor = .white
    hint.font = .systemFont(ofSize: 22, weight: .semibold)
    hint.textAlignment = .center
    hint.numberOfLines = 3
    arrow.tintColor = .white
    arrow.contentMode = .scaleAspectFit
    arrow.isHidden = true
    let close = UIButton(type: .system)
    close.setTitle(t("Болдырмау", "Отмена", "Cancel", "Bekor qilish", "Жокко чыгаруу"), for: .normal)
    close.setTitleColor(.white, for: .normal)
    close.titleLabel?.font = .systemFont(ofSize: 18, weight: .medium)
    close.addTarget(self, action: #selector(cancel), for: .touchUpInside)
    for v in [hint, arrow, close] as [UIView] {
      v.translatesAutoresizingMaskIntoConstraints = false
      view.addSubview(v)
    }
    NSLayoutConstraint.activate([
      hint.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
      hint.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
      hint.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 28),
      arrow.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      arrow.bottomAnchor.constraint(equalTo: close.topAnchor, constant: -20),
      arrow.widthAnchor.constraint(equalToConstant: 64),
      arrow.heightAnchor.constraint(equalToConstant: 48),
      close.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      close.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -20),
      close.heightAnchor.constraint(equalToConstant: 48),
    ])
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    preview?.frame = view.bounds
    let w = min(view.bounds.width * 0.74, 340), h = w * 1.3
    let oval = UIBezierPath(ovalIn: CGRect(x: view.bounds.midX - w / 2, y: view.bounds.midY - h / 2 - 10, width: w, height: h))
    let full = UIBezierPath(rect: view.bounds)
    full.append(oval)
    shade.path = full.cgPath
    ring.path = oval.cgPath
  }

  private func t(_ kz: String, _ ru: String, _ en: String, _ uz: String, _ ky: String) -> String { ["ru": ru, "en": en, "uz": uz, "ky": ky][lang] ?? kz }

  /// Экрандағы сөз (кез келген кезектен шақырылады)
  private func say(_ text: String, good: Bool = false, left: Bool? = nil) {
    DispatchQueue.main.async {
      if self.hint.text != text { self.hint.text = text }
      self.ring.strokeColor = (good ? UIColor(red: 0.05, green: 0.75, blue: 0.45, alpha: 1) : .white).cgColor
      self.arrow.isHidden = left == nil
      if let left { self.arrow.image = UIImage(systemName: left ? "arrow.left" : "arrow.right") }
    }
  }

  @objc private func cancel() {
    work.async { self.finish(.success(["cancel": true])) }
  }

  // MARK: камера

  private func open() {
    guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
      let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input)
    else { return finish(.failure(AttError(code: "no_camera"))) }
    if FaceCamera.engine == nil, let url = Bundle.main.url(forResource: "SFace", withExtension: "mlmodelc") {
      FaceCamera.engine = try? FaceEngine(modelURL: url)
    }
    guard FaceCamera.engine != nil else { return finish(.failure(AttError(code: "face_model"))) }
    let output = AVCaptureVideoDataOutput()
    output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
    output.alwaysDiscardsLateVideoFrames = true
    output.setSampleBufferDelegate(self, queue: work)
    session.beginConfiguration()
    session.sessionPreset = .vga640x480
    session.addInput(input)
    guard session.canAddOutput(output) else {
      session.commitConfiguration()
      return finish(.failure(AttError(code: "no_camera")))
    }
    session.addOutput(output)
    if let c = output.connection(with: .video) {
      c.videoOrientation = .portrait
      c.automaticallyAdjustsVideoMirroring = false
      c.isVideoMirrored = false
    }
    session.commitConfiguration()
    DispatchQueue.main.async {
      let layer = AVCaptureVideoPreviewLayer(session: self.session)
      layer.videoGravity = .resizeAspectFill
      layer.frame = self.view.bounds
      self.view.layer.insertSublayer(layer, at: 0)
      self.preview = layer
    }
    session.startRunning()
  }

  // MARK: тексеру

  /// Басынан бастау: бұрылатын жақ әр жолы кездейсоқ
  private func restart() {
    let left = Bool.random()
    steps = enroll ? [.front, .turn(left: left), .turn(left: !left), .back] : [.front, .turn(left: left), .back]
    stepAt = 0
    before = []
    after = []
    photo = nil
    lastBox = nil
    base = 0
  }

  func captureOutput(_ output: AVCaptureOutput, didOutput buffer: CMSampleBuffer, from connection: AVCaptureConnection) {
    guard !closed, let pixels = CMSampleBufferGetImageBuffer(buffer) else { return }
    let raw = CIImage(cvPixelBuffer: pixels)
    guard let image = ci.createCGImage(raw, from: raw.extent), let engine = FaceCamera.engine else { return }
    let now = CFAbsoluteTimeGetCurrent()
    let faces = FaceEngine.detect(image).sorted { $0.box.width > $1.box.width }
    guard let face = faces.first else {
      if now - lastSeen > 1, stepAt > 0 || !before.isEmpty { restart() }
      return say(t("Бетіңізді шеңберге келтіріңіз", "Поместите лицо в овал", "Place your face in the oval", "Yuzingizni doiraga keltiring", "Бетиңизди тегерекке келтириңиз"))
    }
    lastSeen = now
    if faces.count > 1, faces[1].box.width > face.box.width * 0.6 {
      restart()
      return say(t("Кадрда бір адам болуы керек", "В кадре должен быть один человек", "Only one person should be in the frame", "Kadrda bitta odam bo‘lishi kerak", "Кадрда бир адам болушу керек"))
    }
    // Бет күрт секірсе (біреудің орнына басқасы шықса), басынан
    if let old = lastBox, hypot(old.midX - face.box.midX, old.midY - face.box.midY) > old.width * 0.6, stepAt > 0 { restart() }
    lastBox = face.box
    let w = CGFloat(image.width), h = CGFloat(image.height)
    if face.box.width < w * 0.3 { return say(t("Жақынырақ келіңіз", "Подойдите ближе", "Come closer", "Yaqinroq keling", "Жакыныраак келиңиз")) }
    if face.box.width > w * 0.8 { return say(t("Сәл алыстаңыз", "Отодвиньтесь немного", "Move back a little", "Biroz uzoqlashing", "Бир аз алыстаңыз")) }
    if abs(face.box.midX - w / 2) > w * 0.2 || abs(face.box.midY - h / 2) > h * 0.2 {
      return say(t("Бетіңізді шеңбердің ортасына келтіріңіз", "Поместите лицо в центр овала", "Move your face to the center of the oval", "Yuzingizni doira markaziga keltiring", "Бетиңизди тегеректин ортосуна келтириңиз"))
    }

    switch steps[stepAt] {
    case .front, .back:
      let first = steps[stepAt] == .front
      guard abs(face.turn) < 0.14, abs(face.roll) < 18 else { return say(t("Камераға тік қараңыз", "Смотрите прямо в камеру", "Look straight at the camera", "Kameraga tik qarang", "Камерага түз караңыз")) }
      say(t("Қозғалмай, тік қараңыз", "Не двигайтесь, смотрите прямо", "Hold still and look straight", "Qimirlamay, tik qarang", "Кыймылдабай, түз караңыз"), good: true)
      guard now - lastTake > 0.12, let v = engine.embed(image, face) else { return }
      lastTake = now
      if first {
        before.append(v)
        base += face.turn / CGFloat(need)
        if before.count >= need { stepAt += 1 }
      } else {
        after.append(v)
        if enroll, photo == nil { photo = shot(image, face) }
        if after.count >= need { check() }
      }
    case .turn(let left):
      // Сурет айналанбаған: адам өз солына бұрылса, мұрын суреттің оңына жылжиды
      let d = face.turn - base
      say(left ? t("Басыңызды солға бұрыңыз", "Поверните голову влево", "Turn your head left", "Boshingizni chapga buring", "Башыңызды солго буруңуз") : t("Басыңызды оңға бұрыңыз", "Поверните голову вправо", "Turn your head right", "Boshingizni o‘ngga buring", "Башыңызды оңго буруңуз"), left: left)
      if left ? d > 0.22 : d < -0.22 { stepAt += 1 }
    }
  }

  private func check() {
    guard let a = FaceEngine.average(before), let b = FaceEngine.average(after), FaceEngine.cosine(a, b) > 0.6,
      let v = FaceEngine.average(before + after)
    else { return restart() }
    var data: [String: Any] = ["vec": v.map { Double($0) }]
    if enroll {
      guard let photo else { return restart() }
      data["photo"] = photo.base64EncodedString()
    }
    finish(.success(data))
  }

  /// Бастық растайтын кішкентай сурет (240x240)
  private func shot(_ image: CGImage, _ face: FaceHit) -> Data? {
    let side = min(face.box.width * 1.7, CGFloat(min(image.width, image.height)))
    let x = min(max(0, face.box.midX - side / 2), CGFloat(image.width) - side)
    // Vision-да y төменнен, қиюда жоғарыдан саналады
    let y = min(max(0, CGFloat(image.height) - face.box.midY - side / 2), CGFloat(image.height) - side)
    guard let cut = image.cropping(to: CGRect(x: x, y: y, width: side, height: side)) else { return nil }
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    return UIGraphicsImageRenderer(size: CGSize(width: 240, height: 240), format: format).jpegData(withCompressionQuality: 0.75) { _ in
      UIImage(cgImage: cut).draw(in: CGRect(x: 0, y: 0, width: 240, height: 240))
    }
  }

  private func finish(_ answer: Answer) {
    guard !closed else { return }
    closed = true
    if session.isRunning { session.stopRunning() }
    DispatchQueue.main.async {
      self.timer?.invalidate()
      let done = self.done
      self.done = nil
      if case .success(let d) = answer, d["cancel"] == nil { UINotificationFeedbackGenerator().notificationOccurred(.success) }
      self.dismiss(animated: true) { done?(answer) }
    }
  }
}
