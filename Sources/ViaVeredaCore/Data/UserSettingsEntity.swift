import Foundation
import SwiftData

@Model
public final class UserSettingsEntity {
    @Attribute(.unique) public var id: String
    public var selectedCEFRLevels: [String]

    public init(from settings: UserSettings) {
        self.id = "singleton"
        self.selectedCEFRLevels = settings.selectedCEFRLevels.map { $0.rawValue }
    }

    public func toUserSettings() -> UserSettings {
        let levels = Set(selectedCEFRLevels.compactMap { CEFRLevel(rawValue: $0) })
        return UserSettings(selectedCEFRLevels: levels)
    }

    public func update(from settings: UserSettings) {
        self.selectedCEFRLevels = settings.selectedCEFRLevels.map { $0.rawValue }
    }
}
