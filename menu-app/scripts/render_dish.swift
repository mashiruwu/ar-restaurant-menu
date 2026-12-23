// Draws a .usdz on a transparent background. Usage: render_dish <file.usdz> <out.png>
import SceneKit
import AppKit
let a = CommandLine.arguments
let scene = try! SCNScene(url: URL(filePath: a[1]))
let (lo, hi) = scene.rootNode.boundingBox
let size = SCNVector3(hi.x - lo.x, hi.y - lo.y, hi.z - lo.z); print("size", size)
let r = max(size.x, max(size.y, size.z)), c = SCNVector3((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, (lo.z + hi.z) / 2)
let cam = SCNNode(); cam.camera = SCNCamera(); cam.camera!.zNear = 0.001; cam.camera!.zFar = 1000; cam.camera!.fieldOfView = 40
cam.position = SCNVector3(c.x + r * 0.75, c.y + r * 0.75, c.z + r * 1.17); cam.look(at: c); scene.rootNode.addChildNode(cam)
scene.background.contents = NSColor.clear
scene.lightingEnvironment.contents = NSColor.white; scene.lightingEnvironment.intensity = 1.5
let key = SCNNode(); key.light = SCNLight(); key.light!.type = .directional; key.light!.intensity = 1100; key.eulerAngles = SCNVector3(-0.9, 0.6, 0); scene.rootNode.addChildNode(key)
let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil); renderer.scene = scene; renderer.pointOfView = cam
let image = renderer.snapshot(atTime: 0, with: CGSize(width: 800, height: 800), antialiasingMode: .multisampling4X)
try! NSBitmapImageRep(data: image.tiffRepresentation!)!.representation(using: .png, properties: [:])!.write(to: URL(filePath: a[2]))
