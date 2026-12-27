import AppKit
import ImageIO
import UniformTypeIdentifiers
import CoreText

struct PhotoCrop: Codable, Equatable {
    var x = 0.5
    var y = 0.5
    var zoom = 1.0
    func rect(width: CGFloat, height: CGFloat) -> CGRect {
        let side = min(width, height) / min(6, max(1, zoom.isFinite ? zoom : 1))
        let cx = x.isFinite ? x : 0.5, cy = y.isFinite ? y : 0.5
        return CGRect(x: min(max(0, cx * width - side / 2), width - side),
                      y: min(max(0, cy * height - side / 2), height - side), width: side, height: side)
    }
}

enum LocketDesign: String, Codable, CaseIterable, Identifiable {
    case heart, oval, rectangle
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    init(from decoder: Decoder) throws {
        let value = try decoder.singleValueContainer().decode(String.self)
        self = Self(rawValue: value) ?? .heart
    }
}

struct PhotoCharmRecord: Codable {
    var version = 1
    var asset: String
    var crop: PhotoCrop
    var note: String
    var design: LocketDesign? = nil
}

struct PreparedPhoto {
    let data: Data
    let image: CGImage
}

enum PhotoImport {
    static func read(_ url: URL) throws -> PreparedPhoto {
        let count = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard count > 0, count <= 32 * 1024 * 1024 else { throw failure("Choose a photo smaller than 32 MB.") }
        return try prepare(Data(contentsOf: url))
    }
    static func failure(_ message: String) -> NSError {
        NSError(domain: "PhotoCharm", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }
    static func prepare(_ data: Data) throws -> PreparedPhoto {
        guard data.count <= 32 * 1024 * 1024,
              let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              let type = CGImageSourceGetType(source),
              [UTType.jpeg.identifier, UTType.png.identifier, UTType.heic.identifier, UTType.heif.identifier].contains(type as String),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let w = props[kCGImagePropertyPixelWidth] as? Int,
              let h = props[kCGImagePropertyPixelHeight] as? Int,
              w > 0, h > 0, Double(w) * Double(h) <= 100_000_000,
              CGImageSourceGetCount(source) == 1 else {
            throw failure("Choose a still JPEG, PNG or HEIC photo up to 100 megapixels.")
        }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 2048,
            kCGImageSourceShouldCacheImmediately: true]
        guard let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(data: nil, width: thumbnail.width, height: thumbnail.height,
                                  bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw failure("This photo could not be opened. Try a JPEG or PNG copy.")
        }
        // Opaque paper behind transparent inputs; normalize colour and orientation once.
        ctx.setFillColor(CGColor(red: 0.97, green: 0.95, blue: 0.90, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: thumbnail.width, height: thumbnail.height))
        ctx.draw(thumbnail, in: CGRect(x: 0, y: 0, width: thumbnail.width, height: thumbnail.height))
        guard let image = ctx.makeImage() else { throw failure("This photo could not be prepared.") }
        return PreparedPhoto(data: try png(image), image: image)
    }
    static func png(_ image: CGImage) throws -> Data {
        let data = NSMutableData()
        guard let target = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)
        else { throw failure("Could not save this photo.") }
        // No source metadata is copied to the app-owned image.
        CGImageDestinationAddImage(target, image, nil)
        guard CGImageDestinationFinalize(target) else { throw failure("Could not save this photo.") }
        return data as Data
    }
    static func cropped(_ image: CGImage, crop: PhotoCrop) -> NSImage {
        let rect = crop.rect(width: CGFloat(image.width), height: CGFloat(image.height))
        let cropped = image.cropping(to: rect) ?? image
        let side = min(512, cropped.width, cropped.height)
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return NSImage(cgImage: cropped, size: NSSize(width: cropped.width, height: cropped.height)) }
        context.interpolationQuality = .high
        context.draw(cropped, in: CGRect(x: 0, y: 0, width: side, height: side))
        return NSImage(cgImage: context.makeImage() ?? cropped, size: NSSize(width: side, height: side))
    }
}

struct PhotoPrintCollection: Codable {
    var version = 2
    var photos: [PhotoCharmRecord]
}
struct PhotoPrintDraft: Identifiable {
    var id = UUID()
    var asset: String?
    var photo: PreparedPhoto?
    var crop = PhotoCrop()
    var note = ""
}

final class PhotoCharmStore: ObservableObject {
    static let shared = PhotoCharmStore()
    @Published private(set) var revision = 0
    private var records: [String: PhotoCharmRecord] = [:]
    private var originals: [String: CGImage] = [:]
    private var thumbnails: [String: NSImage] = [:]
    private(set) var printRecords: [PhotoCharmRecord] = []
    let directory: URL

