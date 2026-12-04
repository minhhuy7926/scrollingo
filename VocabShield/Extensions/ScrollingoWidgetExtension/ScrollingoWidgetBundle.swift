import SwiftUI
import WidgetKit
#if canImport(ActivityKit)
import ActivityKit
#endif
#if canImport(AppIntents)
import AppIntents
#endif

// MARK: - Color & Adaptive Palette

fileprivate extension Color {
    init(widgetHex: UInt, opacity: Double = 1.0) {
        self.init(
            red: Double((widgetHex >> 16) & 0xFF) / 255.0,
            green: Double((widgetHex >> 8) & 0xFF) / 255.0,
            blue: Double(widgetHex & 0xFF) / 255.0,
            opacity: opacity
        )
    }
}

private struct WidgetThemePalette {
    let colorScheme: ColorScheme
    let renderingMode: WidgetRenderingMode

    var isFullColor: Bool { renderingMode == .fullColor }
    var isDark: Bool { colorScheme == .dark }

    var cobalt: Color {
        guard isFullColor else { return .primary }
        return isDark ? Color(widgetHex: 0x60A5FA) : Color(widgetHex: 0x1D6BFF)
    }

    var streakOrange: Color {
        guard isFullColor else { return .primary }
        return isDark ? Color(widgetHex: 0xFF9F1C) : Color(widgetHex: 0xFF8800)
    }

    var learningGreen: Color {
        guard isFullColor else { return .primary }
        return isDark ? Color(widgetHex: 0x4ADE80) : Color(widgetHex: 0x22C55E)
    }

    /// Chữ chính cho từ vựng: luôn giữ độ tương phản sắc nét cả sáng và tối (tránh xanh-trên-xanh).
    var primaryText: Color {
        guard isFullColor else { return .primary }
        return isDark ? Color(widgetHex: 0xF8FAFC) : Color(widgetHex: 0x0F172A)
    }

    var meaningText: Color {
        guard isFullColor else { return .primary }
        return isDark ? Color(widgetHex: 0xE2E8F0) : Color(widgetHex: 0x1E293B)
    }

    var secondaryText: Color {
        guard isFullColor else { return .secondary }
        return isDark ? Color(widgetHex: 0x94A3B8) : Color(widgetHex: 0x64748B)
    }

    var dividerColor: Color {
        guard isFullColor else { return Color.primary.opacity(0.16) }
        return isDark ? Color.white.opacity(0.10) : Color(widgetHex: 0x0F172A).opacity(0.08)
    }

    var subtlePillFill: Color {
        guard isFullColor else { return Color.primary.opacity(0.10) }
        return isDark ? Color.white.opacity(0.10) : Color(widgetHex: 0x0F172A).opacity(0.055)
    }

    var actionCircleFill: Color {
        guard isFullColor else { return Color.primary.opacity(0.14) }
        return isDark ? Color(widgetHex: 0x3B82F6, opacity: 0.22) : Color(widgetHex: 0x1D6BFF, opacity: 0.11)
    }

    var cardFill: Color {
        guard isFullColor else { return Color.primary.opacity(0.08) }
        return isDark ? Color.white.opacity(0.06) : Color(widgetHex: 0xF8FAFC)
    }

    var cardStroke: Color {
        guard isFullColor else { return Color.primary.opacity(0.16) }
        return isDark ? Color.white.opacity(0.10) : Color(widgetHex: 0x0F172A).opacity(0.07)
    }

