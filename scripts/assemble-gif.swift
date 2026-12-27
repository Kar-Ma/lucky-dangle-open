#!/usr/bin/env swift
import Foundation
import ImageIO
import UniformTypeIdentifiers

guard CommandLine.arguments.count >= 5 else {
    fputs("usage: assemble-gif.swift output.gif delay-seconds loop-count frame.png...\n", stderr)
    exit(2)
}

let outputURL = URL(fileURLWithPath: CommandLine.arguments[1])
guard let delay = Double(CommandLine.arguments[2]),
      let loopCount = Int(CommandLine.arguments[3]) else {
    fputs("invalid delay or loop count\n", stderr)
    exit(2)
}
let frameURLs = CommandLine.arguments.dropFirst(4).map(URL.init(fileURLWithPath:))

guard let destination = CGImageDestinationCreateWithURL(
    outputURL as CFURL,
    UTType.gif.identifier as CFString,
    frameURLs.count,
    nil
) else {
    fputs("could not create GIF destination\n", stderr)
    exit(1)
}

let gifProperties: [CFString: Any] = [
    kCGImagePropertyGIFDictionary: [
        kCGImagePropertyGIFLoopCount: loopCount,
    ],
]
CGImageDestinationSetProperties(destination, gifProperties as CFDictionary)

let frameProperties: [CFString: Any] = [
    kCGImagePropertyGIFDictionary: [
        kCGImagePropertyGIFDelayTime: delay,
        kCGImagePropertyGIFUnclampedDelayTime: delay,
    ],
]

for frameURL in frameURLs {
    guard let source = CGImageSourceCreateWithURL(frameURL as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
        fputs("could not read \(frameURL.path)\n", stderr)
        exit(1)
    }
    CGImageDestinationAddImage(destination, image, frameProperties as CFDictionary)
}

guard CGImageDestinationFinalize(destination) else {
    fputs("could not finalize GIF\n", stderr)
    exit(1)
}

print("wrote \(outputURL.path)")
