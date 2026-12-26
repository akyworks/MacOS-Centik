// Logoyu çizer: swift logo/ciz.swift <mavi|turuncu> <çıktı.icns>
import AppKit

let renk = CommandLine.arguments[1], cikti = URL(fileURLWithPath: CommandLine.arguments[2])
func r(_ h: Int) -> CGColor { CGColor(srgbRed: CGFloat(h >> 16 & 255) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1) }
let zemin = renk == "turuncu" ? [r(0xFFB45C), r(0xF2545B), r(0x8E2A7E)] : [r(0x5CC8FF), r(0x3A6BF0), r(0x3B1F9E)]

func ciz(_ boy: Int) -> Data {
    let c = CGContext(data: nil, width: boy, height: boy, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let o = CGFloat(boy) / 1024
    c.scaleBy(x: o, y: o)
    let kare = CGRect(x: 100, y: 100, width: 824, height: 824)
    let govde = NSBezierPath(roundedRect: kare, xRadius: 186, yRadius: 186).cgPath
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -12 * o), blur: 28 * o, color: CGColor(gray: 0, alpha: 0.35))
    c.addPath(govde); c.setFillColor(zemin[1]); c.fillPath()
    c.restoreGState()
    c.addPath(govde); c.clip()
    c.drawLinearGradient(CGGradient(colorsSpace: nil, colors: zemin as CFArray, locations: [0, 0.5, 1])!,
                         start: CGPoint(x: 250, y: 924), end: CGPoint(x: 774, y: 100), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    // Üst kenardan sarkan panel: üst köşeleri dışa, alt köşeleri içe yuvarlak.
    let sol: CGFloat = 262, sag: CGFloat = 762, ust: CGFloat = 924, alt: CGFloat = 446, d: CGFloat = 52, y: CGFloat = 112
    let p = CGMutablePath()
    p.move(to: CGPoint(x: sol - d, y: ust))
    p.addQuadCurve(to: CGPoint(x: sol, y: ust - d), control: CGPoint(x: sol, y: ust))
    p.addArc(tangent1End: CGPoint(x: sol, y: alt), tangent2End: CGPoint(x: sag, y: alt), radius: y)
    p.addArc(tangent1End: CGPoint(x: sag, y: alt), tangent2End: CGPoint(x: sag, y: ust), radius: y)
    p.addLine(to: CGPoint(x: sag, y: ust - d))
    p.addQuadCurve(to: CGPoint(x: sag + d, y: ust), control: CGPoint(x: sag, y: ust))
    p.closeSubpath()
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -14 * o), blur: 50 * o, color: CGColor(gray: 0, alpha: 0.45))
    c.addPath(p); c.setFillColor(CGColor(gray: 0.03, alpha: 1)); c.fillPath()
    c.restoreGState()
    // Panelin içindeki üç gösterge.
    for (i, (dolu, renk)) in [(0.82, r(0x5BE37D)), (0.55, r(0xFFFFFF)), (0.34, r(0xFFC04D))].enumerated() {
        let b = CGRect(x: 342, y: 748 - CGFloat(i) * 98, width: 340, height: 40)
        c.addPath(CGPath(roundedRect: b, cornerWidth: 20, cornerHeight: 20, transform: nil)); c.setFillColor(CGColor(gray: 1, alpha: 0.2)); c.fillPath()
        c.addPath(CGPath(roundedRect: CGRect(x: b.minX, y: b.minY, width: b.width * dolu, height: b.height), cornerWidth: 20, cornerHeight: 20, transform: nil))
        c.setFillColor(renk); c.fillPath()
    }
    return NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!
}

let set = FileManager.default.temporaryDirectory.appendingPathComponent("centik-\(UUID().uuidString).iconset")
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for b in [16, 32, 128, 256, 512] {
    try ciz(b).write(to: set.appendingPathComponent("icon_\(b)x\(b).png"))
    try ciz(b * 2).write(to: set.appendingPathComponent("icon_\(b)x\(b)@2x.png"))
}
let i = Process()
i.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
i.arguments = ["-c", "icns", set.path, "-o", cikti.path]
try i.run(); i.waitUntilExit()
try FileManager.default.removeItem(at: set)
exit(i.terminationStatus)