    @ViewBuilder
    func backgroundView(warmGlow: Bool = false) -> some View {
        if isFullColor {
            ZStack {
                LinearGradient(
                    colors: isDark
                        ? [Color(widgetHex: 0x121B2E), Color(widgetHex: 0x19253F)]
                        : [Color(widgetHex: 0xFFFFFF), Color(widgetHex: 0xF3F8FF)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                if warmGlow {
                    RadialGradient(
                        colors: [
                            streakOrange.opacity(isDark ? 0.16 : 0.11),
                            Color.clear
                        ],
                        center: .topLeading,
                        startRadius: 8,
                        endRadius: 190
                    )
                }
            }
        } else {
            Color.clear
        }
    }
}

// MARK: - Vector Mèo Cam Scrollingo (Self-Contained for Widget Extension)

private struct WidgetScrollingoMascot: View {
    var width: CGFloat = 56

    var body: some View {
        let height = width * 0.94
        Canvas { context, canvasSize in
            let s = min(canvasSize.width / 1024.0, canvasSize.height / 960.0)
            let ox = (canvasSize.width - 1024.0 * s) / 2.0
            let oy = (canvasSize.height - 960.0 * s) / 2.0
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: x * s + ox, y: (y - 24) * s + oy)
            }
            func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
                CGRect(x: x * s + ox, y: (y - 24) * s + oy, width: w * s, height: h * s)
            }

            // Đầu & đôi tai mềm mại
            var head = Path()
            head.move(to: pt(512, 902))
            head.addCurve(to: pt(76, 624), control1: pt(244, 902), control2: pt(76, 796))
            head.addCurve(to: pt(174, 128), control1: pt(76, 420), control2: pt(94, 178))
            head.addCurve(to: pt(378, 218), control1: pt(238, 98), control2: pt(312, 158))
            head.addQuadCurve(to: pt(646, 218), control: pt(512, 178))
            head.addCurve(to: pt(850, 128), control1: pt(712, 158), control2: pt(786, 98))
            head.addCurve(to: pt(948, 624), control1: pt(930, 178), control2: pt(948, 420))
            head.addCurve(to: pt(512, 902), control1: pt(948, 796), control2: pt(780, 902))
            head.closeSubpath()

            context.drawLayer { layer in
                layer.clip(to: head)

                layer.fill(
                    Path(CGRect(origin: .zero, size: canvasSize)),
                    with: .linearGradient(
                        Gradient(colors: [
                            Color(widgetHex: 0xFFB55A),
                            Color(widgetHex: 0xFF9332),
                            Color(widgetHex: 0xF2791D)
                        ]),
                        startPoint: pt(512, 112),
                        endPoint: pt(512, 820)
                    )
                )

                // Tai trong màu đào nhẹ
                var leftEar = Path()
                leftEar.move(to: pt(204, 196))
                leftEar.addCurve(to: pt(312, 274), control1: pt(234, 186), control2: pt(288, 228))
                leftEar.addCurve(to: pt(170, 368), control1: pt(322, 320), control2: pt(224, 390))
                leftEar.addCurve(to: pt(204, 196), control1: pt(142, 344), control2: pt(164, 216))
                leftEar.closeSubpath()

                var rightEar = Path()
                rightEar.move(to: pt(820, 196))
                rightEar.addCurve(to: pt(712, 274), control1: pt(790, 186), control2: pt(736, 228))
                rightEar.addCurve(to: pt(854, 368), control1: pt(702, 320), control2: pt(800, 390))
                rightEar.addCurve(to: pt(820, 196), control1: pt(882, 344), control2: pt(860, 216))
                rightEar.closeSubpath()

                let earFill = GraphicsContext.Shading.linearGradient(
                    Gradient(colors: [Color(widgetHex: 0xFFE8D8), Color(widgetHex: 0xFFC8AC)]),
                    startPoint: pt(512, 186),
                    endPoint: pt(512, 382)
                )
                layer.fill(leftEar, with: earFill)
                layer.fill(rightEar, with: earFill)

                // Vệt trán mèo mướp nhẹ
                for (cx, cy, w, h, deg, opacity) in [
                    (CGFloat(454), CGFloat(254), CGFloat(22), CGFloat(64), CGFloat(-8), 0.65),
                    (CGFloat(512), CGFloat(246), CGFloat(24), CGFloat(74), CGFloat(0), 0.72),
                    (CGFloat(570), CGFloat(254), CGFloat(22), CGFloat(64), CGFloat(8), 0.65)
                ] {
                    layer.drawLayer { tuftLayer in
                        let center = pt(cx, cy)
                        tuftLayer.translateBy(x: center.x, y: center.y)
                        tuftLayer.rotate(by: .degrees(deg))
                        let sw = w * s
                        let sh = h * s
                        let tuftRect = CGRect(x: -sw / 2, y: -sh / 2, width: sw, height: sh)
                        tuftLayer.fill(
                            Path(roundedRect: tuftRect, cornerRadius: sw / 2),
                            with: .color(Color(widgetHex: 0xDE6B16, opacity: opacity))
                        )
                    }
                }

                // Lông kem vùng má & cằm
                var creamFur = Path()
                creamFur.move(to: pt(-20, 732))
                creamFur.addCurve(to: pt(340, 624), control1: pt(80, 686), control2: pt(210, 632))
                creamFur.addCurve(to: pt(512, 590), control1: pt(410, 618), control2: pt(456, 590))
                creamFur.addCurve(to: pt(684, 624), control1: pt(568, 590), control2: pt(614, 618))
                creamFur.addCurve(to: pt(1044, 732), control1: pt(814, 632), control2: pt(944, 686))
                creamFur.addLine(to: pt(1044, 960))
                creamFur.addLine(to: pt(-20, 960))
                creamFur.closeSubpath()

                layer.fill(
                    creamFur,
                    with: .linearGradient(
                        Gradient(colors: [
                            Color(widgetHex: 0xFFFDF9),
                            Color(widgetHex: 0xFFF8F0),
                            Color(widgetHex: 0xEFE6DC)
                        ]),
                        startPoint: pt(512, 595),
                        endPoint: pt(512, 910)
                    )
                )
            }

            context.stroke(
                head,
                with: .color(Color(widgetHex: 0xCBD5E1, opacity: 0.42)),
                lineWidth: max(0.8, 12 * s)
            )

            // Má hồng & râu mèo
            let blush = Color(widgetHex: 0xFF6B78, opacity: 0.28)
            context.fill(Path(ellipseIn: rect(206, 588, 92, 42)), with: .color(blush))
            context.fill(Path(ellipseIn: rect(726, 588, 92, 42)), with: .color(blush))

            var whiskers = Path()
            whiskers.move(to: pt(160, 582))
            whiskers.addQuadCurve(to: pt(76, 560), control: pt(116, 564))
            whiskers.move(to: pt(156, 640))
            whiskers.addQuadCurve(to: pt(74, 652), control: pt(114, 638))
            whiskers.move(to: pt(864, 582))
            whiskers.addQuadCurve(to: pt(948, 560), control: pt(908, 564))
            whiskers.move(to: pt(868, 640))
            whiskers.addQuadCurve(to: pt(950, 652), control: pt(910, 638))
            context.stroke(
                whiskers,
                with: .color(Color(widgetHex: 0xD96B1B, opacity: 0.50)),
                style: StrokeStyle(lineWidth: max(0.8, 12 * s), lineCap: .round)
            )

            // Đôi mắt long lanh
            let eyeW: CGFloat = 132
            let eyeH: CGFloat = 148
            let eyeCY: CGFloat = 520
            for cx in [CGFloat(328), CGFloat(696)] {
                let eyePath = Path(ellipseIn: rect(cx - eyeW / 2, eyeCY - eyeH / 2, eyeW, eyeH))
                context.fill(eyePath, with: .color(Color(widgetHex: 0x1D2036)))
                context.drawLayer { layer in
                    layer.clip(to: eyePath)
                    layer.fill(
                        Path(ellipseIn: rect(cx - eyeW * 0.34, eyeCY + eyeH * 0.14, eyeW * 0.68, eyeH * 0.36)),
                        with: .color(Color(widgetHex: 0x3B4478, opacity: 0.55))
                    )
                    layer.fill(Path(ellipseIn: rect(cx - 40, eyeCY - 50, 46, 50)), with: .color(.white))
                    layer.fill(Path(ellipseIn: rect(cx + 16, eyeCY + 16, 18, 18)), with: .color(.white))
                }
            }

            // Mũi nhỏ & nụ cười :3
            var nose = Path()
            nose.move(to: pt(512, 624))
            nose.addCurve(to: pt(556, 652), control1: pt(544, 624), control2: pt(560, 634))
            nose.addCurve(to: pt(512, 684), control1: pt(550, 672), control2: pt(528, 684))
            nose.addCurve(to: pt(468, 652), control1: pt(496, 684), control2: pt(474, 672))
            nose.addCurve(to: pt(512, 624), control1: pt(464, 634), control2: pt(480, 624))
            nose.closeSubpath()
            context.fill(
                nose,
                with: .linearGradient(
                    Gradient(colors: [Color(widgetHex: 0x8A4636), Color(widgetHex: 0x662F22)]),
                    startPoint: pt(512, 624),
                    endPoint: pt(512, 684)
                )
            )
            context.fill(Path(ellipseIn: rect(496, 633, 32, 10)), with: .color(Color.white.opacity(0.38)))

            var smile = Path()
            smile.move(to: pt(512, 680))
            smile.addLine(to: pt(512, 720))
            smile.move(to: pt(428, 728))
            smile.addQuadCurve(to: pt(512, 720), control: pt(470, 770))
            smile.addQuadCurve(to: pt(596, 728), control: pt(554, 770))
            context.stroke(
                smile,
                with: .color(Color(widgetHex: 0x52281E)),
                style: StrokeStyle(lineWidth: max(1.0, 15 * s), lineCap: .round, lineJoin: .round)
            )

            // Đôi bàn chân nhỏ nhắn bên dưới
            for pawX in [CGFloat(298), CGFloat(592)] {
                let pawRect = rect(pawX, 822, 134, 96)
                let pawPath = Path(roundedRect: pawRect, cornerRadius: 48 * s)
                context.fill(pawPath, with: .color(Color(widgetHex: 0xFFF9F2)))
                context.stroke(pawPath, with: .color(Color(widgetHex: 0xE2D5C8, opacity: 0.70)), lineWidth: max(0.8, 10 * s))
            }
        }
        .frame(width: width, height: height)
        .widgetAccentable()
    }
}

