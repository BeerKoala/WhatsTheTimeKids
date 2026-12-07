import XCTest
@testable import WatchLearn

final class TimeLearningEngineTests: XCTestCase {
    func testJourneyRequiresFiveActualHalfHoursInARowBeforeQuarterHoursAcrossSeeds() throws {
        for seed in UInt64(0)..<100 {
            var engine = TimeLearningEngine(seed: seed)
            XCTAssertEqual(engine.masteryThreshold, 5)
            for _ in 0..<5 {
                XCTAssertEqual(engine.currentQuestion.level, .fullHour)
                _ = engine.submit(answer: engine.currentQuestion.time)
                XCTAssertTrue(engine.moveToNextQuestion())
            }
            for index in 0..<5 {
                XCTAssertEqual(engine.currentQuestion.level, .halfHour)
                XCTAssertEqual(engine.currentQuestion.time.minute, 30)
                XCTAssertEqual(engine.progress.masteryCount, index)
                _ = engine.submit(answer: engine.currentQuestion.time)
                XCTAssertTrue(engine.moveToNextQuestion())
            }
            XCTAssertEqual(engine.currentQuestion.level, .quarterHour)
        }
    }

    func testMistakeRestartsTheRunOfCorrectAnswersNeededForTheNextLevel() throws {
        var engine = TimeLearningEngine(seed: 31)
        for _ in 0..<4 {
            _ = try XCTUnwrap(engine.submit(answer: engine.currentQuestion.time))
            XCTAssertTrue(engine.moveToNextQuestion())
        }
        XCTAssertEqual(engine.progress.masteryCount, 4)

        let wrong = try XCTUnwrap(
            engine.currentQuestion.choices.first { $0 != engine.currentQuestion.time }
        )
        let miss = try XCTUnwrap(engine.submit(answer: wrong))
        XCTAssertFalse(miss.isCorrect)
        XCTAssertEqual(engine.progress.masteryCount, 0)
        XCTAssertEqual(engine.progress.level, .fullHour)

        // The corrected retry starts a new run; four more are still needed.
        for _ in 0..<4 {
            let result = try XCTUnwrap(engine.submit(answer: engine.currentQuestion.time))
            XCTAssertNil(result.unlockedLevel)
            XCTAssertTrue(engine.moveToNextQuestion())
        }
        XCTAssertEqual(engine.progress.level, .fullHour)
        let unlock = try XCTUnwrap(engine.submit(answer: engine.currentQuestion.time))
        XCTAssertEqual(unlock.unlockedLevel, .halfHour)
        XCTAssertEqual(engine.progress.level, .halfHour)
    }

    func testMistakeAfterCurriculumCompletionKeepsChampionProgress() throws {
        var engine = TimeLearningEngine(startingLevel: .anyMinute, seed: 32, masteryThreshold: 1)
        _ = try XCTUnwrap(engine.submit(answer: engine.currentQuestion.time))
        XCTAssertTrue(engine.moveToNextQuestion())
        let wrong = try XCTUnwrap(
            engine.currentQuestion.choices.first { $0 != engine.currentQuestion.time }
        )
        _ = try XCTUnwrap(engine.submit(answer: wrong))
        XCTAssertTrue(engine.progress.curriculumCompleted)
        XCTAssertEqual(engine.progress.masteryCount, 1)
    }

    func testRestoredMasteryCannotExceedCurrentStreak() throws {
        let legacyJSON = Data(
            """
            {
              "level": 1,
              "masteryCount": 3,
              "totalCorrect": 10,
              "totalAttempts": 12,
              "totalStars": 25,
              "currentStreak": 1,
              "longestStreak": 6,
              "curriculumCompleted": false
            }
            """.utf8
        )
        let progress = try JSONDecoder().decode(LearningProgress.self, from: legacyJSON)
        let engine = TimeLearningEngine(restoredProgress: progress, seed: 33)
        XCTAssertEqual(engine.progress.level, .halfHour)
        XCTAssertEqual(engine.progress.masteryCount, 1)
    }

    func testDefaultLessonStartsInGermanFullHourEasyMode() {
        let engine = TimeLearningEngine()

        XCTAssertEqual(engine.language, .german)
        XCTAssertEqual(engine.progress.level, .fullHour)
        XCTAssertEqual(engine.currentQuestion.level, .fullHour)
        XCTAssertEqual(engine.currentQuestion.time.minute, 0)
        XCTAssertFalse(engine.isAwaitingNextQuestion)
    }

