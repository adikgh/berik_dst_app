// iPhone-дағы FaceEngine-нің үлгілерін файлға шығару: android.py соларды Android-тың үлгілерімен салыстырады.
// Іске қосу: facedump <SFace.mlmodelc> <lfw папкасы> <pairs.txt> <неше жұп> <шығатын файл>
import CoreGraphics
import Foundation
import ImageIO

let args = CommandLine.arguments
let engine = try FaceEngine(modelURL: URL(fileURLWithPath: args[1]))
let limit = Int(args[4])!
let lines = try String(contentsOfFile: args[3], encoding: .utf8).split(separator: "\n").map { $0.split(separator: "\t").map(String.init) }
func step(_ l: [[String]]) -> [[String]] { let k = max(1, l.count / limit); return l.enumerated().filter { $0.offset % k == 0 }.map { $0.element } }
var names = Set<String>()
for l in step(lines.filter { $0.count == 3 }) { names.insert("\(l[0]) \(l[1])"); names.insert("\(l[0]) \(l[2])") }
for l in step(lines.filter { $0.count == 4 }) { names.insert("\(l[0]) \(l[1])"); names.insert("\(l[2]) \(l[3])") }
var out = ""
for n in names.sorted() {
  let p = n.split(separator: " ").map(String.init)
  let path = "\(args[2])/\(p[0])/\(p[0])_\(String(format: "%04d", Int(p[1])!)).jpg"
  guard let s = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil), let img = CGImageSourceCreateImageAtIndex(s, 0, nil) else { continue }
  let mid = CGPoint(x: img.width / 2, y: img.height / 2)
  let f = FaceEngine.detect(img).min { hypot($0.box.midX - mid.x, $0.box.midY - mid.y) < hypot($1.box.midX - mid.x, $1.box.midY - mid.y) }
  guard let f, let v = engine.embed(img, f) else { continue }
  out += "\(n) \(f.turn) \(f.box.width) " + v.map { "\($0)" }.joined(separator: " ") + "\n"
}
try out.write(toFile: args[5], atomically: true, encoding: .utf8)
print("жазылды: \(out.split(separator: "\n").count) / \(names.count)")
