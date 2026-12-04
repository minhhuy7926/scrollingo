import SwiftUI

/// Dữ liệu đầu vào cho Widget Từ Vựng Mỗi Ngày
public struct WordOfTheDayEntry: Sendable {
    public let date: Date
    public let word: String
    public let ipa: String
    public let vietnameseMeaning: String
    public let exampleSentence: String
    public let streakDays: Int

    public init(
        date: Date = Date(),
        word: String = "serendipity",
        ipa: String = "ˌser.ənˈdɪp.ə.ti",
        vietnameseMeaning: String = "sự tình cờ may mắn",
        exampleSentence: String = "Finding this book was pure serendipity.",
        streakDays: Int = 3
    ) {
        self.date = date
        self.word = word
        self.ipa = ipa
        self.vietnameseMeaning = vietnameseMeaning
        self.exampleSentence = exampleSentence
        self.streakDays = streakDays
    }

    public static let placeholder = WordOfTheDayEntry()
}

/// Giao diện xem trước Widget Từ Vựng Mỗi Ngày trong ứng dụng (Small & Medium)
public struct WordOfTheDayWidgetView: View {
    public let entry: WordOfTheDayEntry
    public var isMedium: Bool

    public init(entry: WordOfTheDayEntry = .placeholder, isMedium: Bool = false) {
        self.entry = entry
        self.isMedium = isMedium
    }

    private var formattedMeaning: String {
        let trimmed = entry.vietnameseMeaning.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first else { return trimmed }
        return String(first).uppercased() + trimmed.dropFirst()
    }

    private var formattedIPA: String {
        IPAFormatter.format(entry.ipa, includeSlashes: true)
    }

    public var body: some View {
        if isMedium {
            mediumLayout
        } else {
            smallLayout
        }
    }

    // MARK: - Small Layout (2x2)

    private var smallLayout: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                HStack(spacing: 4) {
                    ScrollingoFlameIcon(isFrozen: false, size: 14)
                    Text("\(entry.streakDays)")
                        .font(AppTypography.custom(.notoSansSemiBold, size: 11.5, relativeTo: .caption2, monospacedDigits: true))
                        .foregroundStyle(Color(hex: 0xFF8800))
                }

                Spacer()

                ScrollingoInlineIcon("arrow.clockwise", size: 12, color: Color(hex: 0x1D6BFF))
                    .frame(width: 24, height: 24)
                    .background(Color(hex: 0x1D6BFF).opacity(0.11))
                    .clipShape(Circle())
            }

            Spacer(minLength: 6)

            Text(entry.word)
                .font(AppTypography.listVocabularyWord)
                .foregroundStyle(Color(hex: 0x0F172A))
                .fixedSize(horizontal: false, vertical: true)

            if !formattedIPA.isEmpty {
                Text(formattedIPA)
                    .font(AppTypography.custom(.notoSansMedium, size: 12, relativeTo: .caption))
                    .foregroundStyle(Color(hex: 0x64748B))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 6)

            Rectangle()
                .fill(Color(hex: 0x0F172A).opacity(0.08))
                .frame(height: 1)
                .padding(.bottom, 7)

            Text(formattedMeaning)
                .font(AppTypography.relatedPhraseGroupTitle)
                .foregroundStyle(Color(hex: 0x1E293B))
                .lineLimit(2)
        }
        .padding(14)
        .background(
            LinearGradient(
                colors: [Color(hex: 0xFFFFFF), Color(hex: 0xF3F8FF)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }

    // MARK: - Medium Layout (4x2)

    private var mediumLayout: some View {
        let previewDays = ["T7", "CN", "T2", "T3", "T4"]
        let completedThreshold = min(5, max(0, entry.streakDays))

        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    ScrollingoFlameIcon(isFrozen: false, size: 15)
                    Text("\(entry.streakDays) ngày")
                        .font(AppTypography.custom(.notoSansSemiBold, size: 12.5, relativeTo: .caption, monospacedDigits: true))
                        .foregroundStyle(Color(hex: 0xFF8800))
                }

                Spacer()

                HStack(spacing: 4) {
                    ForEach(Array(previewDays.enumerated()), id: \.offset) { idx, label in
                        let isCompleted = (previewDays.count - idx) <= completedThreshold
                        ZStack {
                            if isCompleted {
                                Circle()
                                    .fill(Color(hex: 0xFF8800))
                                ScrollingoInlineIcon("checkmark", size: 9, color: .white)
                            } else {
                                Circle()
                                    .fill(Color(hex: 0x0F172A).opacity(0.06))
                                Text(label)
                                    .font(AppTypography.custom(.notoSansSemiBold, size: 7.5, relativeTo: .caption2))
                                    .foregroundStyle(Color(hex: 0x64748B))
                            }
                        }
                        .frame(width: 18, height: 18)
                    }
                }
            }

            Spacer(minLength: 6)

            HStack(alignment: .bottom, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.word)
                        .font(AppTypography.listeningTitle)
                        .foregroundStyle(Color(hex: 0x0F172A))
                        .fixedSize(horizontal: false, vertical: true)

                    if !formattedIPA.isEmpty {
                        Text(formattedIPA)
                            .font(AppTypography.custom(.notoSansMedium, size: 14, relativeTo: .subheadline))
                            .foregroundStyle(Color(hex: 0x64748B))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Spacer(minLength: 4)

                ScrollingoMascotView(width: 54)
            }

            Rectangle()
                .fill(Color(hex: 0x0F172A).opacity(0.08))
                .frame(height: 1)
                .padding(.vertical, 7)

            HStack(spacing: 8) {
                Text(formattedMeaning)
                    .font(AppTypography.primaryMeaning)
                    .foregroundStyle(Color(hex: 0x1E293B))
                    .lineLimit(1)

                Spacer()

                ScrollingoInlineIcon("arrow.clockwise", size: 13.5, color: Color(hex: 0x1D6BFF))
                    .frame(width: 30, height: 30)
                    .background(Color(hex: 0x1D6BFF).opacity(0.11))
                    .clipShape(Circle())
            }
        }
        .padding(15)
        .background(
            LinearGradient(
                colors: [Color(hex: 0xFFFFFF), Color(hex: 0xF3F8FF)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }
}