    func testEveryLevelOnlyGeneratesSupportedTimesAndPedagogicalChoices() throws {
        for level in TimeLearningLevel.allCases {
            var engine = TimeLearningEngine(
                language: .english,
                startingLevel: level,
                seed: UInt64(level.rawValue + 100),
                masteryThreshold: 1_000
            )

            for _ in 0..<80 {
                let question = engine.currentQuestion
                XCTAssertEqual(question.level, level)
                XCTAssertTrue(level.supports(question.time), "Unsupported time at \(level)")
                XCTAssertEqual(question.choices.count, 4)
                XCTAssertEqual(Set(question.choices).count, 4)
                XCTAssertEqual(question.choices.filter { $0 == question.time }.count, 1)
                XCTAssertTrue(
                    question.choices.allSatisfy(level.supports),
                    "A choice introduced minutes beyond \(level)"
                )

                let result = try XCTUnwrap(engine.submit(answer: question.time))
                XCTAssertTrue(result.isCorrect)
                XCTAssertTrue(engine.moveToNextQuestion())
            }
        }
    }

    func testSeedProducesIdenticalQuestionSequence() throws {
        var first = TimeLearningEngine(
            language: .german,
            startingLevel: .anyMinute,
            seed: 42,
            masteryThreshold: 100
        )
        var second = TimeLearningEngine(
            language: .english,
            startingLevel: .anyMinute,
            seed: 42,
            masteryThreshold: 100
        )

        for _ in 0..<20 {
            XCTAssertEqual(first.currentQuestion, second.currentQuestion)
            _ = try XCTUnwrap(first.submit(answer: first.currentQuestion.time))
            _ = try XCTUnwrap(second.submit(answer: second.currentQuestion.time))
            XCTAssertTrue(first.moveToNextQuestion())
            XCTAssertTrue(second.moveToNextQuestion())
        }
    }

    func testIncorrectAnswersRevealHintsInDeterministicOrder() throws {
        var engine = TimeLearningEngine(seed: 7)
        let wrongAnswer = try XCTUnwrap(
            engine.currentQuestion.choices.first { $0 != engine.currentQuestion.time }
        )

        let first = try XCTUnwrap(engine.submit(answer: wrongAnswer))
        XCTAssertFalse(first.isCorrect)
        XCTAssertEqual(first.hint?.focus, .hourHand)
        XCTAssertNil(first.reward)
        XCTAssertEqual(engine.progress.masteryCount, 0)

        let second = try XCTUnwrap(engine.submit(answer: wrongAnswer))
        XCTAssertEqual(second.hint?.focus, .minuteHand)

        let third = try XCTUnwrap(engine.submit(answer: wrongAnswer))
        XCTAssertEqual(third.hint?.focus, .spokenTime)

        let fourth = try XCTUnwrap(engine.submit(answer: wrongAnswer))
        XCTAssertEqual(fourth.hint?.focus, .spokenTime)
        XCTAssertEqual(engine.progress.totalAttempts, 4)
    }

    func testRewardsDecreaseAfterHelpButNeverPunish() throws {
        var firstTryEngine = TimeLearningEngine(seed: 11)
        let firstTry = try XCTUnwrap(
            firstTryEngine.submit(answer: firstTryEngine.currentQuestion.time)
        )
        XCTAssertEqual(firstTry.reward?.stars, 3)
        XCTAssertEqual(firstTryEngine.progress.totalStars, 3)

        var helpedEngine = TimeLearningEngine(seed: 11)
        let wrong = try XCTUnwrap(
            helpedEngine.currentQuestion.choices.first { $0 != helpedEngine.currentQuestion.time }
        )
        _ = helpedEngine.submit(answer: wrong)
        let afterOneHint = try XCTUnwrap(
            helpedEngine.submit(answer: helpedEngine.currentQuestion.time)
        )
        XCTAssertEqual(afterOneHint.reward?.stars, 2)

        var moreHelpEngine = TimeLearningEngine(seed: 11)
        let anotherWrong = try XCTUnwrap(
            moreHelpEngine.currentQuestion.choices.first { $0 != moreHelpEngine.currentQuestion.time }
        )
        _ = moreHelpEngine.submit(answer: anotherWrong)
        _ = moreHelpEngine.submit(answer: anotherWrong)
        let afterMoreHelp = try XCTUnwrap(
            moreHelpEngine.submit(answer: moreHelpEngine.currentQuestion.time)
        )
        XCTAssertEqual(afterMoreHelp.reward?.stars, 1)
        XCTAssertEqual(moreHelpEngine.progress.totalStars, 1)
    }

