import Foundation
import CoreGraphics
import ImageIO

// Directly measure each blank eye disc: flood-fill the white interior from a
// seed, take the filled region's bounding box center, then verify by casting
// rays to the ring in 4 directions (they must be ~equal for a true center).
let path = CommandLine.arguments[1]
guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
      let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
    print("cannot load"); exit(1)
}
let w = img.width, h = img.height
let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8,
                    bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
let data = ctx.data!.bindMemory(to: UInt8.self, capacity: w * h * 4)

func isWhite(_ x: Int, _ y: Int) -> Bool {
    guard x >= 0, x < w, y >= 0, y < h else { return false }
    let i = (y * w + x) * 4
    let r = data[i], g = data[i + 1], b = data[i + 2], a = data[i + 3]
    return a > 230 && r > 215 && g > 215 && b > 215
}

func floodMeasure(seedX: Int, seedY: Int, label: String) {
    guard isWhite(seedX, seedY) else {
        print("\(label): seed (\(seedX),\(seedY)) is not white!"); return
    }
    var visited = [Bool](repeating: false, count: w * h)
    var stack = [(seedX, seedY)]
    visited[seedY * w + seedX] = true
    var minX = seedX, maxX = seedX, minY = seedY, maxY = seedY
    var count = 0
    while let (x, y) = stack.popLast() {
        count += 1
        minX = min(minX, x); maxX = max(maxX, x)
        minY = min(minY, y); maxY = max(maxY, y)
        for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
            let nx = x + dx, ny = y + dy
            guard nx >= 0, nx < w, ny >= 0, ny < h, !visited[ny * w + nx],
                  isWhite(nx, ny) else { continue }
            visited[ny * w + nx] = true
            stack.append((nx, ny))
        }
    }
    let cx = Double(minX + maxX) / 2, cy = Double(minY + maxY) / 2
    // radial self-check: distance to first non-white pixel in 4 directions
    func ray(_ dx: Int, _ dy: Int) -> Int {
        var x = Int(cx), y = Int(cy), d = 0
        while isWhite(x, y) { x += dx; y += dy; d += 1 }
        return d
    }
    let rL = ray(-1, 0), rR = ray(1, 0), rU = ray(0, -1), rD = ray(0, 1)
    print(String(format: "%@: bbox center (%.1f, %.1f)  fraction (%.4f, %.4f)  pixels %d",
                 label, cx, cy, cx / Double(w), cy / Double(h), count))
    print("   rays from center  left \(rL)  right \(rR)  up \(rU)  down \(rD)")
    print(String(format: "   suggested disc radius ~%.1f px (%.4f of width)",
                 Double(min(min(rL, rR), min(rU, rD))), Double(min(min(rL, rR), min(rU, rD))) / Double(w)))
}

// seeds: rough interior points of each blank disc
floodMeasure(seedX: 330, seedY: 360, label: "left ")
floodMeasure(seedX: 680, seedY: 360, label: "right")