// MARK: - Shared 5-Day Streak Strip

private struct WidgetStreakDayStrip: View {
    let days: [ScrollingoWidgetDayStatus]
    let palette: WidgetThemePalette
    var circleSize: CGFloat = 17
    var showWeekdayLabelsBelow: Bool = false

    var body: some View {
        HStack(spacing: showWeekdayLabelsBelow ? 9 : 4) {
            ForEach(days) { day in
                VStack(spacing: 3) {
                    if showWeekdayLabelsBelow {
                        Text(day.weekdayLabel)
                            .font(AppTypography.custom(.notoSansSemiBold, size: 10, relativeTo: .caption2))
                            .foregroundStyle(day.isToday ? palette.primaryText : palette.secondaryText)
                    }

                    ZStack {
                        if day.isCompleted {
                            Circle()
                                .fill(palette.isFullColor ? palette.streakOrange : Color.primary.opacity(0.24))
                            ScrollingoInlineIcon(
                                "checkmark",
                                size: circleSize * 0.50,
                                color: palette.isFullColor ? Color.white : Color.primary
                            )
                        } else {
                            Circle()
                                .fill(palette.subtlePillFill)
                            if day.isToday {
                                Circle()
                                    .stroke(palette.streakOrange.opacity(0.60), lineWidth: 1.1)
                            }
                            if !showWeekdayLabelsBelow {
                                Text(day.weekdayLabel)
                                    .font(AppTypography.custom(.notoSansSemiBold, size: max(7, circleSize * 0.43), relativeTo: .caption2))
                                    .foregroundStyle(day.isToday ? palette.primaryText : palette.secondaryText)
                                    .minimumScaleFactor(0.75)
                            }
                        }
                    }
                    .frame(width: circleSize, height: circleSize)
                }
            }
        }
    }
}

// MARK: - Timeline Entry & Providers

private struct ScrollingoDeckTimelineEntry: TimelineEntry {
    let date: Date
    let snapshot: ScrollingoWidgetDeckSnapshot
}

