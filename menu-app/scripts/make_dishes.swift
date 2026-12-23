// Builds the sample dishes in code, at real size (1 unit = 1 metre), and saves each as .usdz.
// Usage: swift make_dishes.swift <out-dir>
import AppKit
import SceneKit

func paint(_ hex: UInt32, rough: CGFloat = 0.6, metal: CGFloat = 0, alpha: CGFloat = 1) -> SCNMaterial {
    let m = SCNMaterial(); m.lightingModel = .physicallyBased
    m.diffuse.contents = NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
    m.roughness.contents = NSColor(white: rough, alpha: 1); m.metalness.contents = NSColor(white: metal, alpha: 1)
    if alpha < 1 { m.transparency = alpha; m.blendMode = .alpha }
    m.isDoubleSided = true
    return m
}
/// Turns an outline (radius, height) around the vertical axis; `wave` ruffles the rim.
func lathe(_ profile: [(Double, Double)], _ material: SCNMaterial, segments: Int = 72, wave: (Double, Double) -> (Double, Double) = { _, _ in (0, 0) }) -> SCNNode {
    var points: [SCNVector3] = [], index: [Int32] = []
    for (row, p) in profile.enumerated() { for s in 0...segments {
        let a = Double(s) / Double(segments) * 2 * .pi, w = wave(a, Double(row) / Double(profile.count - 1)), r = max(p.0 + w.0, 0)
        points.append(SCNVector3(r * cos(a), p.1 + w.1, r * sin(a)))
    } }
    let n = segments + 1
    for row in 0..<(profile.count - 1) { for s in 0..<segments {
        let a = Int32(row * n + s), b = Int32((row + 1) * n + s)
        index += [a, b, a + 1, a + 1, b, b + 1]
    } }
    var normals = [SIMD3<Double>](repeating: .zero, count: points.count)
    func v(_ i: Int32) -> SIMD3<Double> { let p = points[Int(i)]; return SIMD3(Double(p.x), Double(p.y), Double(p.z)) }
    for t in stride(from: 0, to: index.count, by: 3) {
        let (a, b, c) = (v(index[t]), v(index[t + 1]), v(index[t + 2])), u = b - a, w = c - a
        let k = SIMD3(u.y * w.z - u.z * w.y, u.z * w.x - u.x * w.z, u.x * w.y - u.y * w.x)
        for i in 0..<3 { normals[Int(index[t + i])] += k }
    }
    for row in 0..<profile.count { let sum = normals[row * n] + normals[row * n + segments]; normals[row * n] = sum; normals[row * n + segments] = sum } // no seam
    let unit = normals.map { k -> SCNVector3 in let l = max((k * k).sum().squareRoot(), 1e-12); return SCNVector3(k.x / l, k.y / l, k.z / l) }
    let g = SCNGeometry(sources: [SCNGeometrySource(vertices: points), SCNGeometrySource(normals: unit)], elements: [SCNGeometryElement(indices: index, primitiveType: .triangles)])
    g.materials = [material]; return SCNNode(geometry: g)
}
/// A rounded disc: the base of buns, patties and rolls.
func disc(_ r: Double, _ h: Double, round: Double, _ m: SCNMaterial, wave: @escaping (Double, Double) -> (Double, Double) = { _, _ in (0, 0) }) -> SCNNode {
    var p: [(Double, Double)] = [(0, 0), (r - round, 0)]
    for i in 1...8 { let a = Double(i) / 8 * .pi / 2; p.append((r - round + sin(a) * round, round - cos(a) * round)) }
    for i in 0...8 { let a = Double(i) / 8 * .pi / 2; p.append((r - round + cos(a) * round, h - round + sin(a) * round)) }
    p.append((0, h)); return lathe(p, m, wave: wave)
}
extension SCNNode {
    func at(_ x: Double, _ y: Double, _ z: Double, turn: Double = 0, tilt: Double = 0) -> SCNNode { position = SCNVector3(x, y, z); eulerAngles = SCNVector3(tilt, turn, 0); return self }
}
func box(_ w: Double, _ h: Double, _ l: Double, _ r: Double, _ m: SCNMaterial) -> SCNNode { let g = SCNBox(width: w, height: h, length: l, chamferRadius: r); g.chamferSegmentCount = 8; g.materials = [m]; return SCNNode(geometry: g) }
func ball(_ r: Double, _ m: SCNMaterial, flat: Double = 1) -> SCNNode { let g = SCNSphere(radius: r); g.segmentCount = 28; g.materials = [m]; let n = SCNNode(geometry: g); n.scale = SCNVector3(1, flat, 1); return n }
func plate(_ r: Double, _ hex: UInt32 = 0xF7F3EC) -> SCNNode {
    lathe([(0, 0.002), (r * 0.55, 0.002), (r * 0.6, 0), (r * 0.64, 0.002), (r * 0.8, 0.010), (r, 0.017), (r + 0.001, 0.0185), (r - 0.002, 0.0195), (r * 0.8, 0.0135), (r * 0.66, 0.0065), (0, 0.006)], paint(hex, rough: 0.4))
}
var seed: UInt64 = 7
func random(_ a: Double, _ b: Double) -> Double { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return a + (b - a) * Double(seed >> 40) / Double(1 << 24) }

