//
//  WhatsTheTimeKidsUITests.swift
//  WhatsTheTimeKidsUITests
//
//  Created by Alex Dess.
//  Modified by Beer_Koala.
//

import XCTest

@MainActor
final class WhatsTheTimeKidsUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testJourneyProfilesResetAndNavigation() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--english"]
        app.launch()
        XCTAssertFalse(app.buttons["Deutsch"].exists)
        app.buttons["answer-choice-5-0"].tap()
        // After a wrong answer the screen scrolls its feedback into view. A tap
        // that lands during that scroll can miss the button, so wait for the
        // feedback and confirm the correct answer was recorded (Next appears).
        let next = app.buttons["next-question-button"]
        let correctChoice = app.buttons["answer-choice-4-0"]
        for _ in 0..<3 where !next.exists {
            _ = app.descendants(matching: .any)["answer-feedback"].waitForExistence(timeout: 3)
            correctChoice.tap()
            _ = next.waitForExistence(timeout: 3)
        }
        XCTAssertTrue(next.exists, "The correct answer must be recorded")
        app.buttons["journey-tab"].tap()
        XCTAssertTrue(app.staticTexts["Try-again answers"].waitForExistence(timeout: 3))
        app.buttons["add-child"].tap()
        XCTAssertTrue(app.navigationBars["New child"].waitForExistence(timeout: 3))
        app.textFields["child-name-field"].tap()
        app.textFields["child-name-field"].typeText("Mika")
        app.buttons["save-child"].tap()
        XCTAssertTrue(app.buttons["child-Mika"].waitForExistence(timeout: 3))
        app.buttons["journey-back-to-clock"].tap()
        app.buttons["parent-settings-button"].tap()
        app.buttons["reset-journey"].tap()
        XCTAssertTrue(app.staticTexts["Reset Mika's journey?"].waitForExistence(timeout: 3))
        app.buttons["Erase this journey"].tap()
        app.buttons["settings-done-button"].tap()
        app.buttons["current-child-button"].tap()
        app.buttons["child-My Time Hero"].tap()
        let correct = app.staticTexts["Correct!"]
        scrollTo(correct, in: app, fullyVisible: true)
        XCTAssertTrue(correct.isHittable)
        let retry = app.staticTexts["Practise again"]
        scrollTo(retry, in: app, fullyVisible: true)
        XCTAssertTrue(retry.isHittable)
        app.buttons["journey-back-to-clock"].tap()
        XCTAssertTrue(app.buttons["parent-settings-button"].isHittable)
    }

    func testJourneyResetIsDirectAndGermanFooterClearsNavigation() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing"]
        app.launch()
        app.buttons["answer-choice-4-0"].tap()
        app.buttons["journey-tab"].tap()
        app.buttons["add-child"].tap()
        app.textFields["child-name-field"].tap()
        app.textFields["child-name-field"].typeText("Mika")
        app.buttons["save-child"].tap()
        app.buttons["journey-back-to-clock"].tap()
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "answer-choice-")).firstMatch.tap()
        app.buttons["journey-tab"].tap()
        let reset = app.buttons["journey-reset"]
        scrollTo(reset, in: app, fullyVisible: true)
        reset.tap()
        XCTAssertTrue(app.staticTexts["Lernreise von Mika zurücksetzen?"].waitForExistence(timeout: 3))
        app.buttons["Diese Lernreise löschen"].tap()
        let note = app.staticTexts["journey-storage-note"]
        for _ in 0..<7 where !note.isHittable { app.swipeUp() }
        app.swipeUp() // Settle at the actual end, not a partially visible footer.
        XCTAssertTrue(app.staticTexts["journey-empty-answers"].isHittable)
        XCTAssertEqual(note.label, "Namen, Fortschritt und die letzten 500 Antworten je Kind bleiben auf diesem Gerät.")
        XCTAssertGreaterThan(note.frame.height, 30, "The note must wrap onto multiple visible lines.")
        XCTAssertLessThan(note.frame.maxY, app.buttons["journey-tab"].frame.minY,
                          "The complete storage note must clear the bottom navigation.")
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "German journey footer after selected-child reset"
        screenshot.lifetime = .keepAlways
        add(screenshot)
        let originalChild = app.buttons["child-Mein Zeitheld"]
        for _ in 0..<8 where !originalChild.isHittable { app.swipeDown() }
        originalChild.tap()
        let correct = app.staticTexts["Richtig!"]
        for _ in 0..<8 where !correct.isHittable { app.swipeUp() }
        XCTAssertTrue(correct.isHittable, "Resetting Mika must preserve the other child's answer history.")
    }

    func testEasyModeSupportsTapAnswers() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--english"]
        app.launch()

        XCTAssertTrue(app.staticTexts["What's the Time, Kids?"].waitForExistence(timeout: 5))
        let answer = app.buttons
            .matching(NSPredicate(format: "identifier BEGINSWITH 'answer-choice-'"))
            .firstMatch
        XCTAssertTrue(answer.waitForExistence(timeout: 3))
        XCTAssertTrue(answer.isHittable, "Tap answers must be visible without scrolling on a phone")
        answer.tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["answer-feedback"]
                .waitForExistence(timeout: 3)
        )
    }

    func testCorrectAnswerShowsRewardAndNextQuestion() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--english"]
        app.launch()

        let correctAnswer = app.buttons["answer-choice-4-0"]
        for _ in 0..<3 where !correctAnswer.exists || !correctAnswer.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(correctAnswer.waitForExistence(timeout: 3))
        correctAnswer.tap()

        XCTAssertTrue(
            app.descendants(matching: .any)["answer-feedback"]
                .waitForExistence(timeout: 3)
        )
        XCTAssertTrue(app.buttons["next-question-button"].exists)
    }

    private func scrollTo(_ element: XCUIElement, in app: XCUIApplication, fullyVisible: Bool = false) {
        func visibleBounds() -> ClosedRange<CGFloat> {
            let navigation = app.navigationBars.firstMatch
            let top = navigation.exists ? navigation.frame.maxY + 8 : app.frame.minY + 100
            let learnTab = app.buttons["learn-tab"]
            // Sheets cover the app's tab bar and can use the bottom of the screen.
            let bottom = learnTab.exists && learnTab.isHittable ? learnTab.frame.minY - 8 : app.frame.maxY - 12
            return top...max(top, bottom)
        }
        for _ in 0..<18 {
            var scrollDown = false
            var distance: CGFloat = 0.25
            if element.exists {
                let frame = element.frame, bounds = visibleBounds()
                if element.isHittable && !fullyVisible && frame.height > bounds.upperBound - bounds.lowerBound {
                    return
                }
                if element.isHittable && frame.minY >= bounds.lowerBound && frame.maxY <= bounds.upperBound {
                    return
                }
                if !frame.isEmpty && frame.minY < bounds.lowerBound {
                    scrollDown = true
                    distance = min(0.25, max(0.08, (bounds.lowerBound - frame.minY + 12) / app.frame.height))
                } else if !frame.isEmpty && frame.maxY > bounds.upperBound {
                    distance = min(0.25, max(0.08, (frame.maxY - bounds.upperBound + 12) / app.frame.height))
                }
            }
            // Short drags can place long consent rows inside a compact viewport;
            // full-screen swipes can oscillate past the same row in both directions.
            let startY: CGFloat = scrollDown ? 0.4 : 0.75
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: startY))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: startY + (scrollDown ? distance : -distance)))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.1)
        }
        XCTFail("Control did not become visible: \(element.identifier)")
    }

    func testParentSettingsOpenDirectly() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--english"]
        app.launch()

        app.buttons["parent-settings-button"].tap()
        scrollTo(app.segmentedControls["language-picker"], in: app)
        XCTAssertTrue(app.segmentedControls["language-picker"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.textFields["parent-gate-answer"].exists)
    }

    func testIssueReportingLinkIsReachableWithoutAParentGate() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--english"]
        app.launch()

        app.buttons["parent-settings-button"].tap()
        let reportLink = app.descendants(matching: .any)["report-issue-link"]
        for _ in 0..<8 where !reportLink.exists || !reportLink.isHittable {
            app.swipeUp()
        }

        XCTAssertTrue(reportLink.waitForExistence(timeout: 3))
        XCTAssertTrue(reportLink.isHittable)
        XCTAssertFalse(app.textFields["parent-gate-answer"].exists)
    }

    func testLanguageChoicePersistsAcrossRelaunch() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--english"]
        app.launch()

        app.buttons["parent-settings-button"].tap()
        let languagePicker = app.segmentedControls["language-picker"]
        scrollTo(languagePicker, in: app, fullyVisible: true)
        XCTAssertTrue(languagePicker.waitForExistence(timeout: 3))
        languagePicker.buttons["Deutsch"].tap()

        app.terminate()
        app.launchArguments = ["--ui-testing", "--ui-testing-preserve-state"]
        app.launch()

        XCTAssertTrue(app.staticTexts["Wie spät ist es, Kinder?"].waitForExistence(timeout: 5))
    }

    func testEarnedProgressPersistsAcrossRelaunch() throws {
        let app = XCUIApplication()
        app.launchArguments = [
            "--ui-testing", "--english", "--ui-testing-persist-progress"
        ]
        app.launch()

        let correctAnswer = app.buttons["answer-choice-4-0"]
        for _ in 0..<3 where !correctAnswer.exists || !correctAnswer.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(correctAnswer.waitForExistence(timeout: 3))
        correctAnswer.tap()
        XCTAssertTrue(app.staticTexts["Stars: 3"].waitForExistence(timeout: 3))

        app.terminate()
        app.launchArguments = [
            "--ui-testing", "--english", "--ui-testing-persist-progress",
            "--ui-testing-preserve-state"
        ]
        app.launch()

        XCTAssertTrue(app.staticTexts["Stars: 3"].waitForExistence(timeout: 5))

        // A final non-preserving launch clears the test-only progress record.
        app.terminate()
        app.launchArguments = [
            "--ui-testing", "--english", "--ui-testing-persist-progress"
        ]
        app.launch()
        XCTAssertTrue(app.staticTexts["Stars: 0"].waitForExistence(timeout: 5))
    }

    func testNextQuestionStaysVisibleAboveNavigationInGermanAndEnglish() throws {
        for language in ["de", "en"] {
            let app = XCUIApplication()
            app.launchArguments = ["--ui-testing",
                "-AppleLanguages", "(\(language))", "-parent.language", language,
                "-parent.follows-device-language", "NO"]
            if language == "en" { app.launchArguments.append("--english") }
            app.launch()
            XCTAssertEqual(app.tabBars.count, 0, "The custom navigation must be the only tab bar")
            let correct = app.buttons["answer-choice-4-0"]
            XCTAssertTrue(correct.waitForExistence(timeout: 5))
            correct.tap()
            let next = app.buttons["next-question-button"]
            let navigationBar = app.descendants(matching: .any)["main-tab-bar"]
            XCTAssertTrue(next.waitForExistence(timeout: 5))
            XCTAssertTrue(next.isHittable, "Next must be visible without scrolling")
            XCTAssertLessThanOrEqual(next.frame.maxY, navigationBar.frame.minY + 1)
            let explanation = app.staticTexts["answer-explanation"]
            let feedback = app.staticTexts["answer-feedback"]
            // The top-bar buttons mark the bottom of the navigation area. On
            // newer iOS versions the bar itself is not always exposed to
            // accessibility while content scrolls underneath it.
            let topBarButton = app.buttons["parent-settings-button"]
            let fullyReadable = NSPredicate { _, _ in
                explanation.exists && feedback.exists && topBarButton.exists
                    && explanation.frame.maxY <= next.frame.minY
                    && feedback.frame.minY >= topBarButton.frame.maxY
            }
            expectation(for: fullyReadable, evaluatedWith: nil)
            waitForExpectations(timeout: 5)
            XCTAssertTrue(explanation.isHittable)
            let screenshot = XCTAttachment(screenshot: app.screenshot())
            screenshot.name = "visible-next-\(language)"
            screenshot.lifetime = .keepAlways
            add(screenshot)
            next.tap()
            XCTAssertFalse(next.exists)
            XCTAssertFalse(app.staticTexts["answer-feedback"].exists)
            let answersReady = NSPredicate { _, _ in
                let answers = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "answer-choice-")).allElementsBoundByIndex
                return answers.count == 4 && answers.allSatisfy(\.isEnabled)
            }
            expectation(for: answersReady, evaluatedWith: nil)
            waitForExpectations(timeout: 4)
            app.terminate()
        }
    }
}