    func testCorrectAnswerCannotAwardTwiceAndQuestionRequiresSuccessToAdvance() throws {
        var engine = TimeLearningEngine(seed: 88)
        let originalQuestion = engine.currentQuestion

        XCTAssertFalse(engine.moveToNextQuestion())
        _ = try XCTUnwrap(engine.submit(answer: originalQuestion.time))
        XCTAssertNil(engine.submit(answer: originalQuestion.time))
        XCTAssertEqual(engine.progress.totalCorrect, 1)
        XCTAssertEqual(engine.progress.totalStars, 3)

        XCTAssertTrue(engine.moveToNextQuestion())
        XCTAssertNotEqual(engine.currentQuestion.id, originalQuestion.id)
        XCTAssertFalse(engine.isAwaitingNextQuestion)
    }

    func testMasteryUnlocksNextLevelAtExactThreshold() throws {
        var engine = TimeLearningEngine(
            startingLevel: .fullHour,
            seed: 91,
            masteryThreshold: 2
        )

        let first = try XCTUnwrap(engine.submit(answer: engine.currentQuestion.time))
        XCTAssertNil(first.unlockedLevel)
        XCTAssertEqual(engine.progress.masteryCount, 1)
        XCTAssertTrue(engine.moveToNextQuestion())

        let second = try XCTUnwrap(engine.submit(answer: engine.currentQuestion.time))
        XCTAssertEqual(second.unlockedLevel, .halfHour)
        XCTAssertEqual(second.reward?.kind, .levelBadge)
        XCTAssertEqual(engine.progress.level, .halfHour)
        XCTAssertEqual(engine.progress.masteryCount, 0)

        XCTAssertTrue(engine.moveToNextQuestion())
        XCTAssertEqual(engine.currentQuestion.level, .halfHour)
    }

    func testFinalLevelAwardsCurriculumBadgeOnce() throws {
        var engine = TimeLearningEngine(
            startingLevel: .anyMinute,
            seed: 123,
            masteryThreshold: 1
        )

        let completion = try XCTUnwrap(engine.submit(answer: engine.currentQuestion.time))
        XCTAssertTrue(completion.completedCurriculum)
        XCTAssertEqual(completion.reward?.kind, .clockChampionBadge)
        XCTAssertTrue(engine.progress.curriculumCompleted)

        XCTAssertTrue(engine.moveToNextQuestion())
        let laterSuccess = try XCTUnwrap(engine.submit(answer: engine.currentQuestion.time))
        XCTAssertFalse(laterSuccess.completedCurriculum)
        XCTAssertEqual(laterSuccess.reward?.kind, .starBurst)
    }

    func testParentLevelSelectionRetainsEarnedTotalsButResetsCurrentMastery() throws {
        var engine = TimeLearningEngine(masteryThreshold: 5)
        _ = try XCTUnwrap(engine.submit(answer: engine.currentQuestion.time))
        XCTAssertEqual(engine.progress.totalStars, 3)

        engine.start(level: .quarterHour)

        XCTAssertEqual(engine.progress.level, .quarterHour)
        XCTAssertEqual(engine.currentQuestion.level, .quarterHour)
        XCTAssertEqual(engine.progress.masteryCount, 0)
        XCTAssertEqual(engine.progress.currentStreak, 0)
        XCTAssertEqual(engine.progress.totalStars, 3)
        XCTAssertFalse(engine.isAwaitingNextQuestion)
    }

    func testClockTimeNormalizesAndCalculatesHandAngles() {
        XCTAssertEqual(ClockTime(hour: 12, minute: 60), ClockTime(hour: 1, minute: 0))
        XCTAssertEqual(ClockTime(hour: 1, minute: -60), ClockTime(hour: 12, minute: 0))
        XCTAssertEqual(ClockTime(hour: 0, minute: -1), ClockTime(hour: 11, minute: 59))

        let threeThirty = ClockTime(hour: 3, minute: 30)
        XCTAssertEqual(threeThirty.hourHandDegrees, 105, accuracy: 0.0001)
        XCTAssertEqual(threeThirty.minuteHandDegrees, 180, accuracy: 0.0001)
    }

