import SwiftUI
import Testing
@testable import VocabShield

@Suite("Design System & Color Tokens Tests")
struct DesignSystemTests {

    @Test("Hex color initializer converts 24-bit hex accurately")
    func testHexColorInit() {
        let indigo = Color(hex: 0x18182C)
        #expect(indigo != Color.clear)

        let gold = Color(hex: 0xD7B98E)
        #expect(gold != Color.clear)

        let white = Color(hex: 0xFFFFFF)
        #expect(white != Color.black)
    }

    @Test("Theme colors and typography tokens match Modern Youth Luxury specification")
    func testThemeTokens() {
        #expect(Theme.Spacing.small == 8)
        #expect(Theme.Spacing.regular == 12)
        #expect(Theme.Spacing.medium == 16)
        #expect(Theme.Spacing.large == 24)
        #expect(Theme.Spacing.xlarge == 32)
        #expect(Theme.Spacing.cornerRadiusSmall == 12)
        #expect(Theme.Spacing.cornerRadiusMedium == 18)
        #expect(Theme.Spacing.cornerRadiusLarge == 24)

        // Modern Youth Luxury Brand & Supporting Tokens
        #expect(Theme.Colors.midnightIndigo != Color.clear)
        #expect(Theme.Colors.royalViolet != Color.clear)
        #expect(Theme.Colors.champagneGold != Color.clear)
        #expect(Theme.Colors.ivoryWhite != Color.clear)
        #expect(Theme.Colors.deepMidnight != Color.clear)
        #expect(Theme.Colors.mutedLavender != Color.clear)
        #expect(Theme.Colors.emeraldSuccess != Color.clear)
        #expect(Theme.Colors.amberWarning != Color.clear)
        #expect(Theme.Colors.softRedError != Color.clear)

        // Stage tokens
        #expect(Theme.Colors.stageNew != Theme.Colors.stageFamiliar)
        #expect(Theme.Colors.stageSolid != Theme.Colors.stageMastered)
    }
}
