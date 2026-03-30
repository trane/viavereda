import Testing
import Foundation
@testable import ViaVeredaCore

@Suite("Preset Tests")
struct PresetTests {

    @Test("Preset decodes from JSON correctly")
    func decodesFromJSON() throws {
        let json = """
        {
            "id": "a1-level-1",
            "name": "A1 - level 1",
            "tenses": ["presente"],
            "verbs": ["ser", "estar"],
            "persons": null
        }
        """.data(using: .utf8)!

        let preset = try JSONDecoder().decode(Preset.self, from: json)

        #expect(preset.id == "a1-level-1")
        #expect(preset.name == "A1 - level 1")
        #expect(preset.tenses == [.presente])
        #expect(preset.verbs == ["ser", "estar"])
        #expect(preset.persons == nil)
    }

    @Test("Preset with null verbs decodes correctly")
    func decodesNullVerbs() throws {
        let json = """
        {
            "id": "b1-level-1",
            "name": "B1 - level 1",
            "tenses": ["presente", "preterito-perfeito"],
            "verbs": null,
            "persons": null
        }
        """.data(using: .utf8)!

        let preset = try JSONDecoder().decode(Preset.self, from: json)

        #expect(preset.verbs == nil)
    }

    @Test("Preset is Sendable")
    func isSendable() {
        let preset = Preset(
            id: "test",
            name: "Test",
            tenses: [.presente],
            verbs: nil,
            persons: nil
        )

        // This compiles only if Preset is Sendable
        Task {
            let _ = preset
        }
    }
}
