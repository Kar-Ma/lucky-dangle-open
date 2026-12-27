import XCTest
import AppKit
import ImageIO
import UniformTypeIdentifiers
@testable import LuckyDangle

final class PhotoCharmTests: XCTestCase {
    func sample() throws -> PreparedPhoto {
        let context = CGContext(data: nil, width: 320, height: 240, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(CGColor(red: 0.7, green: 0.2, blue: 0.1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 320, height: 240))
        return try PhotoImport.prepare(PhotoImport.png(context.makeImage()!))
    }
    func testCropClampsWithoutStretching() {
        let rect = PhotoCrop(x: 1, y: 0, zoom: 2).rect(width: 400, height: 200)
        XCTAssertEqual(rect, CGRect(x: 300, y: 0, width: 100, height: 100))
        let invalid = PhotoCrop(x: .nan, y: .infinity, zoom: -.infinity).rect(width: 400, height: 200)
        XCTAssertEqual(invalid, CGRect(x: 100, y: 0, width: 200, height: 200))
    }
    func testBadInputDoesNotDecode() {
        XCTAssertThrowsError(try PhotoImport.prepare(Data("not an image".utf8)))
        XCTAssertThrowsError(try PhotoImport.prepare(Data(repeating: 0, count: 32 * 1024 * 1024 + 1)))
    }
    func testImportNormalizesAndRemovesSourceMetadata() throws {
        let photo = try sample()
        XCTAssertEqual(photo.image.colorSpace?.name, CGColorSpace.sRGB)
        let source = CGImageSourceCreateWithData(photo.data as CFData, nil)!
        let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as! [CFString: Any]
        XCTAssertNil(props[kCGImagePropertyGPSDictionary])
        let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any]
        XCTAssertNil(exif?[kCGImagePropertyExifDateTimeOriginal])
        XCTAssertNil(exif?[kCGImagePropertyExifUserComment])
        XCTAssertEqual(CGImageSourceGetCount(source), 1)
    }
    func testJPEGOrientationAndPrivateMetadataAreNormalized() throws {
        let image = try sample().image
        let data = NSMutableData()
        let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(destination, image, [
            kCGImagePropertyOrientation: 6,
            kCGImagePropertyGPSDictionary: [kCGImagePropertyGPSLatitude: 52.0, kCGImagePropertyGPSLatitudeRef: "N"],
            kCGImagePropertyExifDictionary: [kCGImagePropertyExifDateTimeOriginal: "2026:09:22 12:00:00", kCGImagePropertyExifUserComment: "private caption"]
        ] as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        let result = try PhotoImport.prepare(data as Data)
        XCTAssertEqual(result.image.width, 240); XCTAssertEqual(result.image.height, 320)
        let source = CGImageSourceCreateWithData(result.data as CFData, nil)!
        let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as! [CFString: Any]
        XCTAssertNil(props[kCGImagePropertyGPSDictionary])
        let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any]
        XCTAssertNil(exif?[kCGImagePropertyExifDateTimeOriginal]); XCTAssertNil(exif?[kCGImagePropertyExifUserComment])
    }
    func testPhotosRemainIndependentAcrossReloadReplacementAndRemoval() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = PhotoCharmStore(directory: dir), photo = try sample()
        try store.save(.photoPrint, photo: photo, crop: PhotoCrop(), note: "hello")
        try store.save(.locket, photo: photo, crop: PhotoCrop(zoom: 2), note: "")
        let oldID = try XCTUnwrap(store.record(.photoPrint)?.asset)
        try store.save(.photoPrint, photo: photo, crop: PhotoCrop(x: 0), note: "new")
        XCTAssertFalse(FileManager.default.fileExists(atPath: dir.appendingPathComponent(oldID + ".png").path))
        let restored = PhotoCharmStore(directory: dir)
        XCTAssertEqual(restored.record(.photoPrint)?.note, "new")
        XCTAssertEqual(restored.record(.locket)?.crop.zoom, 2)
        try restored.remove(.photoPrint)
        XCTAssertNil(PhotoCharmStore(directory: dir).record(.photoPrint))
        XCTAssertNotNil(PhotoCharmStore(directory: dir).image(.locket))
    }
    func testFailedSavePreservesPreviousPhoto() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = PhotoCharmStore(directory: dir), photo = try sample()
        try store.save(.photoPrint, photo: photo, crop: PhotoCrop(), note: "before")
        let id = store.record(.photoPrint)?.asset
        XCTAssertThrowsError(try store.save(.photoPrint, photo: photo, crop: PhotoCrop(), note: String(repeating: "W", count: 25)))
        XCTAssertEqual(store.record(.photoPrint)?.asset, id)
        XCTAssertEqual(PhotoCharmStore(directory: dir).record(.photoPrint)?.note, "before")
    }
    func testRitualIsIsolatedAndClosesExplicitly() {
        let desktop = PhotoRitualState(), gallery = PhotoRitualState()
        gallery.perform(.locket)
        XCTAssertTrue(gallery.opened); XCTAssertFalse(desktop.opened)
        gallery.perform(.locket); XCTAssertFalse(gallery.opened)
        gallery.perform(.locket); gallery.close()
        XCTAssertEqual(gallery.angle(), 0); XCTAssertFalse(gallery.animating)
    }
    func testNoteUsesGraphemesAndMeasuredWidth() {
        XCTAssertTrue(PhotoFonts.noteFits("our little world"))
        XCTAssertFalse(PhotoFonts.noteFits("line\nbreak"))
        XCTAssertFalse(PhotoFonts.noteFits(String(repeating: "W", count: 24)))
    }
    func testLegacyLocketDefaultsAndDesignPersistence() throws {
        let legacy = Data(#"{"version":1,"asset":"fixture","crop":{"x":0.5,"y":0.5,"zoom":2},"note":""}"#.utf8)
        XCTAssertNil(try JSONDecoder().decode(PhotoCharmRecord.self, from: legacy).design)
        XCTAssertEqual(try JSONDecoder().decode(LocketDesign.self, from: Data("\"unknown\"".utf8)), .heart)
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = PhotoCharmStore(directory: dir), photo = try sample()
        XCTAssertEqual(store.locketDesign, .heart)
        for design in LocketDesign.allCases {
            try store.save(.locket, photo: photo, crop: PhotoCrop(x: 0.3, zoom: 2), note: "", design: design)
            let restored = PhotoCharmStore(directory: dir)
            XCTAssertEqual(restored.locketDesign, design)
            XCTAssertEqual(restored.record(.locket)?.crop, PhotoCrop(x: 0.3, zoom: 2))
            XCTAssertNotNil(restored.image(.locket))
            let state = PhotoRitualState()
            XCTAssertTrue(PhotoGeometry.hit(CGPoint(x: design.bodyRect.midX, y: design.bodyRect.midY), charm: .locket, state: state, design: design))
            XCTAssertFalse(PhotoGeometry.hit(CGPoint(x: 10, y: 115), charm: .locket, state: state, design: design))
        }
    }

    func testPrintCollectionMigratesKeepsNotesAndCommitsAtomically() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let photo = try sample(), id = UUID().uuidString
        try photo.data.write(to: dir.appendingPathComponent(id + ".png"))
        let legacy = PhotoCharmRecord(asset: id, crop: PhotoCrop(zoom: 2), note: "first")
        let recordURL = dir.appendingPathComponent("photo-print.json")
        try JSONEncoder().encode(legacy).write(to: recordURL)
        let store = PhotoCharmStore(directory: dir)
        XCTAssertEqual(store.printRecords.count, 1)
        var drafts = store.printDrafts()
        drafts.append(contentsOf: (2...7).map { PhotoPrintDraft(photo: photo, crop: PhotoCrop(zoom: Double($0) / 2), note: "photo \($0)") })
        try store.savePrints(drafts)
        let reloaded = PhotoCharmStore(directory: dir)
        XCTAssertEqual(reloaded.printRecords.count, 7)
        XCTAssertEqual(reloaded.record(.photoPrint, index: 6)?.note, "photo 7")
        XCTAssertEqual(reloaded.record(.photoPrint)?.crop.zoom, 2)
        XCTAssertEqual(reloaded.record(.photoPrint)?.asset, id)
        let before = try Data(contentsOf: recordURL)
        XCTAssertThrowsError(try store.savePrints(drafts + [drafts[0]]))
        XCTAssertEqual(try Data(contentsOf: recordURL), before)
        // Force an actual manifest write failure after writing a new image.
        try FileManager.default.removeItem(at: recordURL)
        try FileManager.default.createDirectory(at: recordURL, withIntermediateDirectories: false)
        let filesBefore = try FileManager.default.contentsOfDirectory(atPath: dir.path).sorted()
        XCTAssertThrowsError(try store.savePrints([PhotoPrintDraft(photo: photo)]))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: dir.path).sorted(), filesBefore)
        XCTAssertEqual(store.printRecords.count, 7)
        try FileManager.default.removeItem(at: recordURL); try before.write(to: recordURL)
        try store.savePrints([store.printDrafts()[1]])
        XCTAssertEqual(PhotoCharmStore(directory: dir).printRecords.count, 1)
        XCTAssertFalse(FileManager.default.fileExists(atPath: dir.appendingPathComponent(id + ".png").path))
    }
    func testPrintSwapWrapsAndIgnoresRapidClicks() {
        let desktop = PhotoRitualState(), gallery = PhotoRitualState()
        desktop.perform(.photoPrint, photoCount: 7, reducedMotion: false)
        desktop.perform(.photoPrint, photoCount: 7, reducedMotion: false)
        XCTAssertEqual(desktop.printIndex, 1)
        XCTAssertEqual(gallery.printIndex, 0)
        XCTAssertEqual(desktop.printPose(at: Date().addingTimeInterval(2)).index, 1)
        desktop.close()
        for _ in 0..<6 { desktop.perform(.photoPrint, photoCount: 7, reducedMotion: true) }
        XCTAssertEqual(desktop.printIndex, 0)
        XCTAssertEqual(desktop.printPose().opacity, 1)
        XCTAssertEqual(desktop.printPose().lift, 0)
    }

}