    func testNaturalTimeSpeechInGermanAndEnglish() {
        XCTAssertEqual(ClockTime(hour: 1, minute: 0).spokenText(language: .german), "ein Uhr")
        XCTAssertEqual(ClockTime(hour: 1, minute: 0).spokenText(language: .english), "one o'clock")
        XCTAssertEqual(ClockTime(hour: 3, minute: 15).spokenText(language: .german), "Viertel nach drei")
        XCTAssertEqual(ClockTime(hour: 3, minute: 15).spokenText(language: .english), "quarter past three")
        XCTAssertEqual(ClockTime(hour: 3, minute: 30).spokenText(language: .german), "Halb vier")
        XCTAssertEqual(ClockTime(hour: 3, minute: 30).spokenText(language: .english), "half past three")
        XCTAssertEqual(ClockTime(hour: 3, minute: 45).spokenText(language: .german), "Viertel vor vier")
        XCTAssertEqual(ClockTime(hour: 3, minute: 45).spokenText(language: .english), "quarter to four")
        XCTAssertEqual(ClockTime(hour: 3, minute: 37).spokenText(language: .german), "dreiundzwanzig vor vier")
        XCTAssertEqual(ClockTime(hour: 3, minute: 37).spokenText(language: .english), "twenty-three to four")
    }

