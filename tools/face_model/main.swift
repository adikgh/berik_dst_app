// FaceEngine-ді нақты суреттермен тексеру (LFW жұптары). Іске қосу: facetest <SFace.mlmodelc> <lfw папкасы> <pairs.txt> [неше жұп]
import CoreGraphics
import Foundation
import ImageIO

let args = CommandLine.arguments
let engine = try FaceEngine(modelURL: URL(fileURLWithPath: args[1]))
let root = args[2]
let limit = args.count > 4 ? Int(args[4])! : 600
var cache: [String: [Float]?] = [:]
var missed = 0

func vec(_ name: String, _ n: String) -> [Float]? {
  let path = "\(root)/\(name)/\(name)_\(String(format: "%04d", Int(n)!)).jpg"
  if let v = cache[path] { return v }
  var r: [Float]?
  if let s = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil), let img = CGImageSourceCreateImageAtIndex(s, 0, nil) {
    let mid = CGPoint(x: img.width / 2, y: img.height / 2)
    let faces = FaceEngine.detect(img).sorted {
      hypot($0.box.midX - mid.x, $0.box.midY - mid.y) < hypot($1.box.midX - mid.x, $1.box.midY - mid.y)
    }
    if let f = faces.first { r = engine.embed(img, f) }
  }
  if r == nil { missed += 1 }
  cache[path] = r
  return r
}

var same: [Float] = [], diff: [Float] = []
let lines = try String(contentsOfFile: args[3], encoding: .utf8).split(separator: "\n").map { $0.split(separator: "\t").map(String.init) }
let sameLines = lines.filter { $0.count == 3 }, diffLines = lines.filter { $0.count == 4 }
func step(_ l: [[String]]) -> [[String]] { let k = max(1, l.count / limit); return l.enumerated().filter { $0.offset % k == 0 }.map { $0.element } }
for l in step(sameLines) { if let a = vec(l[0], l[1]), let b = vec(l[0], l[2]) { same.append(FaceEngine.cosine(a, b)) } }
for l in step(diffLines) { if let a = vec(l[0], l[1]), let b = vec(l[2], l[3]) { diff.append(FaceEngine.cosine(a, b)) } }
same.sort()
diff.sort()
print("суреттер: \(cache.count), бет табылмады: \(missed); жұптар: бір адам \(same.count), екі адам \(diff.count)")
print("бір адам: 1% \(same[same.count / 100]), 5% \(same[same.count / 20]), медиана \(same[same.count / 2])")
print("екі адам: медиана \(diff[diff.count / 2]), 99% \(diff[diff.count * 99 / 100]), макс \(diff.last!)")
for t in [Float(0.25), 0.30, 0.363, 0.40, 0.45, 0.5] {
  let miss = Double(same.filter { $0 < t }.count) / Double(same.count) * 100
  let wrong = Double(diff.filter { $0 >= t }.count) / Double(diff.count) * 100
  print(String(format: "шек %.3f: өз адамын танымады %.2f%%, бөтенді қабылдады %.2f%%", t, miss, wrong))
}
let bad = Double(same.filter { $0 < 0.363 }.count) / Double(same.count), wrong = Double(diff.filter { $0 >= 0.363 }.count) / Double(diff.count)
guard cache.count > 500, bad < 0.05, wrong < 0.01 else { print("ТЕКСЕРУДЕН ӨТПЕДІ"); exit(1) }
print("OK")