private struct ScrollingoDeckTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> ScrollingoDeckTimelineEntry {
        ScrollingoDeckTimelineEntry(date: Date(), snapshot: .fallback)
    }

    func getSnapshot(in context: Context, completion: @escaping (ScrollingoDeckTimelineEntry) -> Void) {
        let now = Date()
        let snapshot = ScrollingoSharedWidgetStore.shared.loadDeckSnapshot().resolvedSnapshot(at: now)
        completion(ScrollingoDeckTimelineEntry(date: now, snapshot: snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ScrollingoDeckTimelineEntry>) -> Void) {
        let now = Date()
        let rawStored = ScrollingoSharedWidgetStore.shared.loadDeckSnapshot()
        let resolved = rawStored.resolvedSnapshot(at: now)
        if resolved.currentIndex != rawStored.currentIndex || resolved.updatedAt != rawStored.updatedAt {
            ScrollingoSharedWidgetStore.shared.saveDeckSnapshot(resolved, reloadTimelines: false)
        }
        let scheduled = ScrollingoSharedWidgetStore.buildTimelineEntries(
            from: resolved,
            now: now,
            maxEntries: 24,
            cycleFullHorizon: true
        )
        let entries = scheduled.map { ScrollingoDeckTimelineEntry(date: $0.date, snapshot: $0.snapshot) }
        let stepSeconds = TimeInterval(max(15, resolved.preferences.refreshInterval.rawValue) * 60)
        let reloadDate = (entries.last?.date ?? now).addingTimeInterval(stepSeconds)
        completion(Timeline(entries: entries, policy: .after(reloadDate)))
    }
}

#if canImport(AppIntents)
@available(iOS 17.0, *)
private struct ScrollingoWordAppIntentTimelineProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> ScrollingoDeckTimelineEntry {
        ScrollingoDeckTimelineEntry(date: Date(), snapshot: .fallback)
    }

    func snapshot(for configuration: ScrollingoWordWidgetConfigurationIntent, in context: Context) async -> ScrollingoDeckTimelineEntry {
        let now = Date()
        let configured = configuredSnapshot(using: configuration, now: now)
        return ScrollingoDeckTimelineEntry(date: now, snapshot: configured)
    }

    func timeline(for configuration: ScrollingoWordWidgetConfigurationIntent, in context: Context) async -> Timeline<ScrollingoDeckTimelineEntry> {
        let now = Date()
        let configured = configuredSnapshot(using: configuration, now: now)
        let scheduled = ScrollingoSharedWidgetStore.buildTimelineEntries(
            from: configured,
            now: now,
            maxEntries: 24,
            cycleFullHorizon: true
        )
        let entries = scheduled.map { ScrollingoDeckTimelineEntry(date: $0.date, snapshot: $0.snapshot) }
        let stepSeconds = TimeInterval(max(15, configured.preferences.refreshInterval.rawValue) * 60)
        let reloadDate = (entries.last?.date ?? now).addingTimeInterval(stepSeconds)
        return Timeline(entries: entries, policy: .after(reloadDate))
    }

    private func configuredSnapshot(
        using configuration: ScrollingoWordWidgetConfigurationIntent,
        now: Date
    ) -> ScrollingoWidgetDeckSnapshot {
        var rawStored = ScrollingoSharedWidgetStore.shared.loadDeckSnapshot()
        rawStored.preferences.displayMode = (configuration.displayMode == .flashcard) ? .flashcard : .standard
        rawStored.preferences.refreshInterval = ScrollingoWidgetRefreshInterval(rawValue: configuration.refreshInterval.rawValue) ?? .everyHour
        let resolved = rawStored.resolvedSnapshot(at: now)
        if resolved.currentIndex != rawStored.currentIndex || resolved.updatedAt != rawStored.updatedAt {
            ScrollingoSharedWidgetStore.shared.saveDeckSnapshot(resolved, reloadTimelines: false)
        }
        return resolved
    }
}
#endif

// MARK: - Widget 1: Từ vựng Scrollingo (Minimalist 3-Zone Fusion)

private struct ScrollingoWordOfTheDayWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.widgetRenderingMode) private var renderingMode
    let entry: ScrollingoDeckTimelineEntry

    private var palette: WidgetThemePalette {
        WidgetThemePalette(colorScheme: colorScheme, renderingMode: renderingMode)
    }

    private var shouldHideMeaning: Bool {
        entry.snapshot.preferences.displayMode == .flashcard && !entry.snapshot.isMeaningRevealed
    }

    private func formattedMeaning(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first else { return trimmed }
        return String(first).uppercased() + trimmed.dropFirst()
    }

    private var streakAccent: Color {
        if entry.snapshot.isStreakProtected { return palette.cobalt }
        return entry.snapshot.streakDays > 0 ? palette.streakOrange : palette.secondaryText
    }

    var body: some View {
        switch family {
        case .accessoryRectangular:
            accessoryRectangularLayout
                .widgetURL(entry.snapshot.wordDeepLinkURL)
        case .systemLarge:
            largeLayout
                .widgetURL(entry.snapshot.wordDeepLinkURL)
        case .systemMedium:
            mediumLayout
                .widgetURL(entry.snapshot.wordDeepLinkURL)
        default:
            smallLayout
                .widgetURL(entry.snapshot.wordDeepLinkURL)
        }
    }

    // MARK: Small (2x2)

    private var smallLayout: some View {
        let active = entry.snapshot.activeWord

        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                HStack(spacing: 4) {
                    ScrollingoFlameIcon(isFrozen: entry.snapshot.isStreakProtected, size: 14)
                    Text("\(entry.snapshot.streakDays)")
                        .font(AppTypography.custom(.notoSansSemiBold, size: 11.5, relativeTo: .caption2, monospacedDigits: true))
                        .foregroundStyle(streakAccent)
                }

                Spacer(minLength: 4)

                #if canImport(AppIntents)
                if #available(iOS 17.0, *) {
                    Button(intent: ScrollingoNextWidgetWordIntent()) {
                        ScrollingoInlineIcon("arrow.clockwise", size: 12, color: palette.cobalt)
                            .frame(width: 26, height: 26)
                            .background(palette.actionCircleFill)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
                #endif
            }

            Spacer(minLength: 4)

            VStack(alignment: .leading, spacing: 2) {
                Text(active.word)
                    .font(AppTypography.cardTopicTitle)
                    .foregroundStyle(palette.primaryText)
                    .fixedSize(horizontal: false, vertical: true)

                if !active.ipa.isEmpty {
                    Text(active.ipa)
                        .font(AppTypography.custom(.notoSansMedium, size: 12, relativeTo: .caption))
                        .foregroundStyle(palette.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 4)

            Rectangle()
                .fill(palette.dividerColor)
                .frame(height: 1)
                .padding(.bottom, 7)

            if shouldHideMeaning {
                #if canImport(AppIntents)
                if #available(iOS 17.0, *) {
                    Button(intent: ScrollingoToggleWidgetMeaningIntent()) {
                        HStack(spacing: 4) {
                            ScrollingoInlineIcon("eye.fill", size: 11, color: palette.cobalt)
                            Text("Xem nghĩa")
                                .font(AppTypography.metadataLabel)
                        }
                        .foregroundStyle(palette.cobalt)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(palette.actionCircleFill)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                #endif
            } else {
                Text(formattedMeaning(active.vietnameseMeaning))
                    .font(AppTypography.relatedPhraseGroupTitle)
                    .foregroundStyle(palette.meaningText)
                    .lineLimit(2)
            }
        }
        .containerBackground(for: .widget) {
            palette.backgroundView(warmGlow: entry.snapshot.streakDays > 0)
        }
    }

    // MARK: Medium (4x2) - Siêu gọn, không ghi chú dư thừa

    private var mediumLayout: some View {
        let active = entry.snapshot.activeWord
        let recentDays = entry.snapshot.trailingWeekdays(count: 5, now: entry.date)

        return VStack(alignment: .leading, spacing: 0) {
            // Zone 1: Streak bên trái, dải 5 ngày gọn bên phải
            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    ScrollingoFlameIcon(isFrozen: entry.snapshot.isStreakProtected, size: 15)
                    Text("\(entry.snapshot.streakDays) ngày")
                        .font(AppTypography.custom(.notoSansSemiBold, size: 12.5, relativeTo: .caption, monospacedDigits: true))
                        .foregroundStyle(streakAccent)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                WidgetStreakDayStrip(
                    days: recentDays,
                    palette: palette,
                    circleSize: 18,
                    showWeekdayLabelsBelow: false
                )
            }

            Spacer(minLength: 4)

            // Zone 2: Từ vựng nổi bật + IPA bên trái, Mèo Cam bên phải
            HStack(alignment: .bottom, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(active.word)
                        .font(AppTypography.screenTitle)
                        .foregroundStyle(palette.primaryText)
                        .fixedSize(horizontal: false, vertical: true)

                    if !active.ipa.isEmpty {
                        Text(active.ipa)
                            .font(AppTypography.ipaText)
                            .foregroundStyle(palette.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Spacer(minLength: 4)

                WidgetScrollingoMascot(width: 58)
            }

            Rectangle()
                .fill(palette.dividerColor)
                .frame(height: 1)
                .padding(.vertical, 7)

            // Zone 3: Nghĩa tiếng Việt bên trái, nút đổi từ tròn bên phải
            HStack(spacing: 8) {
                if shouldHideMeaning {
                    #if canImport(AppIntents)
                    if #available(iOS 17.0, *) {
                        Button(intent: ScrollingoToggleWidgetMeaningIntent()) {
                            HStack(spacing: 5) {
                                ScrollingoInlineIcon("eye.fill", size: 12, color: palette.cobalt)
                                Text("Xem nghĩa")
                                    .font(AppTypography.secondaryButton)
                            }
                            .foregroundStyle(palette.cobalt)
                        }
                        .buttonStyle(.plain)
                    }
                    #endif
                } else {
                    Text(formattedMeaning(active.vietnameseMeaning))
                        .font(AppTypography.primaryMeaning)
                        .foregroundStyle(palette.meaningText)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                HStack(spacing: 6) {
                    #if canImport(AppIntents)
                    if #available(iOS 17.0, *) {
                        if entry.snapshot.preferences.displayMode == .flashcard && !shouldHideMeaning {
                            Button(intent: ScrollingoToggleWidgetMeaningIntent()) {
                                ScrollingoInlineIcon("eye.slash", size: 12, color: palette.secondaryText)
                                    .frame(width: 28, height: 28)
                                    .background(palette.subtlePillFill)
                                    .clipShape(Circle())
                            }
                            .buttonStyle(.plain)
                        }

                        Button(intent: ScrollingoNextWidgetWordIntent()) {
                            ScrollingoInlineIcon("arrow.clockwise", size: 13.5, color: palette.cobalt)
                                .frame(width: 30, height: 30)
                                .background(palette.actionCircleFill)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }
                    #endif
                }
            }
        }
        .containerBackground(for: .widget) {
            palette.backgroundView(warmGlow: entry.snapshot.streakDays > 0)
        }
    }

    // MARK: Large (4x4)

    private var largeLayout: some View {
        let active = entry.snapshot.activeWord
        let nextWords = entry.snapshot.upcomingWords(limit: 2)
        let recentDays = entry.snapshot.trailingWeekdays(count: 5, now: entry.date)

        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    ScrollingoFlameIcon(isFrozen: entry.snapshot.isStreakProtected, size: 16)
                    Text("\(entry.snapshot.streakDays) ngày")
                        .font(AppTypography.custom(.notoSansSemiBold, size: 13.5, relativeTo: .subheadline, monospacedDigits: true))
                        .foregroundStyle(streakAccent)
                }

                Spacer()

                WidgetStreakDayStrip(
                    days: recentDays,
                    palette: palette,
                    circleSize: 20,
                    showWeekdayLabelsBelow: false
                )
            }

            Spacer(minLength: 10)

            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(active.word)
                        .font(AppTypography.studyCardPrimaryWord)
                        .foregroundStyle(palette.primaryText)
                        .fixedSize(horizontal: false, vertical: true)

                    if !active.ipa.isEmpty {
                        Text(active.ipa)
                            .font(AppTypography.ipaText)
                            .foregroundStyle(palette.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Spacer(minLength: 4)

                WidgetScrollingoMascot(width: 72)
            }

            Rectangle()
                .fill(palette.dividerColor)
                .frame(height: 1)
                .padding(.vertical, 12)

            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 5) {
                    if shouldHideMeaning {
                        #if canImport(AppIntents)
                        if #available(iOS 17.0, *) {
                            Button(intent: ScrollingoToggleWidgetMeaningIntent()) {
                                HStack(spacing: 6) {
                                    ScrollingoInlineIcon("eye.fill", size: 13, color: palette.cobalt)
                                    Text("Xem nghĩa")
                                        .font(AppTypography.secondaryButton)
                                }
                                .foregroundStyle(palette.cobalt)
                            }
                            .buttonStyle(.plain)
                        }
                        #endif
                    } else {
                        Text(formattedMeaning(active.vietnameseMeaning))
                            .font(AppTypography.primaryMeaning)
                            .foregroundStyle(palette.meaningText)
                            .lineLimit(2)

                        if !active.exampleSentence.isEmpty {
                            Text(active.exampleSentence)
                                .font(AppTypography.exampleTranslation)
                                .foregroundStyle(palette.secondaryText)
                                .lineLimit(2)
                        }
                    }
                }

                Spacer(minLength: 4)

                #if canImport(AppIntents)
                if #available(iOS 17.0, *) {
                    HStack(spacing: 6) {
                        if entry.snapshot.preferences.displayMode == .flashcard && !shouldHideMeaning {
                            Button(intent: ScrollingoToggleWidgetMeaningIntent()) {
                                ScrollingoInlineIcon("eye.slash", size: 12.5, color: palette.secondaryText)
                                    .frame(width: 30, height: 30)
                                    .background(palette.subtlePillFill)
                                    .clipShape(Circle())
                            }
                            .buttonStyle(.plain)
                        }

                        Button(intent: ScrollingoNextWidgetWordIntent()) {
                            ScrollingoInlineIcon("arrow.clockwise", size: 14, color: palette.cobalt)
                                .frame(width: 32, height: 32)
                                .background(palette.actionCircleFill)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                #endif
            }

            if !nextWords.isEmpty {
                Rectangle()
                    .fill(palette.dividerColor)
                    .frame(height: 1)
                    .padding(.vertical, 12)

                VStack(alignment: .leading, spacing: 9) {
                    ForEach(nextWords) { upcoming in
                        HStack(spacing: 10) {
                            Text(upcoming.word)
                                .font(AppTypography.custom(.notoSansSemiBold, size: 14, relativeTo: .subheadline))
                                .foregroundStyle(palette.primaryText)
                                .lineLimit(1)
                            Spacer()
                            Text(entry.snapshot.preferences.displayMode == .flashcard ? "•••" : formattedMeaning(upcoming.vietnameseMeaning))
                                .font(AppTypography.custom(.notoSansMedium, size: 13, relativeTo: .footnote))
                                .foregroundStyle(palette.secondaryText)
                                .lineLimit(1)
                        }
                    }
                }
            }

            Spacer(minLength: 0)
        }
        .containerBackground(for: .widget) {
            palette.backgroundView(warmGlow: entry.snapshot.streakDays > 0)
        }
    }

    private var accessoryRectangularLayout: some View {
        let active = entry.snapshot.activeWord
        return VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(active.word)
                    .font(AppTypography.custom(.notoSansSemiBold, size: 14, relativeTo: .subheadline))
                    .lineLimit(1)
                Spacer()
                Text("🔥 \(entry.snapshot.streakDays)")
                    .font(AppTypography.custom(.notoSansSemiBold, size: 11.5, relativeTo: .caption2, monospacedDigits: true))
            }
            if !active.ipa.isEmpty {
                Text(active.ipa)
                    .font(AppTypography.custom(.notoSansMedium, size: 11, relativeTo: .caption2))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Text(shouldHideMeaning ? "Scrollingo" : formattedMeaning(active.vietnameseMeaning))
                .font(AppTypography.custom(.notoSansMedium, size: 12, relativeTo: .caption))
                .lineLimit(1)
        }
        .containerBackground(for: .widget) {
            Color.clear
        }
    }
}

