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

let background: [CGFloat] = [0.025, 0.055, 0.095, 1]
ctx.setFillColor(CGColor(colorSpace: space, components: background)!)
ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))

// Three quiet wave lines and a small moon make the ocean-night identity legible at icon size.
let moon = CGPath(ellipseIn: CGRect(x: 724, y: 810, width: 92, height: 92), transform: nil)
ctx.addPath(moon)
ctx.setFillColor(CGColor(colorSpace: space, components: [0.63, 0.83, 0.93, 1])!)
ctx.fillPath()

ctx.setLineCap(.round)
ctx.setLineWidth(74)
let waves: [([CGFloat], CGFloat, CGFloat, CGFloat, CGFloat)] = [
    ([0.18, 0.43, 0.60, 1], 590, 684, 614, 484),
    ([0.25, 0.59, 0.76, 1], 734, 810, 748, 642),
    ([0.34, 0.76, 0.84, 1], 874, 940, 877, 791),
]
for (color, startY, controlY, endY, finishY) in waves {
    ctx.beginPath()
    ctx.move(to: CGPoint(x: 130, y: startY))
    ctx.addCurve(to: CGPoint(x: 894, y: endY),
                 control1: CGPoint(x: 350, y: controlY),
                 control2: CGPoint(x: 660, y: finishY))
    ctx.setStrokeColor(CGColor(colorSpace: space, components: color)!)
    ctx.strokePath()
}

let url = URL(fileURLWithPath: out)
let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
guard CGImageDestinationFinalize(dest) else { fatalError("could not write \(out)") }
