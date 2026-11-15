import Testing
import Foundation
@testable import DoomCore

struct AppThemeTests {
    @Test("AppTheme cases, display names, and raw values")
    func appThemeBasics() {
        #expect(AppTheme.allCases.count == 2)
        #expect(AppTheme.dark.rawValue == "Dark")
        #expect(AppTheme.light.rawValue == "Light")
        #expect(AppTheme.dark.displayName == "Dark")
        #expect(AppTheme.light.displayName == "Light")
        #expect(AppTheme.dark.id == "Dark")
        #expect(AppTheme.light.id == "Light")
    }

    @Test("AppTheme Codable serialization and round-trip")
    func appThemeCodable() throws {
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()

        let darkData = try encoder.encode(AppTheme.dark)
        let decodedDark = try decoder.decode(AppTheme.self, from: darkData)
        #expect(decodedDark == .dark)

        let lightData = try encoder.encode(AppTheme.light)
        let decodedLight = try decoder.decode(AppTheme.self, from: lightData)
        #expect(decodedLight == .light)
    }

    @Test("PanelPoint and PanelSize Codable round-trip")
    func panelGeometryPreferencesCodable() throws {
        let point = PanelPoint(x: 120.5, y: 340.0)
        let size = PanelSize(width: 560.0, height: 460.0)

        let encoder = JSONEncoder()
        let decoder = JSONDecoder()

        let pointData = try encoder.encode(point)
        let decodedPoint = try decoder.decode(PanelPoint.self, from: pointData)
        #expect(decodedPoint == point)
        #expect(decodedPoint.x == 120.5)
        #expect(decodedPoint.y == 340.0)

        let sizeData = try encoder.encode(size)
        let decodedSize = try decoder.decode(PanelSize.self, from: sizeData)
        #expect(decodedSize == size)
        #expect(decodedSize.width == 560.0)
        #expect(decodedSize.height == 460.0)
    }
}