    init(directory: URL? = nil) {
        self.directory = directory ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("LuckyDangle/Photos", isDirectory: true)
        for charm in [Charm.photoPrint, .locket] {
            guard let bytes = try? Data(contentsOf: recordURL(charm.rawValue)) else { continue }
            let saved: [PhotoCharmRecord]
            if charm == .photoPrint, let collection = try? JSONDecoder().decode(PhotoPrintCollection.self, from: bytes), collection.version == 2 {
                saved = Array(collection.photos.prefix(7))
            } else if let record = try? JSONDecoder().decode(PhotoCharmRecord.self, from: bytes), record.version == 1 { saved = [record] }
            else { continue }
            for record in saved {
                guard UUID(uuidString: record.asset) != nil,
                      let source = CGImageSourceCreateWithURL(assetURL(record.asset) as CFURL, nil),
                      let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
                      let w = props[kCGImagePropertyPixelWidth] as? Int, let h = props[kCGImagePropertyPixelHeight] as? Int,
                      w > 0, h > 0, w <= 2048, h <= 2048,
                      let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { continue }
                originals[record.asset] = image; thumbnails[record.asset] = PhotoImport.cropped(image, crop: record.crop)
                if charm == .photoPrint { printRecords.append(record) } else { records[charm.rawValue] = record }
            }
        }
    }
    private func recordURL(_ key: String) -> URL { directory.appendingPathComponent(key + ".json") }
    private func assetURL(_ id: String) -> URL { directory.appendingPathComponent(id + ".png") }
    func record(_ charm: Charm, index: Int = 0) -> PhotoCharmRecord? {
        charm == .photoPrint ? (printRecords.isEmpty ? nil : printRecords[max(0, index) % printRecords.count]) : records[charm.rawValue]
    }
    var locketDesign: LocketDesign { record(.locket)?.design ?? .heart }
    func original(_ charm: Charm) -> CGImage? { record(charm).flatMap { originals[$0.asset] } }
    func original(asset: String?) -> CGImage? { asset.flatMap { originals[$0] } }
    func image(_ charm: Charm, index: Int = 0) -> NSImage? { record(charm, index: index).flatMap { thumbnails[$0.asset] } }
    func printDrafts() -> [PhotoPrintDraft] { printRecords.map { PhotoPrintDraft(asset: $0.asset, crop: $0.crop, note: $0.note) } }
    func savePrints(_ drafts: [PhotoPrintDraft]) throws {
        guard (1...7).contains(drafts.count) else { throw PhotoImport.failure("Choose between one and seven photos.") }
        guard drafts.allSatisfy({ PhotoFonts.noteFits($0.note) }) else { throw PhotoImport.failure("A shorter note will fit the paper better.") }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let old = printRecords, existing = Set(old.map(\.asset))
        var saved: [PhotoCharmRecord] = [], written: [String] = [], images: [String: CGImage] = [:]
        do {
            for draft in drafts {
                let id: String, image: CGImage
                if let photo = draft.photo {
                    id = UUID().uuidString; image = photo.image
                    try photo.data.write(to: assetURL(id), options: .atomic); written.append(id)
                } else if let asset = draft.asset, existing.contains(asset), let original = originals[asset] { id = asset; image = original }
                else { throw PhotoImport.failure("Choose a photo first.") }
                saved.append(PhotoCharmRecord(asset: id, crop: draft.crop, note: draft.note)); images[id] = image
            }
            try JSONEncoder().encode(PhotoPrintCollection(photos: saved)).write(to: recordURL(Charm.photoPrint.rawValue), options: .atomic)
        } catch { for id in written { try? FileManager.default.removeItem(at: assetURL(id)) }; throw error }
        printRecords = saved
        for record in saved {
            originals[record.asset] = images[record.asset]
            thumbnails[record.asset] = images[record.asset].map { PhotoImport.cropped($0, crop: record.crop) }
        }
        let retained = Set(saved.map(\.asset))
        for record in old where !retained.contains(record.asset) { clearAsset(record.asset) }
        revision += 1
    }
    func save(_ charm: Charm, photo: PreparedPhoto?, crop: PhotoCrop, note: String, design: LocketDesign? = nil) throws {
        if charm == .photoPrint {
            var drafts = printDrafts()
            let draft = PhotoPrintDraft(asset: record(charm)?.asset, photo: photo, crop: crop, note: note)
            if drafts.isEmpty { drafts = [draft] } else { drafts[0] = draft }
            try savePrints(drafts); return
        }
        guard charm == .locket, let image = photo?.image ?? original(charm) else { throw PhotoImport.failure("Choose a photo first.") }
        guard PhotoFonts.noteFits(note) else { throw PhotoImport.failure("A shorter note will fit the paper better.") }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let old = record(charm), id = photo == nil ? (old?.asset ?? UUID().uuidString) : UUID().uuidString
        if let photo { try photo.data.write(to: assetURL(id), options: .atomic) }
        let record = PhotoCharmRecord(asset: id, crop: crop, note: "", design: design ?? old?.design ?? .heart)
        do { try JSONEncoder().encode(record).write(to: recordURL(charm.rawValue), options: .atomic) }
        catch { if id != old?.asset { try? FileManager.default.removeItem(at: assetURL(id)) }; throw error }
        records[charm.rawValue] = record; originals[id] = image; thumbnails[id] = PhotoImport.cropped(image, crop: crop)
        if let old, old.asset != id { clearAsset(old.asset) }
        revision += 1
    }
    private func clearAsset(_ id: String) {
        try? FileManager.default.removeItem(at: assetURL(id)); originals.removeValue(forKey: id); thumbnails.removeValue(forKey: id)
    }
    func remove(_ charm: Charm) throws {
        let old = charm == .photoPrint ? printRecords : [record(charm)].compactMap { $0 }
        guard !old.isEmpty else { return }
        try FileManager.default.removeItem(at: recordURL(charm.rawValue))
        for record in old { clearAsset(record.asset) }
        if charm == .photoPrint { printRecords = [] } else { records.removeValue(forKey: charm.rawValue) }
        revision += 1
    }
}

enum PhotoFonts {
    static let loaded: Void = {
        if let url = AppResources.bundle.url(forResource: "Caveat", withExtension: "ttf") {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }()
    static func font(_ size: CGFloat) -> NSFont {
        _ = loaded
        return NSFont(name: "Caveat-Regular", size: size) ?? NSFont(name: "Caveat", size: size) ?? .systemFont(ofSize: size)
    }
    static func noteFits(_ note: String) -> Bool {
        note.count <= 24 && !note.contains(where: { $0.isNewline }) &&
        (note as NSString).size(withAttributes: [.font: font(10)]).width <= 70
    }
}
