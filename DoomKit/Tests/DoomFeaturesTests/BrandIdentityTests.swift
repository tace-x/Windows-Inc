import Testing
import Foundation
import SwiftUI
import DoomCore
@testable import DoomFeatures

@Suite("Brand Identity & Asset System Tests")
struct BrandIdentityTests {

    @Test("DoomBrand metadata defines expected brand constants")
    func testBrandMetadata() {
        #expect(DoomBrand.name == "Windows Inc")
        #expect(DoomBrand.subtitle == "WINDOW CAPTURE & AI WORKSPACE")
        #expect(DoomBrand.systemVersion == "Windows Inc v1.0")
        #expect(!DoomBrand.tagline.isEmpty)
        #expect(!DoomBrand.subheadline.isEmpty)
        #expect(!DoomBrand.shortDescription.isEmpty)
        #expect(DoomBrand.copyright.contains("TACE"))
        #expect(DoomBrand.logoImageName == "AppLogo")
    }

    @Test("DoomLogoView initializes with expected dimensions")
    @MainActor
    func testLogoViewInitialization() {
        let defaultLogo = DoomLogoView()
        #expect(defaultLogo.size == 40)
        #expect(defaultLogo.showGlow == true)
        #expect(defaultLogo.cornerRadius == 40 * 0.22)

        let customLogo = DoomLogoView(size: 64, showGlow: false, cornerRadius: 14)
        #expect(customLogo.size == 64)
        #expect(customLogo.showGlow == false)
        #expect(customLogo.cornerRadius == 14)
    }

    @Test("DoomStartupSequenceView can be instantiated")
    @MainActor
    func testStartupSequenceView() {
        var completed = false
        _ = DoomStartupSequenceView {
            completed = true
        }
        #expect(completed == false)
    }
}
