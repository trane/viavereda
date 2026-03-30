import Testing
@testable import ViaVeredaCore

@Suite("CEFRLevel Tests")
struct CEFRLevelTests {

    @Test("All six levels exist")
    func allLevelsExist() {
        let levels: [CEFRLevel] = [.a1, .a2, .b1, .b2, .c1, .c2]
        #expect(levels.count == 6)
    }

    @Test("Levels are ordered correctly")
    func levelsAreOrdered() {
        #expect(CEFRLevel.a1 < CEFRLevel.a2)
        #expect(CEFRLevel.a2 < CEFRLevel.b1)
        #expect(CEFRLevel.b1 < CEFRLevel.b2)
        #expect(CEFRLevel.b2 < CEFRLevel.c1)
        #expect(CEFRLevel.c1 < CEFRLevel.c2)
    }

    @Test("Display names are correct")
    func displayNames() {
        #expect(CEFRLevel.a1.displayName == "A1")
        #expect(CEFRLevel.c2.displayName == "C2")
    }
}
