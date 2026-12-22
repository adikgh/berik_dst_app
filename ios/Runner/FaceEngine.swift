import CoreGraphics
import CoreImage
import CoreML
import Foundation
import Vision

/// Суреттегі бір бет: сол жақ төменгі бұрыштан есептелген пиксель координаттары (Vision сияқты).
struct FaceHit {
  let box: CGRect
  /// Көз, көз, мұрын ұшы, ауыз бұрышы, ауыз бұрышы (бәрі суреттің сол жағынан оңға)
  let points: [CGPoint]

  private var eyeMid: CGPoint { CGPoint(x: (points[0].x + points[1].x) / 2, y: (points[0].y + points[1].y) / 2) }
  private var eyeDist: CGFloat { max(1, hypot(points[1].x - points[0].x, points[1].y - points[0].y)) }

  /// Бастың бұрылуы: мұрын ұшы екі көздің ортасынан қаншаға ауытқыған (көз аралығына қатысты).
  /// Тік қараса 0-ге жақын, суреттің оңына қарай бұрылса оң сан. Жазық фотода бұл шама өзгермейді дерлік.
  var turn: CGFloat {
    let ux = (points[1].x - points[0].x) / eyeDist
    let uy = (points[1].y - points[0].y) / eyeDist
    return ((points[2].x - eyeMid.x) * ux + (points[2].y - eyeMid.y) * uy) / eyeDist
  }

  /// Бастың қисаюы, градус
  var roll: CGFloat { atan2(points[1].y - points[0].y, points[1].x - points[0].x) * 180 / .pi }
}

/// Бетті телефонның өзінде 128 санға айналдырады (OpenCV Zoo SFace, Apache-2.0). Сурет ешқайда жіберілмейді.
/// iOS пен macOS-қа ортақ: tools/face_model/main.swift осы файлды CI-да нақты суреттермен тексереді.
final class FaceEngine {
  private let model: MLModel
  private static let side = 112
  /// ArcFace үлгісіндегі бес нүкте (112x112, жоғарыдан төмен)
  private static let target: [CGPoint] = [
    CGPoint(x: 38.2946, y: 51.6963), CGPoint(x: 73.5318, y: 51.5014), CGPoint(x: 56.0252, y: 71.7366),
    CGPoint(x: 41.5493, y: 92.3655), CGPoint(x: 70.7299, y: 92.2041),
  ]

  init(modelURL: URL) throws {
    model = try MLModel(contentsOf: modelURL)
  }

  static func detect(_ image: CGImage) -> [FaceHit] {
    let request = VNDetectFaceLandmarksRequest()
    try? VNImageRequestHandler(cgImage: image, orientation: .up).perform([request])
    let size = CGSize(width: image.width, height: image.height)
    return (request.results ?? []).compactMap { face in
      guard let marks = face.landmarks,
        let eyeA = marks.leftEye?.pointsInImage(imageSize: size), !eyeA.isEmpty,
        let eyeB = marks.rightEye?.pointsInImage(imageSize: size), !eyeB.isEmpty,
        let lips = marks.outerLips?.pointsInImage(imageSize: size), lips.count > 3,
        let crest = (marks.noseCrest ?? marks.nose)?.pointsInImage(imageSize: size), !crest.isEmpty
      else { return nil }
      let eyes = [mean(eyeA), mean(eyeB)].sorted { $0.x < $1.x }
      // мұрынның төменгі жартысының ортасы: шеткі бір нүкте емес, өйткені ол солға не оңға секіріп тұрады
      let mid = CGPoint(x: (eyes[0].x + eyes[1].x) / 2, y: (eyes[0].y + eyes[1].y) / 2)
      let far = crest.map { hypot($0.x - mid.x, $0.y - mid.y) }
      let half = ((far.min() ?? 0) + (far.max() ?? 0)) / 2
      let nose = mean(zip(crest, far).filter { $0.1 >= half }.map { $0.0 })
      let ux = eyes[1].x - eyes[0].x, uy = eyes[1].y - eyes[0].y
      let along: (CGPoint) -> CGFloat = { $0.x * ux + $0.y * uy }
      let mouthA = lips.min { along($0) < along($1) }!, mouthB = lips.max { along($0) < along($1) }!
      let b = face.boundingBox
      let box = CGRect(x: b.minX * size.width, y: b.minY * size.height, width: b.width * size.width, height: b.height * size.height)
      return FaceHit(box: box, points: [eyes[0], eyes[1], nose, mouthA, mouthB])
    }
  }

