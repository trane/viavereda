import Foundation
import SwiftData

public actor SwiftDataSettingsRepository: SettingsRepository {
    private let modelContext: ModelContext

    public init(modelContainer: ModelContainer) {
        self.modelContext = ModelContext(modelContainer)
    }

    public func getSettings() async throws -> UserSettings {
        let descriptor = FetchDescriptor<UserSettingsEntity>(
            predicate: #Predicate { $0.id == "singleton" }
        )
        let entities = try modelContext.fetch(descriptor)

        if let existing = entities.first {
            return existing.toUserSettings()
        } else {
            // Return default settings if none exist
            return UserSettings()
        }
    }

    public func saveSettings(_ settings: UserSettings) async throws {
        let descriptor = FetchDescriptor<UserSettingsEntity>(
            predicate: #Predicate { $0.id == "singleton" }
        )
        let entities = try modelContext.fetch(descriptor)

        if let existing = entities.first {
            existing.update(from: settings)
        } else {
            let newEntity = UserSettingsEntity(from: settings)
            modelContext.insert(newEntity)
        }

        try modelContext.save()
    }
}
