import MacNKeysCore
import SwiftUI
import XCTest
@testable import MacNKeys

@MainActor
final class BrandTests: XCTestCase {
    func testBrandMarkMatchesItsSVG() throws {
        let file = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("../../Packaging/Brand/BrandMark.svg")
        let paths = try XMLDocument(contentsOf: file).nodes(forXPath: "//*[local-name()='path']/@d").map(\.stringValue)

        XCTAssertEqual(paths, [BrandMarkArtwork.silhouetteData] + BrandMarkArtwork.inkData)
    }

    /// The names in Info.plist, build-app and `Packaging` have to agree.
    func testTheIconIsReadFromTheBundle() throws {
        let packaging = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../Packaging")
        let app = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).app")
        let resources = app.appendingPathComponent("Contents/Resources")
        try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: app) }
        try FileManager.default.copyItem(
            at: packaging.appendingPathComponent("Info.plist"), to: app.appendingPathComponent("Contents/Info.plist")
        )
        try FileManager.default.copyItem(
            at: packaging.appendingPathComponent("MacNKeysIcon.icns"),
            to: resources.appendingPathComponent("MacNKeysIcon.icns")
        )
        XCTAssertNil(AppIcon.load(from: Bundle(for: Self.self)))
        let icon = try XCTUnwrap(AppIcon.load(from: try XCTUnwrap(Bundle(url: app))))
        XCTAssertEqual(icon.representations.map(\.pixelsWide).max(), 1024)
    }

    func testBrandMarkColorsInkAndCutouts() throws {
        let opaque = try render(BrandMark(foreground: .black, cutout: .white))
        let keycap = try XCTUnwrap(opaque.colorAt(x: 340, y: 250))
        let legend = try XCTUnwrap(opaque.colorAt(x: 440, y: 385))
        XCTAssertLessThan(keycap.brightnessComponent, 0.05)
        XCTAssertGreaterThan(legend.brightnessComponent, 0.95)
        XCTAssertEqual(opaque.colorAt(x: 5, y: 5)?.alphaComponent, 0)

        let clear = try render(BrandMark(foreground: .black))
        XCTAssertEqual(clear.colorAt(x: 440, y: 385)?.alphaComponent, 0)
    }

    func testMenuBarIconIsADescribedTemplateInEveryState() throws {
        let icons: [StatusMenuModel.Icon] = [.normal, .paused, .attention]
        let images = try icons.map { try XCTUnwrap($0.image(accessibilityDescription: "Mac n Keys: Running")) }

        for image in images {
            XCTAssertTrue(image.isTemplate)
            XCTAssertEqual(image.accessibilityDescription, "Mac n Keys: Running")
            XCTAssertLessThanOrEqual(image.size.height, 18)
        }
        XCTAssertEqual(Set(images.compactMap(\.tiffRepresentation)).count, icons.count)
    }

    func testMenuBarMarkCutsOutTheLegendAtBothScales() throws {
        for scale in [1, 2] {
            let bitmap = try XCTUnwrap(NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: 20 * scale, pixelsHigh: 18 * scale, bitsPerSample: 8,
                samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
            ))
            bitmap.size = MenuBarMark.size
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
            MenuBarMark.image(accessibilityDescription: "").draw(in: NSRect(origin: .zero, size: MenuBarMark.size))
            NSGraphicsContext.restoreGraphicsState()

            let leftStem = try XCTUnwrap(bitmap.colorAt(x: 11 * scale, y: 7 * scale))
            let bowl = try XCTUnwrap(bitmap.colorAt(x: 10 * scale, y: 15 * scale))
            XCTAssertLessThan(leftStem.alphaComponent, 0.2, "@\(scale)x")
            XCTAssertGreaterThan(bowl.alphaComponent, 0.95, "@\(scale)x")
        }
    }

    private func render(_ mark: BrandMark) throws -> NSBitmapImageRep {
        let renderer = ImageRenderer(content: mark.frame(width: 800, height: 800))
        return NSBitmapImageRep(cgImage: try XCTUnwrap(renderer.cgImage))
    }
}