  /// Бет үлгісі: ұзындығы 1-ге тең 128 сан
  func embed(_ image: CGImage, _ face: FaceHit) -> [Float]? {
    guard let rgba = FaceEngine.align(image, face) else { return nil }
    let n = FaceEngine.side * FaceEngine.side
    guard let input = try? MLMultiArray(shape: [1, 3, 112, 112], dataType: .float32) else { return nil }
    let p = input.dataPointer.bindMemory(to: Float32.self, capacity: 3 * n)
    for i in 0..<n {
      p[i] = Float32(rgba[i * 4])
      p[n + i] = Float32(rgba[i * 4 + 1])
      p[2 * n + i] = Float32(rgba[i * 4 + 2])
    }
    guard let out = try? model.prediction(from: MLDictionaryFeatureProvider(dictionary: ["data": input])),
      let v = out.featureValue(for: "vec")?.multiArrayValue, v.count == 128
    else { return nil }
    return FaceEngine.normalize((0..<128).map { Float(truncating: v[$0]) })
  }

  static func normalize(_ v: [Float]) -> [Float]? {
    let len = v.reduce(0) { $0 + $1 * $1 }.squareRoot()
    guard len.isFinite, len > 1e-6 else { return nil }
    return v.map { $0 / len }
  }

  static func cosine(_ a: [Float], _ b: [Float]) -> Float { zip(a, b).reduce(0) { $0 + $1.0 * $1.1 } }

  /// Бірнеше кадрдың ортасы: бір кадрға қарағанда тұрақтырақ
  static func average(_ list: [[Float]]) -> [Float]? {
    guard let first = list.first else { return nil }
    var sum = [Float](repeating: 0, count: first.count)
    for v in list { for i in v.indices { sum[i] += v[i] } }
    return normalize(sum)
  }

  /// Бетті 112x112 үлгіге келтіру (бұру, масштаб, жылжыту): RGBA байттар, жоғарғы жолдан бастап
  private static func align(_ image: CGImage, _ face: FaceHit) -> [UInt8]? {
    let h = CGFloat(side)
    // CoreGraphics-те y жоғары қарайды, сондықтан үлгінің нүктелерін аударамыз
    let dst = target.map { CGPoint(x: $0.x, y: h - $0.y) }
    let src = face.points
    let ms = mean(src), md = mean(dst)
    var a: CGFloat = 0, b: CGFloat = 0, d: CGFloat = 0
    for (s, t) in zip(src, dst) {
      let sx = s.x - ms.x, sy = s.y - ms.y, tx = t.x - md.x, ty = t.y - md.y
      a += sx * tx + sy * ty
      b += sx * ty - sy * tx
      d += sx * sx + sy * sy
    }
    guard d > 0 else { return nil }
    a /= d
    b /= d
    let transform = CGAffineTransform(
      a: a, b: b, c: -b, d: a, tx: md.x - (a * ms.x - b * ms.y), ty: md.y - (b * ms.x + a * ms.y))
    var bytes = [UInt8](repeating: 0, count: side * side * 4)
    let ok = bytes.withUnsafeMutableBytes { raw -> Bool in
      guard
        let ctx = CGContext(
          data: raw.baseAddress, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
      else { return false }
      ctx.interpolationQuality = .high
      ctx.concatenate(transform)
      ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
      return true
    }
    return ok ? bytes : nil
  }

  private static func mean(_ p: [CGPoint]) -> CGPoint {
    CGPoint(x: p.reduce(0) { $0 + $1.x } / CGFloat(p.count), y: p.reduce(0) { $0 + $1.y } / CGFloat(p.count))
  }
}
