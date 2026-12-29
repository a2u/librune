import SwiftUI
import XCTest

@testable import Librune

@MainActor final class StyleTests: XCTestCase {
    func testSceneryPausesAndResumesWithoutJumping() {
        let start = Date(timeIntervalSinceReferenceDate: 100)
        var clock = ArtworkClock()
        XCTAssertEqual(clock.time(at: start), 0)
        clock.setPlaying(true, at: start)
        XCTAssertEqual(clock.time(at: start.addingTimeInterval(2)), 2)
        clock.setPlaying(false, at: start.addingTimeInterval(3))
        XCTAssertEqual(clock.time(at: start.addingTimeInterval(60)), 3)
        clock.setPlaying(true, at: start.addingTimeInterval(61))
        XCTAssertEqual(clock.time(at: start.addingTimeInterval(62)), 4)
    }

    func testEveryStyleHasVisibleMotion() throws {
        for style in LibraryStyle.allCases {
            func pixels(_ time: TimeInterval) throws -> Data {
                let artwork = ZStack {
                    StyleArtwork(style: style, thumbnail: true, time: time)
                    if style.hasLightOverlay { SceneryLights(style: style, time: time) }
                }.frame(width: 940, height: PanoramaLayout.height)
                let image = try XCTUnwrap(ImageRenderer(content: artwork).cgImage)
                return try XCTUnwrap(image.dataProvider?.data) as Data
            }
            let initial = try pixels(0)
            XCTAssertTrue(try initial == pixels(0), style.rawValue)
            XCTAssertTrue(try initial != pixels(1.2), style.rawValue)
        }
    }

    func testOrbitRingsCrossOnlyTheNearHemisphere() {
        for y in stride(from: CGFloat(1), through: 15, by: 1) {
            let limb = sqrt(OrbitLayout.radius * OrbitLayout.radius - y * y)
            for sign: CGFloat in [-1, 1] {
                let inside = sign * (limb - 0.5)
                let outside = sign * (limb + 0.5)
                XCTAssertFalse(OrbitLayout.ringMask.contains(CGPoint(x: inside, y: -y), eoFill: true))
                XCTAssertTrue(OrbitLayout.ringMask.contains(CGPoint(x: outside, y: -y), eoFill: true))
                XCTAssertTrue(OrbitLayout.ringMask.contains(CGPoint(x: inside, y: y), eoFill: true))
            }
        }
    }

    func testOrbitFitsBesideControlsAndKeepsStarsOffTheMoon() {
        let unit = PanoramaLayout.height / 100
        for width in stride(from: CGFloat(940), through: 1800, by: 10) {
            let layout = OrbitLayout(width: width / unit, focus: PanoramaLayout(width: width).focalFraction)
            XCTAssertLessThan((layout.center.x + 58 * layout.scale) * unit, width - 210)
            let moon = OrbitLayout.moon
            XCTAssertTrue(layout.obscuresStar(
                x: layout.center.x + layout.scale * moon.x, y: layout.center.y + layout.scale * moon.y))
        }
        let tile = OrbitLayout(width: 92 / 0.48, focus: 0.62)
        XCTAssertLessThan((tile.center.x + 58 * tile.scale) * 0.48, 71)
    }

    func testNuitPanorama() throws {
        let sky = try XCTUnwrap(NuitLayout.sky)
        XCTAssertEqual(sky.size.width / sky.size.height, 3, accuracy: 0.001)
        XCTAssertEqual(LibraryStyle(rawValue: "nuit"), .nuit)
        let tile = NuitLayout(width: 92 / 48 * 100)
        XCTAssertGreaterThan(tile.edge, 85)
        XCTAssertGreaterThan(tile.middle, 0)
        let unit = NuitLayout.height / 100
        for width in stride(from: CGFloat(940), through: 2560, by: 10) {
            let art = NuitLayout(width: width / unit)
            let logoLeft = 30 + NuitLayout.logoOffset
            XCTAssertGreaterThanOrEqual(logoLeft, 43 * unit + 12)
            XCTAssertLessThan(logoLeft + 152, width - 206)
            XCTAssertGreaterThan(art.middle * unit, 440)
            XCTAssertEqual(art.edge * unit, 213.9, accuracy: 0.1)
            XCTAssertEqual((2 * art.edge + art.middle) * unit, width, accuracy: 0.01)
        }
    }

    func testHeaderClearance() async {
        for width in stride(from: CGFloat(940), through: 1800, by: 10) {
            let layout = PanoramaLayout(width: width)
            let sun = width * layout.focalFraction
            let radius = PanoramaLayout.height * 0.22
            // A 440 pt tab bar in the longest localizations has eight horizontal insets.
            let rightTab = width / 2 + layout.tabOffset + 220 - (12 - layout.tabPadding) * 4
            XCTAssertLessThan(rightTab, sun - radius)
            XCTAssertLessThan(sun + radius, width - 210)
            XCTAssertGreaterThan(width / 2 + layout.tabOffset - 220 + (12 - layout.tabPadding) * 4, 185)
        }
    }

    func testDefaultAndRestoration() async throws {
        let suite = "librune-style-\(UUID().uuidString)"
        let prefs = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { prefs.removePersistentDomain(forName: suite) }
        XCTAssertEqual(AppearanceModel(defaults: prefs).chosen, .pines)
        XCTAssertEqual(LibraryStyle.allCases, [.pines, .orbit, .ink, .harvest, .arcade, .tide, .nuit])
        prefs.set("classic", forKey: AppearanceModel.key)
        XCTAssertEqual(AppearanceModel(defaults: prefs).chosen, .pines)
        prefs.set("unrecognized", forKey: AppearanceModel.key)
        let model = AppearanceModel(defaults: prefs)
        XCTAssertEqual(model.visible, .pines)
        for style in LibraryStyle.allCases {
            model.choose(style)
            XCTAssertEqual(AppearanceModel(defaults: prefs).chosen, style)
        }
    }

    func testPreviewOnlyPersistsExplicitChoice() async throws {
        let suite = "librune-style-\(UUID().uuidString)"
        let prefs = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { prefs.removePersistentDomain(forName: suite) }
        let model = AppearanceModel(defaults: prefs)
        model.choose(.tide)
        model.togglePlayback()
        XCTAssertFalse(model.playing)
        model.toggle()
        model.togglePlayback()
        XCTAssertEqual(model.visible, .nuit)
        model.advance()
        XCTAssertEqual(model.visible, .pines)
        model.advance()
        XCTAssertEqual(model.visible, .orbit)
        model.togglePlayback()
        model.advance()
        XCTAssertEqual(model.visible, .orbit)
        XCTAssertEqual(AppearanceModel(defaults: prefs).visible, .tide)
        model.close()
        XCTAssertEqual(model.visible, .tide)
        model.toggle()
        model.togglePlayback()
        model.choose(.tide)
        XCTAssertFalse(model.playing)
        XCTAssertNil(model.preview)
        model.close()
        model.advance()
        XCTAssertEqual(AppearanceModel(defaults: prefs).visible, .tide)
    }
}