func burger() -> SCNNode {
    let n = SCNNode(); n.addChildNode(plate(0.115))
    let bun = paint(0xC97A2C, rough: 0.6), top = 0.006
    n.addChildNode(disc(0.052, 0.018, round: 0.008, bun).at(0, top, 0))
    n.addChildNode(disc(0.058, 0.004, round: 0.0018, paint(0x6DAA3A, rough: 0.55)) { a, t in let k = max(0, 1 - abs(t - 0.5) * 2.2); return (sin(a * 9) * 0.003 * k, sin(a * 14) * 0.0035 * k) }.at(0, top + 0.018, 0))
    for i in 0..<3 { let a = Double(i) * 2.1; n.addChildNode(disc(0.026, 0.005, round: 0.002, paint(0xD8402F, rough: 0.35)).at(cos(a) * 0.026, top + 0.0225, sin(a) * 0.026)) }
    n.addChildNode(disc(0.055, 0.019, round: 0.008, paint(0x5B3220, rough: 0.85)) { a, t in (sin(a * 17 + t * 9) * 0.0008, sin(a * 11) * 0.0004) }.at(0, top + 0.0275, 0))
    n.addChildNode(box(0.092, 0.0032, 0.092, 0.0012, paint(0xF6B22E, rough: 0.35)).at(0, top + 0.0482, 0, turn: 0.5))
    var dome: [(Double, Double)] = [(0, 0), (0.046, 0)]
    for i in 0...20 { let a = -0.5 + Double(i) / 20 * (.pi / 2 + 0.5); dome.append((0.047 + cos(a) * 0.007 - (1 - cos(max(a, 0))) * 0.047, 0.004 + (a < 0 ? sin(a) * 0.004 : sin(a) * 0.034))) }
    dome.append((0, 0.038)); n.addChildNode(lathe(dome, bun).at(0, top + 0.05, 0))
    for _ in 0..<46 {
        let a = random(0, 6.28), r = random(0.002, 0.036), y = 0.038 - pow(r / 0.054, 2.6) * 0.034
        let s = ball(0.0015, paint(0xF9E6BC, rough: 0.5), flat: 0.6).at(cos(a) * r, top + 0.05 + y, sin(a) * r, turn: random(0, 3)); s.scale = SCNVector3(1.5, 0.6, 0.9); n.addChildNode(s)
    }
    for i in 0..<9 { n.addChildNode(box(0.007, 0.007, random(0.045, 0.06), 0.0012, paint(0xF0BE52, rough: 0.6)).at(0.076 + random(-0.007, 0.007), 0.012 + Double(i / 4) * 0.0065, random(-0.022, 0.022), turn: random(-0.7, 0.7))) }
    return n
}
func cake() -> SCNNode {
    let n = SCNNode(); n.addChildNode(plate(0.09, 0xE6EEF4))
    func wedge(_ r: Double, _ h: Double, _ m: SCNMaterial, _ y: Double) -> SCNNode {
        let p = NSBezierPath(); p.flatness = 0.0003; p.move(to: .zero); p.line(to: CGPoint(x: r, y: 0))
        for i in 1...24 { let a = Double(i) / 24 * 0.78; p.line(to: CGPoint(x: cos(a) * r, y: sin(a) * r)) }
        p.close(); let s = SCNShape(path: p, extrusionDepth: h); s.materials = [m]
        let k = SCNNode(geometry: s); k.eulerAngles = SCNVector3(-Double.pi / 2, 0, 0); k.position = SCNVector3(-r * 0.55, y + h / 2, r * 0.22); return k
    }
    let sponge = paint(0xE58F35, rough: 0.9), choc = paint(0x4A2517, rough: 0.6); var y = 0.0068
    for i in 0..<3 { n.addChildNode(wedge(0.098, 0.017, sponge, y)); y += 0.017; if i < 2 { n.addChildNode(wedge(0.0985, 0.004, choc, y)); y += 0.004 } }
    n.addChildNode(wedge(0.101, 0.006, choc, y)); y += 0.006
    for i in 0..<16 { let c: [UInt32] = [0xF7D36B, 0xFFFFFF, 0xE9608A]; let d = random(0.02, 0.085), a = random(0.12, 0.66); let s = box(0.006, 0.0016, 0.0016, 0.0007, paint(c[i % 3])).at(-0.0539 + cos(a) * d, y + 0.0006, 0.0216 - sin(a) * d, turn: random(0, 3)); n.addChildNode(s) }
    n.addChildNode(ball(0.0095, paint(0xC4172C, rough: 0.12)).at(0.012, y + 0.0085, -0.004))
    let stem = SCNCylinder(radius: 0.0006, height: 0.022); stem.materials = [paint(0x4F7A2C)]; let k = SCNNode(geometry: stem); k.position = SCNVector3(0.014, y + 0.026, -0.004); k.eulerAngles = SCNVector3(0, 0, -0.25); n.addChildNode(k)
    return n
}
func sushi() -> SCNNode {
    let n = SCNNode(), wood = paint(0xA9703F, rough: 0.6)
    n.addChildNode(box(0.24, 0.012, 0.13, 0.003, wood).at(0, 0.02, 0)); for x in [-0.08, 0.08] { n.addChildNode(box(0.014, 0.015, 0.12, 0.002, paint(0x8D5A30)).at(x, 0.0075, 0)) }
    let rice = paint(0xFBF8F0, rough: 0.75), salmon = paint(0xF9793F, rough: 0.28), fat = paint(0xFFD9BF, rough: 0.35), nori = paint(0x16261C, rough: 0.5); let y = 0.026
    for i in 0..<3 {
        let x = -0.088 + Double(i) * 0.036; n.addChildNode(box(0.024, 0.02, 0.05, 0.009, rice).at(x, y + 0.01, -0.026)); n.addChildNode(box(0.028, 0.008, 0.062, 0.0039, salmon).at(x, y + 0.0225, -0.026))
        for s in -2...2 { n.addChildNode(box(0.0245, 0.0006, 0.0016, 0.0002, fat).at(x, y + 0.0266, -0.026 + Double(s) * 0.0105, turn: 0.35)) }
    }
    for i in 0..<5 {
        let x = -0.09 + Double(i) * 0.034, z = 0.034; n.addChildNode(disc(0.0145, 0.022, round: 0.001, nori).at(x, y, z)); n.addChildNode(disc(0.0132, 0.0014, round: 0.0006, rice).at(x, y + 0.0212, z))
        n.addChildNode(disc(0.0052, 0.0013, round: 0.0005, i % 2 == 0 ? salmon : paint(0x8CC152, rough: 0.4)).at(x, y + 0.0222, z))
    }
    n.addChildNode(ball(0.012, paint(0x9CC25B, rough: 0.8), flat: 0.75).at(0.094, y + 0.006, 0.034))
    for i in 0..<4 { n.addChildNode(disc(0.011, 0.0022, round: 0.001, paint(0xF9B0A6, rough: 0.4)) { a, _ in (sin(a * 3) * 0.0012, sin(a * 2) * 0.0012) }.at(0.062 + Double(i) * 0.012, y + 0.0015 + Double(i) * 0.0014, -0.03 + Double(i % 2) * 0.006, turn: Double(i))) }
    let dish = lathe([(0, 0.001), (0.02, 0.001), (0.028, 0.014), (0.0265, 0.014), (0.019, 0.003), (0, 0.003)], paint(0x27343B, rough: 0.2)); n.addChildNode(dish.at(0.158, 0, 0.01))
    n.addChildNode(disc(0.0225, 0.001, round: 0.0004, paint(0x2A1109, rough: 0.05)).at(0.158, 0.0075, 0.01)); return n
}
func lemonade() -> SCNNode {
    let n = SCNNode()
    n.addChildNode(lathe([(0, 0.0065), (0.0306, 0.0065), (0.0338, 0.106), (0, 0.106)], paint(0xFFC928, rough: 0.12, alpha: 0.93)))
    for (x, y, z, t) in [(-0.009, 0.1, 0.008, 0.3), (0.012, 0.103, -0.006, 0.9), (-0.006, 0.104, -0.014, 0.1)] { n.addChildNode(box(0.018, 0.018, 0.018, 0.003, paint(0xF2FAFF, rough: 0.08, alpha: 0.7)).at(x, y, z, turn: t, tilt: 0.25)) }
    for (x, r, tilt) in [(0.027, 0.02, 0.0)] {
        let s = SCNNode(); s.addChildNode(disc(r, 0.004, round: 0.0012, paint(0xF6B51E, rough: 0.45))); s.addChildNode(disc(r * 0.88, 0.0046, round: 0.0005, paint(0xFFF3C4, rough: 0.5)).at(0, -0.0003, 0))
        for i in 0..<8 { let a = Double(i) / 8 * 6.283; let w = box(r * 0.62, 0.0052, r * 0.36, 0.0014, paint(0xFBD34B, rough: 0.35)).at(cos(a) * r * 0.48, 0.002, sin(a) * r * 0.48, turn: -a); n.name = nil; s.addChildNode(w) }
        s.eulerAngles = SCNVector3(Double.pi / 2, tilt, 0); s.position = SCNVector3(x, 0.126, 0.0); n.addChildNode(s)
    }
    let straw = SCNCylinder(radius: 0.0032, height: 0.165); straw.materials = [paint(0xE4573D, rough: 0.5)]; let k = SCNNode(geometry: straw); k.position = SCNVector3(-0.008, 0.095, 0); k.eulerAngles = SCNVector3(0, 0, 0.17); n.addChildNode(k)
    for (i, a) in [0.4, 1.5, 2.6].enumerated() { let leaf = ball(0.009, paint(0x4E9A45, rough: 0.55)); leaf.scale = SCNVector3(1.25, 0.14, 0.62); leaf.position = SCNVector3(-0.01 + cos(a) * 0.009, 0.117 + Double(i) * 0.002, 0.012 + sin(a) * 0.006); leaf.eulerAngles = SCNVector3(0.25, a, 0.3); n.addChildNode(leaf) }
    n.addChildNode(lathe([(0, 0), (0.031, 0), (0.0335, 0.004), (0.036, 0.13), (0.0345, 0.13), (0.0312, 0.006), (0, 0.005)], paint(0xDDEFF5, rough: 0.05, alpha: 0.22)))
    return n
}
let out = URL(filePath: CommandLine.arguments[1])
for (name, make) in [("burger", burger), ("cake", cake), ("sushi", sushi), ("lemonade", lemonade)] {
    let scene = SCNScene(); let dish = make(); dish.name = name; scene.rootNode.addChildNode(dish)
    let url = out.appending(path: "\(name).usdz"); try? FileManager.default.removeItem(at: url)
    print(name, scene.write(to: url, options: nil, delegate: nil, progressHandler: nil), (try? FileManager.default.attributesOfItem(atPath: url.path())[.size]) ?? 0)
}
