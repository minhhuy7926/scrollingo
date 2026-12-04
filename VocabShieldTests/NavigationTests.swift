import Testing
@testable import VocabShield

@Suite("Navigation & App Tab Tests")
struct NavigationTests {

    @Test("AppTab contains 4 clean tabs: Home, Practice, Limits, and Settings")
    func testAppTabCases() {
        let tabs = AppTab.allCases
        #expect(tabs.count == 4)
        #expect(tabs == [.home, .practice, .limits, .settings])
        #expect(AppTab.practice.title == "Luyện tập")
    }

    @Test("AppTab titles and icon names are populated")
    func testAppTabProperties() {
        for tab in AppTab.allCases {
            #expect(!tab.title.isEmpty)
            #expect(!tab.iconName.isEmpty)
        }
    }
}
