import Foundation
import Testing
@testable import VocabShield

@Suite("SRS Engine & Leitner Interval Tests")
struct SRSEngineTests {

    let srs = SRSEngine()
    let calendar = Calendar.current
    let now = Date()

    @Test("Level 0 word answering correctFirstTry advances to Level 1 with 1 day interval")
    func testLevel0CorrectFirstTry() {
        let (nextLevel, nextDate, intervalDays, status) = srs.calculateNextReview(
            currentLevel: 0,
            result: .correctFirstTry,
            from: now,
            calendar: calendar
        )

        #expect(nextLevel == 1)
        #expect(intervalDays == 1)
        #expect(status == "learning")

        let expectedDate = calendar.date(byAdding: .day, value: 1, to: now)!
        #expect(calendar.isDate(nextDate, inSameDayAs: expectedDate))
    }

    @Test("Correct answers escalate through Leitner intervals (1, 3, 7, 14, 30 days)")
    func testLeitnerEscalation() {
        // Level 1 -> Level 2: 3 days
        let (lvl2, _, int2, status2) = srs.calculateNextReview(currentLevel: 1, result: .correctFirstTry, from: now)
        #expect(lvl2 == 2)
        #expect(int2 == 3)
        #expect(status2 == "learning")

        // Level 2 -> Level 3: 7 days
        let (lvl3, _, int3, status3) = srs.calculateNextReview(currentLevel: 2, result: .correctFirstTry, from: now)
        #expect(lvl3 == 3)
        #expect(int3 == 7)
        #expect(status3 == "reviewing")

        // Level 3 -> Level 4: 14 days
        let (lvl4, _, int4, status4) = srs.calculateNextReview(currentLevel: 3, result: .correctFirstTry, from: now)
        #expect(lvl4 == 4)
        #expect(int4 == 14)
        #expect(status4 == "reviewing")

        // Level 4 -> Level 5: 30 days (Mastered)
        let (lvl5, _, int5, status5) = srs.calculateNextReview(currentLevel: 4, result: .correctFirstTry, from: now)
        #expect(lvl5 == 5)
        #expect(int5 == 30)
        #expect(status5 == "mastered")

        // Level 5 caps at 5 and 30 days
        let (lvlMax, _, intMax, statusMax) = srs.calculateNextReview(currentLevel: 5, result: .correctFirstTry, from: now)
        #expect(lvlMax == 5)
        #expect(intMax == 30)
        #expect(statusMax == "mastered")
    }

    @Test("Answer with hint prevents mastery escalation and maintains current level")
    func testCorrectWithHintMaintainsLevel() {
        let (lvl, _, _, _) = srs.calculateNextReview(currentLevel: 3, result: .correctWithHint, from: now)
        #expect(lvl == 3)
    }

    @Test("Incorrect answer or revealed resets level to 1 for immediate review next day")
    func testIncorrectResetsLevelToOne() {
        let (lvlIncorrect, _, intInc, statusInc) = srs.calculateNextReview(currentLevel: 4, result: .incorrect, from: now)
        #expect(lvlIncorrect == 1)
        #expect(intInc == 1)
        #expect(statusInc == "learning")

        let (lvlRev, _, intRev, _) = srs.calculateNextReview(currentLevel: 5, result: .revealed, from: now)
        #expect(lvlRev == 1)
        #expect(intRev == 1)
    }

    @Test("applyReview mutates word attributes and creates a persistent ReviewRecord")
    func testApplyReviewCreatesRecord() {
        let word = VocabularyWord(
            word: "persistence",
            partOfSpeech: "noun",
            ipa: "/pəˈsɪstəns/",
            vietnameseMeaning: "sự kiên trì",
            repetitionLevel: 1
        )

        let record = srs.applyReview(
            to: word,
            result: .correctFirstTry,
            hintLevel: 0,
            timeTakenSeconds: 3.5,
            userResponse: "persistence",
            at: now
        )

        #expect(word.repetitionLevel == 2)
        #expect(word.intervalDays == 3)
        #expect(word.correctCount == 1)
        #expect(word.incorrectCount == 0)
        #expect(word.lastReviewedAt == now)
        #expect(word.reviewRecords.count == 1)

        #expect(record.resultTypeRaw == "correctFirstTry")
        #expect(record.userResponse == "persistence")
        #expect(record.timeTakenSeconds == 3.5)
        #expect(record.word?.word == "persistence")
    }
}