    func testEveryLocalizedKeyHasGermanAndEnglishCopy() {
        for key in LearningStringKey.allCases {
            let german = LearningCopy.text(key, language: .german)
            let english = LearningCopy.text(key, language: .english)

            XCTAssertFalse(german.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            XCTAssertFalse(english.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            XCTAssertNotEqual(german, english, "Key \(key) was not translated")
        }
    }

    func testEveryLevelAndHeroHasLocalizedNames() {
        for level in TimeLearningLevel.allCases {
            XCTAssertNotEqual(level.title(language: .german), level.title(language: .english))
            XCTAssertNotEqual(level.shortTitle(language: .german), level.shortTitle(language: .english))
        }

        XCTAssertEqual(Set(HeroTheme.allCases.map(\.assetName)).count, HeroTheme.allCases.count)
        for hero in HeroTheme.allCases {
            XCTAssertFalse(hero.name(language: .german).isEmpty)
            XCTAssertFalse(hero.name(language: .english).isEmpty)
            XCTAssertNotEqual(hero.name(language: .german), hero.name(language: .english))
        }
    }

    func testFeedbackAndHintsFollowSelectedLanguage() throws {
        var germanEngine = TimeLearningEngine(language: .german, seed: 501)
        let germanWrong = try XCTUnwrap(
            germanEngine.currentQuestion.choices.first { $0 != germanEngine.currentQuestion.time }
        )
        let germanResult = try XCTUnwrap(germanEngine.submit(answer: germanWrong))
        XCTAssertEqual(germanResult.message, "Fast! Versuch es noch einmal.")
        XCTAssertTrue(germanResult.hint?.message.contains("kurze Zeiger") == true)

        var englishEngine = TimeLearningEngine(language: .english, seed: 501)
        let englishWrong = try XCTUnwrap(
            englishEngine.currentQuestion.choices.first { $0 != englishEngine.currentQuestion.time }
        )
        let englishResult = try XCTUnwrap(englishEngine.submit(answer: englishWrong))
        XCTAssertEqual(englishResult.message, "Almost! Try once more.")
        XCTAssertTrue(englishResult.hint?.message.contains("short hand") == true)
    }

    func testChangingEngineLanguageChangesSubsequentFeedbackWithoutChangingQuestion() throws {
        var engine = TimeLearningEngine(language: .german, seed: 902)
        let question = engine.currentQuestion
        engine.setLanguage(.english)

        XCTAssertEqual(engine.currentQuestion, question)
        let evaluation = try XCTUnwrap(engine.submit(answer: question.time))
        XCTAssertTrue(evaluation.message.hasPrefix("Correct!"))
        XCTAssertTrue(evaluation.explanation.contains("long hand"))
    }
}

final class LearningProgressPersistenceTests: XCTestCase {
    func testLearningProgressCodableRoundTripPreservesEarnedState() throws {
        var engine = TimeLearningEngine(seed: 700, masteryThreshold: 2)

        _ = try XCTUnwrap(engine.submit(answer: engine.currentQuestion.time))
        XCTAssertTrue(engine.moveToNextQuestion())
        _ = try XCTUnwrap(engine.submit(answer: engine.currentQuestion.time))
        XCTAssertTrue(engine.moveToNextQuestion())
        let wrongAnswer = try XCTUnwrap(
            engine.currentQuestion.choices.first { $0 != engine.currentQuestion.time }
        )
        _ = try XCTUnwrap(engine.submit(answer: wrongAnswer))

        let data = try JSONEncoder().encode(engine.progress)
        let restored = try JSONDecoder().decode(LearningProgress.self, from: data)

        XCTAssertEqual(restored, engine.progress)
        XCTAssertEqual(restored.level, .halfHour)
        XCTAssertEqual(restored.totalCorrect, 2)
        XCTAssertEqual(restored.totalAttempts, 3)
        XCTAssertEqual(restored.totalStars, 6)
        XCTAssertEqual(restored.currentStreak, 0)
        XCTAssertEqual(restored.longestStreak, 2)
    }

    func testLearningProgressDecodeNormalizesDamagedStatistics() throws {
        let damagedJSON = Data(
            """
            {
              "level": 2,
              "masteryCount": -3,
              "totalCorrect": 2,
              "totalAttempts": 1,
              "totalStars": 999,
              "currentStreak": 8,
              "longestStreak": -4,
              "curriculumCompleted": true
            }
            """.utf8
        )

        let restored = try JSONDecoder().decode(LearningProgress.self, from: damagedJSON)

        XCTAssertEqual(restored.level, .quarterHour)
        XCTAssertEqual(restored.masteryCount, 0)
        XCTAssertEqual(restored.totalCorrect, 2)
        XCTAssertEqual(restored.totalAttempts, 2)
        XCTAssertEqual(restored.totalStars, 6)
        XCTAssertEqual(restored.currentStreak, 2)
        XCTAssertEqual(restored.longestStreak, 2)
        XCTAssertFalse(restored.curriculumCompleted)
    }

    func testEngineRestoresLevelAndClampsMasteryToCurrentThreshold() throws {
        let damagedJSON = Data(
            """
            {
              "level": 3,
              "masteryCount": 500,
              "totalCorrect": 12,
              "totalAttempts": 15,
              "totalStars": 25,
              "currentStreak": 3,
              "longestStreak": 8,
              "curriculumCompleted": false
            }
            """.utf8
        )
        let progress = try JSONDecoder().decode(LearningProgress.self, from: damagedJSON)

        let engine = TimeLearningEngine(
            language: .english,
            restoredProgress: progress,
            seed: 701,
            masteryThreshold: 4
        )

        XCTAssertEqual(engine.progress.level, .fiveMinutes)
        XCTAssertEqual(engine.currentQuestion.level, .fiveMinutes)
        XCTAssertEqual(engine.progress.masteryCount, 3)
        XCTAssertEqual(engine.progress.totalCorrect, 12)
        XCTAssertEqual(engine.progress.totalStars, 25)
        XCTAssertEqual(engine.progress.currentStreak, 3)
        XCTAssertEqual(engine.progress.longestStreak, 8)
    }

    func testExtremeCorruptStatisticsCannotOverflowOnNextAnswer() throws {
        let maximum = Int.max
        let damagedJSON = Data(
            """
            {
              "level": 0,
              "masteryCount": \(maximum),
              "totalCorrect": \(maximum),
              "totalAttempts": \(maximum),
              "totalStars": \(maximum),
              "currentStreak": \(maximum),
              "longestStreak": \(maximum),
              "curriculumCompleted": false
            }
            """.utf8
        )
        let progress = try JSONDecoder().decode(LearningProgress.self, from: damagedJSON)
        var engine = TimeLearningEngine(
            restoredProgress: progress,
            seed: 706,
            masteryThreshold: 4
        )

        XCTAssertLessThan(engine.progress.totalAttempts, Int.max / 2)
        XCTAssertNotNil(engine.submit(answer: engine.currentQuestion.time))
        XCTAssertGreaterThan(engine.progress.totalAttempts, 0)
    }

    func testProgressStoreRoundTripsAndClearsCorruptData() throws {
        let fixture = makeStoreFixture()
        defer { fixture.defaults.removePersistentDomain(forName: fixture.suiteName) }

        var engine = TimeLearningEngine(seed: 702)
        _ = try XCTUnwrap(engine.submit(answer: engine.currentQuestion.time))

        XCTAssertTrue(fixture.store.save(engine.progress))
        XCTAssertEqual(fixture.store.load(), engine.progress)

        fixture.defaults.set(Data("not-json".utf8), forKey: LearningProgressStore.defaultKey)
        XCTAssertNil(fixture.store.load())
        XCTAssertNil(fixture.defaults.object(forKey: LearningProgressStore.defaultKey))
    }

    @MainActor
    func testViewModelPersistsMutationsAndNextInstanceRestoresThem() throws {
        let fixture = makeStoreFixture()
        defer { fixture.defaults.removePersistentDomain(forName: fixture.suiteName) }

        let first = LearningViewModel(seed: 703, progressStore: fixture.store)
        first.choose(first.question.time)
        XCTAssertEqual(fixture.store.load(), first.progress)
        first.continueLesson()
        first.start(level: .fiveMinutes)

        let expectedProgress = first.progress
        let second = LearningViewModel(seed: 704, progressStore: fixture.store)

        XCTAssertEqual(second.progress, expectedProgress)
        XCTAssertEqual(second.progress.level, .fiveMinutes)
        XCTAssertEqual(second.question.level, .fiveMinutes)
        XCTAssertEqual(second.progress.totalCorrect, 1)
        XCTAssertEqual(second.progress.totalStars, 3)
    }

    @MainActor
    func testOnlySpokenCorrectAnswerAdvancesAfterFeedbackCompletion() {
        let voiceViewModel = LearningViewModel(seed: 707)
        let spokenQuestionID = voiceViewModel.question.id

        voiceViewModel.chooseSpoken(voiceViewModel.question.time)

        XCTAssertEqual(voiceViewModel.question.id, spokenQuestionID)
        XCTAssertTrue(voiceViewModel.canContinue)
        voiceViewModel.continueAfterSpokenFeedback(questionID: spokenQuestionID)
        XCTAssertNotEqual(voiceViewModel.question.id, spokenQuestionID)

        let tapViewModel = LearningViewModel(seed: 708)
        let tappedQuestionID = tapViewModel.question.id

        tapViewModel.choose(tapViewModel.question.time)
        tapViewModel.continueAfterSpokenFeedback(questionID: tappedQuestionID)

        XCTAssertEqual(tapViewModel.question.id, tappedQuestionID)
        XCTAssertTrue(tapViewModel.canContinue)
        tapViewModel.continueLesson()
        XCTAssertNotEqual(tapViewModel.question.id, tappedQuestionID)

        let fallbackViewModel = LearningViewModel(seed: 710)
        let fallbackQuestionID = fallbackViewModel.question.id
        fallbackViewModel.chooseSpoken(fallbackViewModel.question.time)
        fallbackViewModel.continueLesson()
        let manuallyAdvancedQuestionID = fallbackViewModel.question.id

        fallbackViewModel.continueAfterSpokenFeedback(
            questionID: fallbackQuestionID
        )

        XCTAssertEqual(
            fallbackViewModel.question.id,
            manuallyAdvancedQuestionID,
            "a late drain after manual Next must not advance twice"
        )

        let cancelledViewModel = LearningViewModel(seed: 711)
        let cancelledQuestionID = cancelledViewModel.question.id
        cancelledViewModel.chooseSpoken(cancelledViewModel.question.time)
        cancelledViewModel.cancelSpokenAutoAdvance()
        cancelledViewModel.continueAfterSpokenFeedback(
            questionID: cancelledQuestionID
        )
        XCTAssertEqual(cancelledViewModel.question.id, cancelledQuestionID)
    }

    @MainActor
    func testViewModelFallsBackToCleanProgressWhenStoreIsCorrupt() {
        let fixture = makeStoreFixture()
        defer { fixture.defaults.removePersistentDomain(forName: fixture.suiteName) }
        fixture.defaults.set("wrong-value-type", forKey: LearningProgressStore.defaultKey)

        let viewModel = LearningViewModel(seed: 705, progressStore: fixture.store)

        XCTAssertEqual(viewModel.progress, LearningProgress())
        XCTAssertEqual(fixture.store.load(), LearningProgress())
    }

    private func makeStoreFixture() -> (
        store: LearningProgressStore,
        defaults: UserDefaults,
        suiteName: String
    ) {
        let suiteName = "LearningProgressPersistenceTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return (LearningProgressStore(defaults: defaults), defaults, suiteName)
    }

    func testRussianClockReadingAndPlurals() {
        let expected: [(Int, Int, String)] = [
            (4, 0, "четыре часа"), (1, 0, "час"), (12, 0, "двенадцать часов"),
            (4, 15, "четверть пятого"), (4, 30, "половина пятого"), (12, 30, "половина первого"),
            (4, 45, "без четверти пять"), (12, 45, "без четверти час"),
            (4, 5, "пять минут пятого"), (4, 1, "одна минута пятого"), (4, 22, "двадцать две минуты пятого"),
            (4, 40, "без двадцати пять"), (4, 35, "без двадцати пяти пять"),
            (4, 59, "без одной минуты пять"), (4, 57, "без трёх минут пять")
        ]
        for (hour, minute, text) in expected {
            XCTAssertEqual(ClockTime(hour: hour, minute: minute).spokenText(language: .russian), text)
        }
        XCTAssertEqual(LearningCopy.correctFeedback(stars: 1, language: .russian), "Правильно! Ты получаешь 1 звезду.")
        XCTAssertEqual(LearningCopy.correctFeedback(stars: 3, language: .russian), "Правильно! Ты получаешь 3 звезды.")
        XCTAssertEqual(RussianPlural.form(11, one: "a", few: "b", many: "c"), "c")
        XCTAssertEqual(RussianPlural.form(21, one: "a", few: "b", many: "c"), "a")
        var engine = TimeLearningEngine(language: .russian, seed: 5)
        let wrong = engine.currentQuestion.choices.first { $0 != engine.currentQuestion.time }!
        XCTAssertEqual(engine.submit(answer: wrong)?.message, "Почти! Попробуй ещё раз.")
    }

    func testTwentyFourHourTimesKeepTheDialAndWrapAtMidnight() throws {
        let afternoon = ClockTime(dayHour: 16, minute: 30)
        XCTAssertEqual(afternoon.hour, 4)
        XCTAssertEqual(afternoon.dayHour, 16)
        XCTAssertEqual(afternoon.digitalText(language: .german), "16:30")
        XCTAssertEqual(afternoon.hourHandDegrees, ClockTime(hour: 4, minute: 30).hourHandDegrees)
        XCTAssertEqual(afternoon.spokenText(language: .russian), "половина пятого")
        XCTAssertTrue(afternoon.showsSameDial(as: ClockTime(hour: 4, minute: 30)))
        XCTAssertNotEqual(afternoon, ClockTime(hour: 4, minute: 30))

        let midnight = ClockTime(dayHour: 0, minute: 5)
        XCTAssertEqual(midnight.hour, 12)
        XCTAssertEqual(midnight.digitalText(language: .english), "0:05")
        XCTAssertEqual(ClockTime(dayHour: 23, minute: 60), ClockTime(dayHour: 0, minute: 0))
        XCTAssertEqual(ClockTime(dayHour: -1, minute: 0), ClockTime(dayHour: 23, minute: 0))

        // Answers saved before the 24-hour mode keep decoding as twelve-hour times.
        let legacy = try JSONDecoder().decode(ClockTime.self, from: Data(#"{"hour":4,"minute":30}"#.utf8))
        XCTAssertEqual(legacy, ClockTime(hour: 4, minute: 30))
        XCTAssertNil(legacy.dayHour)
    }

    func testTwentyFourHourQuestionsUseTheWholeDayWithoutAmbiguousChoices() throws {
        var seenHours = Set<Int>()
        for level in TimeLearningLevel.allCases {
            var engine = TimeLearningEngine(startingLevel: level, seed: UInt64(level.rawValue + 40),
                                            masteryThreshold: 1_000, uses24HourClock: true)
            for _ in 0..<120 {
                let question = engine.currentQuestion
                let dayHour = try XCTUnwrap(question.time.dayHour)
                XCTAssertTrue((0...23).contains(dayHour))
                seenHours.insert(dayHour)
                XCTAssertEqual(question.choices.count, 4)
                XCTAssertTrue(question.choices.allSatisfy { $0.dayHour != nil && level.supports($0) })
                for first in question.choices {
                    for second in question.choices where first != second {
                        XCTAssertFalse(first.showsSameDial(as: second), "\(first) and \(second) look identical")
                    }
                }
                _ = try XCTUnwrap(engine.submit(answer: question.time))
                XCTAssertTrue(engine.moveToNextQuestion())
            }
        }
        XCTAssertEqual(seenHours, Set(0...23))
        XCTAssertNil(TimeLearningEngine(seed: 1).currentQuestion.time.dayHour)
    }

    func testSwitchingToTwentyFourHoursReplacesAnUnansweredQuestion() throws {
        var engine = TimeLearningEngine(seed: 77)
        XCTAssertNil(engine.currentQuestion.time.dayHour)
        engine.setUses24HourClock(true)
        XCTAssertNotNil(engine.currentQuestion.time.dayHour)
        XCTAssertEqual(engine.attemptsForCurrentQuestion, 0)

        _ = try XCTUnwrap(engine.submit(answer: engine.currentQuestion.time))
        engine.setUses24HourClock(false)
        XCTAssertNotNil(engine.currentQuestion.time.dayHour, "An answered question stays visible")
        XCTAssertTrue(engine.moveToNextQuestion())
        XCTAssertNil(engine.currentQuestion.time.dayHour)
    }

    @MainActor
    func testSpokenTwelveHourReadingAnswersATwentyFourHourQuestion() {
        let model = LearningViewModel(seed: 708, uses24HourClock: true)
        let target = model.question.time
        model.chooseSpoken(ClockTime(hour: target.hour, minute: target.minute))
        XCTAssertEqual(model.evaluation?.isCorrect, true)
        XCTAssertEqual(model.selectedAnswer, target)
    }

    func testReadAloudTextFollowsWhatTheAnswerButtonShows() {
        let twelveHour = ClockTime(hour: 4, minute: 30)
        XCTAssertEqual(twelveHour.readAloudText(language: .german), "Halb fünf")
        XCTAssertEqual(twelveHour.readAloudText(language: .english), "half past four")
        XCTAssertEqual(twelveHour.readAloudText(language: .russian), "половина пятого")

        let twentyFourHour = ClockTime(dayHour: 16, minute: 30)
        XCTAssertEqual(twentyFourHour.readAloudText(language: .german), "16:30 Uhr")
        XCTAssertEqual(twentyFourHour.readAloudText(language: .english), "16:30")
        XCTAssertEqual(twentyFourHour.readAloudText(language: .russian), "16:30")
    }

    func testFourChoicesStayWithinSixHoursAndUseTheLevelMinutes() throws {
        for uses24HourClock in [false, true] {
            for level in TimeLearningLevel.allCases {
                for seed in UInt64(0)..<30 {
                    var engine = TimeLearningEngine(startingLevel: level, seed: seed,
                                                    masteryThreshold: 1_000, uses24HourClock: uses24HourClock)
                    for _ in 0..<10 {
                        let question = engine.currentQuestion
                        XCTAssertEqual(Set(question.choices).count, 4)
                        XCTAssertEqual(question.choices.filter { $0 == question.time }.count, 1)
                        XCTAssertTrue(question.choices.allSatisfy(level.supports))
                        XCTAssertTrue(question.choices.allSatisfy { ($0.dayHour == nil) == !uses24HourClock })
                        XCTAssertTrue(question.choices.allSatisfy { question.time.minutesApart(from: $0) <= 6 * 60 },
                                      "\(question.choices) strays more than six hours from \(question.time)")
                        _ = try XCTUnwrap(engine.submit(answer: question.time))
                        XCTAssertTrue(engine.moveToNextQuestion())
                    }
                }
            }
        }
        XCTAssertEqual(ClockTime(dayHour: 23, minute: 30).minutesApart(from: ClockTime(dayHour: 0, minute: 30)), 60)
        XCTAssertEqual(ClockTime(dayHour: 4, minute: 30).minutesApart(from: ClockTime(dayHour: 16, minute: 30)), 720)
        XCTAssertEqual(ClockTime(hour: 12, minute: 0).minutesApart(from: ClockTime(hour: 1, minute: 0)), 60)
    }
}
