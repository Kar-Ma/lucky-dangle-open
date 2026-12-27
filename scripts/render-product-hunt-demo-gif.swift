#!/usr/bin/env swift
import AVFoundation
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

guard CommandLine.arguments.count == 3 else {
    fputs("usage: render-product-hunt-demo-gif.swift input.mp4 output.gif\n", stderr)
    exit(2)
}

let inputURL = URL(fileURLWithPath: CommandLine.arguments[1])
let outputURL = URL(fileURLWithPath: CommandLine.arguments[2])

// Product Hunt recommends 1270 × 760 for gallery media. The source recording is
// slightly narrower, so it is fitted without cropping and centered on a blue
// canvas that blends into the desktop background.
let outputWidth = 1270
let outputHeight = 760
let sampleFramesPerSecond = 6.0
let playbackFrameDelay = 0.10
// Rotate the source sequence so the GIF poster frame is a fully visible
// Nimbu-mirchi. The source's near-empty reset remains inside the loop, while
// the last frame flows directly back into the opening charm pose.
let sourceSegments = [
    (start: 4.30, end: 27.20),
    (start: 1.70, end: 4.30),
]
let frameTimes = sourceSegments.flatMap { segment in
    let count = Int(floor((segment.end - segment.start) * sampleFramesPerSecond))
    return (0..<count).map { index in
        segment.start + Double(index) / sampleFramesPerSecond
    }
}
let frameCount = frameTimes.count

let asset = AVURLAsset(url: inputURL)
let generator = AVAssetImageGenerator(asset: asset)
generator.appliesPreferredTrackTransform = true
generator.maximumSize = CGSize(width: outputWidth, height: outputHeight)
let tolerance = CMTime(seconds: 0.5 / sampleFramesPerSecond, preferredTimescale: 600)
generator.requestedTimeToleranceBefore = tolerance
generator.requestedTimeToleranceAfter = tolerance

guard let destination = CGImageDestinationCreateWithURL(
    outputURL as CFURL,
    UTType.gif.identifier as CFString,
    frameCount,
    nil
) else {
    fputs("could not create GIF destination\n", stderr)
    exit(1)
}

CGImageDestinationSetProperties(destination, [
    kCGImagePropertyGIFDictionary: [
        kCGImagePropertyGIFLoopCount: 0,
    ],
] as CFDictionary)

let frameProperties: [CFString: Any] = [
    kCGImagePropertyGIFDictionary: [
        kCGImagePropertyGIFDelayTime: playbackFrameDelay,
        kCGImagePropertyGIFUnclampedDelayTime: playbackFrameDelay,
    ],
]

let colorSpace = CGColorSpaceCreateDeviceRGB()
let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
let background = CGColor(red: 0.0 / 255.0, green: 36.0 / 255.0, blue: 108.0 / 255.0, alpha: 1.0)

for (index, seconds) in frameTimes.enumerated() {
    autoreleasepool {
        let time = CMTime(seconds: seconds, preferredTimescale: 600)

        do {
            let sourceImage = try generator.copyCGImage(at: time, actualTime: nil)
            let scale = min(
                CGFloat(outputWidth) / CGFloat(sourceImage.width),
                CGFloat(outputHeight) / CGFloat(sourceImage.height)
            )
            let drawWidth = CGFloat(sourceImage.width) * scale
            let drawHeight = CGFloat(sourceImage.height) * scale
            let drawRect = CGRect(
                x: (CGFloat(outputWidth) - drawWidth) / 2,
                y: (CGFloat(outputHeight) - drawHeight) / 2,
                width: drawWidth,
                height: drawHeight
            )

            guard let context = CGContext(
                data: nil,
                width: outputWidth,
                height: outputHeight,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: colorSpace,
                bitmapInfo: bitmapInfo.rawValue
            ) else {
                throw NSError(domain: "GIFRender", code: 1, userInfo: [NSLocalizedDescriptionKey: "Could not create frame context"])
            }

            context.setFillColor(background)
            context.fill(CGRect(x: 0, y: 0, width: outputWidth, height: outputHeight))
            context.interpolationQuality = .high
            context.draw(sourceImage, in: drawRect)

            guard let renderedFrame = context.makeImage() else {
                throw NSError(domain: "GIFRender", code: 2, userInfo: [NSLocalizedDescriptionKey: "Could not render frame"])
            }
            CGImageDestinationAddImage(destination, renderedFrame, frameProperties as CFDictionary)

            if index % 30 == 0 || index == frameCount - 1 {
                print("frame \(index + 1)/\(frameCount)")
            }
        } catch {
            fputs("frame \(index): \(error)\n", stderr)
            exit(1)
        }
    }
}

guard CGImageDestinationFinalize(destination) else {
    fputs("could not finalize GIF\n", stderr)
    exit(1)
}

print("wrote \(outputURL.path)")
