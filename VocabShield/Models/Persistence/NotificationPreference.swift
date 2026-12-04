import Foundation
import SwiftData

@Model
public final class NotificationPreference {
    @Attribute(.unique) public var id: UUID
    public var isEnabled: Bool
    public var morningEnabled: Bool
    public var morningTimeHour: Int
    public var morningTimeMinute: Int
    public var middayEnabled: Bool
    public var middayTimeHour: Int
    public var middayTimeMinute: Int
    public var nightEnabled: Bool
    public var nightTimeHour: Int
    public var nightTimeMinute: Int
    public var wordsPerNotification: Int
    public var prioritizeDueWords: Bool
    public var soundEnabled: Bool

    public init(
        id: UUID = UUID(),
        isEnabled: Bool = true,
        morningEnabled: Bool = true,
        morningTimeHour: Int = 7,
        morningTimeMinute: Int = 30,
        middayEnabled: Bool = true,
        middayTimeHour: Int = 12,
        middayTimeMinute: Int = 15,
        nightEnabled: Bool = true,
        nightTimeHour: Int = 22,
        nightTimeMinute: Int = 30,
        wordsPerNotification: Int = 1,
        prioritizeDueWords: Bool = true,
        soundEnabled: Bool = true
    ) {
        self.id = id
        self.isEnabled = isEnabled
        self.morningEnabled = morningEnabled
        self.morningTimeHour = morningTimeHour
        self.morningTimeMinute = morningTimeMinute
        self.middayEnabled = middayEnabled
        self.middayTimeHour = middayTimeHour
        self.middayTimeMinute = middayTimeMinute
        self.nightEnabled = nightEnabled
        self.nightTimeHour = nightTimeHour
        self.nightTimeMinute = nightTimeMinute
        self.wordsPerNotification = wordsPerNotification
        self.prioritizeDueWords = prioritizeDueWords
        self.soundEnabled = soundEnabled
    }
}
