//
//  WhatsTheTimeKidsApp.swift
//  WhatsTheTimeKids
//
//  Created by Alex Dess.
//  Modified by Beer_Koala.
//

import SwiftUI

@main
@MainActor
struct WhatsTheTimeKidsApp: App {
    @State private var preferences: ParentPreferences
    @State private var learningViewModel: LearningViewModel

    init() {
        let preferences = ParentPreferences()

        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        let isUITesting = arguments.contains("--ui-testing")
        let persistsProgressDuringUITest = arguments.contains("--ui-testing-persist-progress")
        let preservesUITestState = arguments.contains("--ui-testing-preserve-state")
        preferences.resetForUITesting()
        let progressStore = !isUITesting || persistsProgressDuringUITest
            ? LearningProgressStore()
            : nil
        if isUITesting, persistsProgressDuringUITest, !preservesUITestState {
            progressStore?.clear()
        }
        let lessonSeed = isUITesting
            ? LearningViewModel.deterministicSeed
            : UInt64.random(in: UInt64.min...UInt64.max)
        let journeyDefaults: UserDefaults? = isUITesting && !persistsProgressDuringUITest ? nil : .standard
        if isUITesting, persistsProgressDuringUITest, !preservesUITestState {
            journeyDefaults?.removeObject(forKey: ChildJourneyStore.storageKey)
        }
        #else
        let progressStore: LearningProgressStore? = LearningProgressStore()
        let lessonSeed = UInt64.random(in: UInt64.min...UInt64.max)
        let journeyDefaults: UserDefaults? = .standard
        #endif

        let journeys = ChildJourneyStore(defaults: journeyDefaults, initialProgress: progressStore?.load(),
            defaultName: preferences.language.pick(de: "Mein Zeitheld", en: "My Time Hero", ru: "Мой Герой времени"))
        _preferences = State(initialValue: preferences)
        _learningViewModel = State(initialValue: LearningViewModel(
            language: preferences.language.learningLanguage,
            startingLevel: .fullHour,
            seed: lessonSeed,
            uses24HourClock: preferences.uses24HourClock,
            progressStore: progressStore,
            journeys: journeys
        ))
    }

    var body: some Scene {
        WindowGroup {
            RootView(preferences: preferences, learningViewModel: learningViewModel)
        }
    }
}

extension InterfaceLanguage {
    var learningLanguage: LearningLanguage {
        switch self {
        case .german: .german
        case .english: .english
        case .russian: .russian
        }
    }
}

extension LearningLanguage {
    var interfaceLanguage: InterfaceLanguage {
        switch self {
        case .german: .german
        case .english: .english
        case .russian: .russian
        }
    }
}
