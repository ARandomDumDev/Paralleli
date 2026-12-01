// SPDX-License-Identifier: GPL-2.0-or-later
// Draws the Paralleli app icon:
// `xcrun swift scripts/make_icon.swift ios/Sources/Assets.xcassets/AppIcon.appiconset/icon.png`
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let size = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon.png"
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!

let background: [CGFloat] = [0.07, 0.11, 0.09, 1]
ctx.setFillColor(CGColor(colorSpace: space, components: background)!)
ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))

func fillRoundedRect(_ rect: CGRect, radius: CGFloat, color: [CGFloat]) {
    let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.addPath(path)
    ctx.setFillColor(CGColor(colorSpace: space, components: color)!)
    ctx.fillPath()
}

// A quiet machine-frame mark with two parallel lanes and one live-state signal.
let frameColor: [CGFloat] = [0.88, 0.88, 0.79, 1]
let green: [CGFloat] = [0.68, 0.82, 0.55, 1]
let orange: [CGFloat] = [0.91, 0.62, 0.34, 1]
fillRoundedRect(CGRect(x: 176, y: 176, width: 672, height: 672), radius: 126, color: frameColor)
fillRoundedRect(CGRect(x: 208, y: 208, width: 608, height: 608), radius: 98, color: background)
fillRoundedRect(CGRect(x: 342, y: 310, width: 72, height: 404), radius: 36, color: green)
fillRoundedRect(CGRect(x: 478, y: 270, width: 72, height: 484), radius: 36, color: green)
fillRoundedRect(CGRect(x: 614, y: 334, width: 92, height: 92), radius: 26, color: orange)

let url = URL(fileURLWithPath: out)
let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
guard CGImageDestinationFinalize(dest) else { fatalError("could not write \(out)") }