private struct ScrollingoWordOfTheDayWidget: Widget {
    let kind: String = "ScrollingoWordOfTheDayWidget"

    var body: some WidgetConfiguration {
        #if canImport(AppIntents)
        AppIntentConfiguration(
            kind: kind,
            intent: ScrollingoWordWidgetConfigurationIntent.self,
            provider: ScrollingoWordAppIntentTimelineProvider()
        ) { entry in
            ScrollingoWordOfTheDayWidgetView(entry: entry)
        }
        .configurationDisplayName("Từ vựng Scrollingo")
        .description("Tự động đổi từ mỗi giờ cùng Mèo Cam.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular])
        #else
        StaticConfiguration(kind: kind, provider: ScrollingoDeckTimelineProvider()) { entry in
            ScrollingoWordOfTheDayWidgetView(entry: entry)
        }
        .configurationDisplayName("Từ vựng Scrollingo")
        .description("Tự động đổi từ mỗi giờ cùng Mèo Cam.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular])
        #endif
    }
}

// MARK: - Widget 2: Chuỗi học & Mục tiêu ngày (Gọn sạch tối đa)

private struct ScrollingoProgressWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.widgetRenderingMode) private var renderingMode
    let entry: ScrollingoDeckTimelineEntry

    private var palette: WidgetThemePalette {
        WidgetThemePalette(colorScheme: colorScheme, renderingMode: renderingMode)
    }

