// Original parametric vector artwork. Offline development tool; no app target.
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let rgb = CGColorSpace(name: CGColorSpace.sRGB)!
func ink(_ v: Int) -> CGColor {
  CGColor(colorSpace: rgb, components: [16, 8, 0].map { CGFloat((v >> $0) & 255) / 255 } + [1])!
}
let box = CGRect(x: 0, y: 0, width: 1024, height: 1024)
for mark in ["A-Counterpoint", "B-Margins", "C-Confluence"] {
  let g = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 4096, space: rgb,
                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
  g.translateBy(x: 0, y: 1024)
  g.scaleBy(x: 1, y: -1)
  func wash(_ a: Int, _ b: Int, y: CGFloat = 0, end: CGFloat = 1024) {
    let gradient = CGGradient(colorsSpace: rgb, colors: [ink(a), ink(b)] as CFArray, locations: nil)!
    g.drawLinearGradient(gradient, start: CGPoint(x: 380, y: y), end: CGPoint(x: 630, y: end),
                         options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
  }
  func shadow(_ alpha: CGFloat = 0.23) {
    g.setShadow(offset: CGSize(width: 0, height: -16), blur: 34, color: ink(0x111736).copy(alpha: alpha))
  }
  func fill(_ path: CGPath, _ a: Int, _ b: Int) {
    g.saveGState()
    shadow()
    g.addPath(path)
    g.setFillColor(ink(b))
    g.fillPath()
    g.restoreGState()
    g.saveGState()
    g.addPath(path)
    g.clip()
    wash(a, b, y: path.boundingBox.minY, end: path.boundingBox.maxY)
    g.restoreGState()
  }
  func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
  if mark.hasPrefix("A") {
    wash(0x2155CB, 0x102359)
    // Opposite speech turns cut a single rising channel through a round silhouette.
    let wing = CGMutablePath()
    wing.move(to: p(181, 558))
    wing.addCurve(to: p(745, 273), control1: p(138, 231), control2: p(503, 53))
    wing.addCurve(to: p(592, 430), control1: p(707, 366), control2: p(661, 405))
    wing.addLine(to: p(404, 502))
    wing.addCurve(to: p(186, 738), control1: p(310, 539), control2: p(262, 678))
    wing.addQuadCurve(to: p(174, 719), control: p(164, 751))
    wing.addQuadCurve(to: p(181, 558), control: p(194, 629))
    wing.closeSubpath()
    fill(wing, 0xFFFFFF, 0xD7F4FF)
    var flip = CGAffineTransform(translationX: 1024, y: 1024).rotated(by: .pi)
    fill(wing.copy(using: &flip)!, 0x9BFFEF, 0x32DCC3)
  } else if mark.hasPrefix("B") {
    wash(0xFFDA91, 0xFF905B)
    // Two folded quotation tabs bookend a circular dot.
    for invert in [false, true] {
      let q = CGMutablePath()
      q.move(to: p(432, 189))
      q.addLine(to: p(432, 344))
      q.addCurve(to: p(305, 512), control1: p(355, 344), control2: p(305, 421))
      q.addCurve(to: p(432, 680), control1: p(305, 603), control2: p(355, 680))
      q.addLine(to: p(432, 835))
      q.addCurve(to: p(147, 512), control1: p(241, 835), control2: p(147, 660))
      q.addCurve(to: p(432, 189), control1: p(147, 364), control2: p(241, 189))
      q.closeSubpath()
      var mirror = CGAffineTransform(translationX: 1024, y: 1024).rotated(by: .pi)
      fill(invert ? q.copy(using: &mirror)! : q, invert ? 0x944258 : 0x432349, invert ? 0x542044 : 0x241232)
    }
    fill(CGPath(ellipseIn: box.insetBy(dx: 405, dy: 405), transform: nil), 0xFFFFFF, 0xFFF0DE)
  } else {
    wash(0x502D8E, 0x1E143D)
    // The two tributaries join a single decision stem.
    let arm = CGMutablePath()
    arm.move(to: p(248, 250))
    arm.addCurve(to: p(512, 720), control1: p(248, 539), control2: p(512, 436))
    arm.addLine(to: p(512, 778))
    var mirror = CGAffineTransform(translationX: 1024, y: 0).scaledBy(x: -1, y: 1)
    let river = arm.copy(strokingWithWidth: 154, lineCap: .round, lineJoin: .round, miterLimit: 1)
    fill(river.copy(using: &mirror)!, 0xF9A897, 0xE9567B)
    fill(river, 0xFFFDEE, 0xFFDFA4)
    fill(CGPath(ellipseIn: CGRect(x: 432, y: 218, width: 160, height: 160), transform: nil), 0xFFFFFF, 0xFFDFA4)
  }
  let output = URL(fileURLWithPath: "docs/previews/icons/\(mark).png")
  let dst = CGImageDestinationCreateWithURL(output as CFURL, UTType.png.identifier as CFString, 1, nil)!
  CGImageDestinationAddImage(dst, g.makeImage()!, nil)
  precondition(CGImageDestinationFinalize(dst))
}
