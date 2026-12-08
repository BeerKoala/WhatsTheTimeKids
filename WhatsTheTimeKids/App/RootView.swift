//
//  RootView.swift
//  WhatsTheTimeKids
//
//  Created by Alex Dess.
//  Modified by Beer_Koala.
//

import SwiftUI

@MainActor
struct RootView: View {
    @Bindable var preferences: ParentPreferences
    @Bindable var learningViewModel: LearningViewModel

    enum Tab {
        static let learn = 0
        static let journey = 1
        static let spin = 2
    }

    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedTab = Tab.learn
    @State private var showingParentSettings = false
    @State private var freestyleTime = ClockTime.now()

    var body: some View {
        configuredTabs
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    preferences.refreshDeviceLanguage()
                    preferences.refreshDeviceClockFormat()
                }
            }
            .onChange(of: preferences.uses24HourClock) { _, enabled in
                learningViewModel.setUses24HourClock(enabled)
            }
            .onChange(of: preferences.language) { _, language in
                learningViewModel.setLanguage(language.learningLanguage)
            }
    }

    // Smaller opaque view expressions keep Xcode 26.2 type checking bounded.
    private var configuredTabs: some View {
        VStack(spacing: 0) {
            // Keep scrollable content above the fixed controls. The custom
            // navigation below is the only tab bar.
            tabs
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
            VStack(spacing: 0) {
                if selectedTab == Tab.learn, learningViewModel.canContinue {
                    LearningNextQuestionControl(viewModel: learningViewModel)
                }
                MainTabBar(
                    selection: $selectedTab,
                    language: learningViewModel.language
                )
            }
        }
        .background(learningViewModel.question.heroTheme.palette.background.ignoresSafeArea())
        .tint(.indigo)
        // WhatsTheTimeKids uses a fixed, bright learning palette. Keeping the app in a
        // light appearance prevents system controls from silently switching to
        // dark surfaces while the teaching text remains dark blue.
        .preferredColorScheme(.light)
        .sheet(isPresented: $showingParentSettings) {
            ParentSettingsView(
                preferences: preferences,
                learningViewModel: learningViewModel
            ) {
                showingParentSettings = false
            }
        }
    }

    @ViewBuilder
    private var tabs: some View {
        switch selectedTab {
        case Tab.learn:
            NavigationStack {
                LearningView(
                    viewModel: learningViewModel,
                    showsNextQuestionControl: false
                )
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            selectedTab = Tab.journey
                        } label: {
                            Label(learningViewModel.journeys?.selected.name ?? copy(de: "Meine Lernreise", en: "My journey", ru: "Мой путь"), systemImage: "person.crop.circle")
                                .lineLimit(1)
                        }
                        .accessibilityIdentifier("current-child-button")
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { showingParentSettings = true } label: {
                            Image(systemName: "gearshape.fill")
                        }
                        .accessibilityLabel(copy(de: "Einstellungen", en: "Settings", ru: "Настройки"))
                        .accessibilityIdentifier("parent-settings-button")
                    }
                }
            }
        case Tab.spin:
            FreestyleClockView(
                time: $freestyleTime,
                theme: learningViewModel.question.heroTheme,
                language: learningViewModel.language
            )
        default:
            JourneyView(
                model: learningViewModel,
                onLearn: { selectedTab = Tab.learn },
                onSettings: { showingParentSettings = true }
            )
        }
    }

    private func copy(de: String, en: String, ru: String) -> String {
        learningViewModel.language.pick(de: de, en: en, ru: ru)
    }
}

private struct MainTabBar: View {
    @Binding var selection: Int
    let language: LearningLanguage

    var body: some View {
        HStack(spacing: 8) {
            tabButton(
                index: RootView.Tab.learn,
                title: copy(de: "Uhr lernen", en: "Learn", ru: "Учиться"),
                systemImage: "clock.fill",
                accessibilityIdentifier: "learn-tab"
            )
            tabButton(index: RootView.Tab.journey, title: copy(de: "Lernreise", en: "Journey", ru: "Путь"),
                      systemImage: "map.fill", accessibilityIdentifier: "journey-tab")
            tabButton(index: RootView.Tab.spin, title: copy(de: "Dreh mal", en: "Spin it", ru: "Покрути"),
                      systemImage: "hand.draw.fill", accessibilityIdentifier: "freestyle-tab")
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 6)
        .background {
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                Color.white.opacity(0.28)
            }
                .ignoresSafeArea(edges: .bottom)
        }
        .overlay(alignment: .top) {
            Divider()
        }
        .shadow(color: .black.opacity(0.08), radius: 10, y: -3)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("main-tab-bar")
    }

    private func tabButton(
        index: Int,
        title: String,
        systemImage: String,
        accessibilityIdentifier: String
    ) -> some View {
        Button {
            selection = index
        } label: {
            VStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 22, weight: .bold))
                Text(title)
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
            }
            .foregroundStyle(
                selection == index
                    ? Color.indigo
                    : Color(red: 0.20, green: 0.25, blue: 0.29)
            )
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(
                selection == index ? Color.indigo.opacity(0.13) : Color.clear,
                in: RoundedRectangle(cornerRadius: 18)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(accessibilityIdentifier)
        .accessibilityAddTraits(selection == index ? .isSelected : [])
    }

    private func copy(de: String, en: String, ru: String) -> String {
        language.pick(de: de, en: en, ru: ru)
    }
}