    private var goalProgress: Double {
        let goal = max(1, entry.snapshot.dailyWordGoal)
        return min(1.0, Double(entry.snapshot.todayGoalCompleted) / Double(goal))
    }

    private var streakAccent: Color {
        if entry.snapshot.isStreakProtected { return palette.cobalt }
        return entry.snapshot.streakDays > 0 ? palette.streakOrange : palette.primaryText
    }

    var body: some View {
        switch family {
        case .accessoryInline:
            Label(
                "\(entry.snapshot.streakDays) ngày · \(entry.snapshot.todayGoalCompleted)/\(entry.snapshot.dailyWordGoal)",
                systemImage: entry.snapshot.isStreakProtected ? "snowflake" : "flame.fill"
            )
            .containerBackground(for: .widget) { Color.clear }
            .widgetURL(URL(string: "scrollingo://study"))
        case .accessoryCircular:
            Gauge(value: goalProgress) {
                Image(systemName: entry.snapshot.isStreakProtected ? "snowflake" : "flame.fill")
            } currentValueLabel: {
                Text("\(entry.snapshot.todayGoalCompleted)")
                    .font(AppTypography.custom(.montserratSemiBold, size: 13, relativeTo: .caption, monospacedDigits: true))
            }
            .gaugeStyle(.accessoryCircular)
            .containerBackground(for: .widget) { Color.clear }
            .widgetURL(URL(string: "scrollingo://study"))
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    Image(systemName: entry.snapshot.isStreakProtected ? "snowflake" : "flame.fill")
                    Text("\(entry.snapshot.streakDays) ngày")
                        .font(AppTypography.custom(.notoSansSemiBold, size: 13, relativeTo: .footnote, monospacedDigits: true))
                }
                ProgressView(value: goalProgress)
            }
            .containerBackground(for: .widget) { Color.clear }
            .widgetURL(URL(string: "scrollingo://study"))
        case .systemMedium:
            progressMediumLayout
                .widgetURL(URL(string: "scrollingo://study"))
        default:
            progressSmallLayout
                .widgetURL(URL(string: "scrollingo://study"))
        }
    }

    private var progressSmallLayout: some View {
        let s = entry.snapshot
        let recentDays = s.trailingWeekdays(count: 5, now: entry.date)
        let goalDone = s.todayGoalCompleted >= max(1, s.dailyWordGoal)

        return VStack(spacing: 6) {
            HStack {
                HStack(spacing: 3) {
                    ScrollingoFlameIcon(isFrozen: s.isStreakProtected, size: 13)
                    Text("\(s.streakDays)")
                        .font(AppTypography.custom(.montserratSemiBold, size: 12, relativeTo: .caption, monospacedDigits: true))
                        .foregroundStyle(streakAccent)
                }

                Spacer()
            }

            ZStack {
                Circle()
                    .stroke(palette.subtlePillFill, lineWidth: 7)
                Circle()
                    .trim(from: 0, to: max(0.05, goalProgress))
                    .stroke(
                        goalDone ? palette.learningGreen : palette.streakOrange,
                        style: StrokeStyle(lineWidth: 7, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .widgetAccentable()
                WidgetScrollingoMascot(width: 46)
            }
            .frame(width: 68, height: 68)

            WidgetStreakDayStrip(
                days: recentDays,
                palette: palette,
                circleSize: 15,
                showWeekdayLabelsBelow: false
            )
        }
        .containerBackground(for: .widget) {
            palette.backgroundView(warmGlow: true)
        }
    }

    private var progressMediumLayout: some View {
        let s = entry.snapshot
        let recentDays = s.trailingWeekdays(count: 5, now: entry.date)

        return HStack(alignment: .bottom, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    ScrollingoFlameIcon(isFrozen: s.isStreakProtected, size: 24)
                    Text("\(s.streakDays) ngày")
                        .font(AppTypography.prominentMetric.monospacedDigit())
                        .foregroundStyle(streakAccent)
                        .lineLimit(1)
                }

                Spacer(minLength: 6)

                WidgetStreakDayStrip(
                    days: recentDays,
                    palette: palette,
                    circleSize: 23,
                    showWeekdayLabelsBelow: true
                )
            }

            Spacer(minLength: 4)

            WidgetScrollingoMascot(width: 84)
        }
        .containerBackground(for: .widget) {
            palette.backgroundView(warmGlow: true)
        }
    }
}

private struct ScrollingoProgressWidget: Widget {
    let kind: String = "ScrollingoProgressWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ScrollingoDeckTimelineProvider()) { entry in
            ScrollingoProgressWidgetView(entry: entry)
        }
        .configurationDisplayName("Chuỗi học")
        .description("Theo dõi chuỗi ngày học cùng Mèo Cam.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

// MARK: - Widget 3: Live Activity / Dynamic Island

#if canImport(ActivityKit)
@available(iOS 16.2, *)
private struct ScrollingoUnlockLiveActivityWidget: Widget {
    private let prepBlue = Color(red: 29 / 255.0, green: 107 / 255.0, blue: 255 / 255.0)
    private let learningGreen = Color(red: 88 / 255.0, green: 204 / 255.0, blue: 2 / 255.0)

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ScrollingoUnlockActivityAttributes.self) { context in
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(learningGreen.opacity(0.18))
                        .frame(width: 40, height: 40)
                    ScrollingoInlineIcon(
                        "lock.open.fill",
                        size: 19,
                        color: learningGreen,
                        accentColor: Color(red: 1.0, green: 200.0 / 255.0, blue: 0.0)
                    )
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Đang mở khóa \(context.attributes.appDisplayName)")
                        .font(AppTypography.settingsLabel)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text("Phần thưởng +\(context.attributes.grantedMinutes) phút từ Scrollingo")
                        .font(AppTypography.settingsDescription)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text(timerInterval: context.attributes.startedAt...context.state.expiresAt, countsDown: true)
                    .font(AppTypography.custom(.notoSansMedium, size: 18, relativeTo: .headline, monospacedDigits: true))
                    .foregroundStyle(prepBlue)
                    .multilineTextAlignment(.trailing)
            }
            .padding(14)
            .activityBackgroundTint(Color(red: 246 / 255.0, green: 249 / 255.0, blue: 255 / 255.0))
            .activitySystemActionForegroundColor(prepBlue)
            .widgetURL(URL(string: "scrollingo://limits"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.attributes.appDisplayName, systemImage: "lock.open.fill")
                        .font(AppTypography.custom(.notoSansSemiBold, size: 13, relativeTo: .subheadline))
                        .foregroundStyle(learningGreen)
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(timerInterval: context.attributes.startedAt...context.state.expiresAt, countsDown: true)
                        .font(AppTypography.custom(.notoSansMedium, size: 15, relativeTo: .headline, monospacedDigits: true))
                        .foregroundStyle(prepBlue)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text("Scrollingo · Thưởng +\(context.attributes.grantedMinutes) phút sau Quiz")
                        .font(AppTypography.custom(.notoSansMedium, size: 12, relativeTo: .caption))
                        .foregroundStyle(.secondary)
                }
            } compactLeading: {
                Image(systemName: "lock.open.fill")
                    .imageScale(.small)
                    .fontWeight(.bold)
                    .foregroundStyle(learningGreen)
            } compactTrailing: {
                Text(timerInterval: context.attributes.startedAt...context.state.expiresAt, countsDown: true)
                    .font(AppTypography.custom(.notoSansMedium, size: 12, relativeTo: .caption, monospacedDigits: true))
                    .frame(width: 44)
            } minimal: {
                Image(systemName: "lock.open.fill")
                    .imageScale(.small)
                    .fontWeight(.bold)
                    .foregroundStyle(learningGreen)
            }
            .widgetURL(URL(string: "scrollingo://limits"))
        }
    }
}
#endif

#if canImport(AppIntents)
import AppIntents
#endif

@available(iOSApplicationExtension 18.0, iOS 18.0, *)
struct ScrollingoQuickReviewControlWidget: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "ScrollingoQuickReviewControlWidget") {
            ControlWidgetButton(action: QuickReviewDueWordsIntent()) {
                Label("Ôn nhanh 3 từ", systemImage: "bolt.circle.fill")
            }
        }
        .displayName("Ôn nhanh 3 từ đến hạn")
        .description("Mở nhanh bài ôn 3 từ vựng đến hạn trong Scrollingo.")
    }
}

struct ScrollingoWidgetBundle: WidgetBundle {
    var body: some Widget {
        ScrollingoWordOfTheDayWidget()
        ScrollingoProgressWidget()
        #if canImport(ActivityKit)
        if #available(iOS 16.2, *) {
            ScrollingoUnlockLiveActivityWidget()
        }
        #endif
    }
}

@available(iOSApplicationExtension 18.0, iOS 18.0, *)
struct ScrollingoWidgetBundleiOS18: WidgetBundle {
    var body: some Widget {
        ScrollingoWordOfTheDayWidget()
        ScrollingoProgressWidget()
        #if canImport(ActivityKit)
        ScrollingoUnlockLiveActivityWidget()
        #endif
        ScrollingoQuickReviewControlWidget()
    }
}

@main
enum ScrollingoWidgetExtensionMain {
    static func main() {
        if #available(iOSApplicationExtension 18.0, iOS 18.0, *) {
            ScrollingoWidgetBundleiOS18.main()
        } else {
            ScrollingoWidgetBundle.main()
        }
    }
}
