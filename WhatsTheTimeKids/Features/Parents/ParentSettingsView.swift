//
//  ParentSettingsView.swift
//  WhatsTheTimeKids
//
//  Created by Alex Dess.
//  Modified by Beer_Koala.
//

import SwiftUI

struct ParentSettingsView: View {
    @Bindable var preferences: ParentPreferences
    var learningViewModel: LearningViewModel? = nil
    let onDone: () -> Void

    @State private var showingResetJourney = false

    var body: some View {
        NavigationStack {
            Form {
                if let model = learningViewModel, let journeys = model.journeys {
                    Section(copy(de: "Lernreise", en: "Learning journey", ru: "Путь обучения")) {
                        LabeledContent(copy(de: "Aktives Kind", en: "Selected child", ru: "Выбранный ребёнок"), value: journeys.selected.name)
                        Button(copy(de: "Lernreise zurücksetzen", en: "Reset journey", ru: "Сбросить путь"), role: .destructive) {
                            showingResetJourney = true
                        }
                        .accessibilityIdentifier("reset-journey")
                        .confirmationDialog(copy(de: "Lernreise von \(journeys.selected.name) zurücksetzen?", en: "Reset \(journeys.selected.name)'s journey?", ru: "Сбросить путь для \(journeys.selected.name)?"), isPresented: $showingResetJourney, titleVisibility: .visible) {
                            Button(copy(de: "Diese Lernreise löschen", en: "Erase this journey", ru: "Стереть этот путь"), role: .destructive) { model.resetJourney() }
                        } message: {
                            Text(copy(de: "Sterne, Fortschritt und Antworten dieses Kindes werden gelöscht. Andere Kinder behalten ihre Lernreise.", en: "This child's stars, progress and answers will be erased. Other children's journeys are kept.", ru: "Звёзды, прогресс и ответы этого ребёнка будут удалены. Пути других детей сохранятся."))
                        }
                    }
                }
                Section(copy(de: "Sprache", en: "Language", ru: "Язык")) {
                    Toggle(copy(de: "Gerätesprache verwenden", en: "Use device language", ru: "Язык устройства"), isOn: $preferences.followsDeviceLanguage)
                        .accessibilityIdentifier("device-language-toggle")
                    if !preferences.followsDeviceLanguage {
                    Picker(copy(de: "Sprache des Kindes", en: "Child's language", ru: "Язык ребёнка"), selection: $preferences.language) {
                        Text("Deutsch").tag(InterfaceLanguage.german)
                        Text("English").tag(InterfaceLanguage.english)
                        Text("Русский").tag(InterfaceLanguage.russian)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("language-picker")
                    }
                }

                Section {
                    Toggle(copy(de: "Wie auf dem Gerät", en: "Use device setting", ru: "Как на устройстве"),
                           isOn: $preferences.followsDeviceClockFormat)
                        .accessibilityIdentifier("device-clock-format-toggle")
                    if !preferences.followsDeviceClockFormat {
                        Toggle(copy(de: "24-Stunden-Format", en: "24-hour format", ru: "24-часовой формат"),
                               isOn: $preferences.uses24HourClock)
                            .accessibilityIdentifier("24-hour-clock-toggle")
                    }
                } header: {
                    Text(copy(de: "Uhr", en: "Clock", ru: "Часы"))
                } footer: {
                    Text(preferences.uses24HourClock
                         ? copy(de: "Aufgaben zeigen Zeiten von 0:00 bis 23:59, zum Beispiel 16:30.",
                                en: "Questions use times from 0:00 to 23:59, for example 16:30.",
                                ru: "В заданиях время от 0:00 до 23:59, например 16:30.")
                         : copy(de: "Aufgaben zeigen Zeiten von 1:00 bis 12:59, zum Beispiel 4:30.",
                                en: "Questions use times from 1:00 to 12:59, for example 4:30.",
                                ru: "В заданиях время от 1:00 до 12:59, например 4:30."))
                }

                Section(copy(de: "Rechtliches & Datenschutz", en: "Legal & privacy", ru: "Правовая информация и конфиденциальность")) {
                    NavigationLink(copy(de: "Datenschutz dieser App", en: "This app's privacy policy", ru: "Политика конфиденциальности приложения")) {
                        AppPrivacyNoticeView(language: preferences.language)
                    }
                    Link(
                        copy(de: "Apple Datenschutz", en: "Apple privacy", ru: "Конфиденциальность Apple"),
                        destination: URL(string: "https://www.apple.com/legal/privacy/")!
                    )
                }

                if ProjectLinks.hasPublishedRepository {
                    Section {
                    Link(
                        destination: ProjectLinks.repository,
                        label: {
                            Label(
                                copy(de: "Quellcode auf GitHub", en: "Source code on GitHub", ru: "Исходный код на GitHub"),
                                systemImage: "chevron.left.forwardslash.chevron.right"
                            )
                        }
                    )
                    Link(
                        destination: ProjectLinks.issueTracker,
                        label: {
                            Label(
                                copy(de: "Problem auf GitHub melden", en: "Report an issue on GitHub", ru: "Сообщить о проблеме на GitHub"),
                                systemImage: "exclamationmark.bubble"
                            )
                        }
                    )
                    .accessibilityIdentifier("report-issue-link")
                    Link(
                        destination: ProjectLinks.privateSecurityReport,
                        label: {
                            Label(
                                copy(de: "Sicherheitsproblem privat melden", en: "Report a security issue privately", ru: "Сообщить об уязвимости конфиденциально"),
                                systemImage: "lock.shield"
                            )
                        }
                    )
                } header: {
                    Text(copy(de: "Open Source & Hilfe", en: "Open source & help", ru: "Открытый код и помощь"))
                } footer: {
                    Text(copy(
                        de: "„Wie spät ist es, Kinder?“ ist ein Open-Source-Experiment. GitHub-Issues sind öffentlich. Dort niemals Namen oder andere Daten eines Kindes einfügen. Sicherheitslücken bitte nur über die private Meldung senden.",
                        en: "What's the Time, Kids? is an open-source experiment. GitHub issues are public. Never include names or other child data. Please use the private report for security vulnerabilities.", ru: "«Который час, дети?» — экспериментальный проект с открытым кодом. Задачи (issues) на GitHub публичны. Никогда не указывайте там имена или другие данные ребёнка. Об уязвимостях сообщайте через закрытую форму."
                    ))
                }
                }

                Section {
                    LabeledContent(copy(de: "App-Version", en: "App version", ru: "Версия приложения")) {
                        Text(versionDescription)
                            .monospacedDigit()
                    }
                }
            }
            .navigationTitle(copy(de: "Einstellungen", en: "Settings", ru: "Настройки"))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(copy(de: "Fertig", en: "Done", ru: "Готово"), action: onDone)
                        .accessibilityIdentifier("settings-done-button")
                }
            }
        }
    }

    private var versionDescription: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "–"
        return "\(version) (\(build))"
    }

    private func copy(de: String, en: String, ru: String) -> String {
        preferences.language.pick(de: de, en: en, ru: ru)
    }
}

/// A short summary in the child's language, followed by the full notice
/// (PRIVACY.md, bundled with the app).
struct AppPrivacyNoticeView: View {
    let language: InterfaceLanguage

    private var paragraphs: [String] {
        guard let url = Bundle.main.url(forResource: "PRIVACY", withExtension: "md"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return text.components(separatedBy: "\n\n").filter { !$0.isEmpty }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Label {
                    Text(language.pick(
                        de: "Die App funktioniert vollständig auf diesem Gerät. Namen, Fortschritt und Antworten bleiben hier. Es gibt kein Konto, keine Werbung, kein Tracking und keine Datenübertragung. Das Vorlesen nutzt die Stimmen von iOS auf dem Gerät.",
                        en: "The app works entirely on this device. Names, progress and answers stay here. There is no account, no advertising, no tracking and no data transfer. Reading aloud uses the iOS voices on the device.",
                        ru: "Приложение полностью работает на этом устройстве. Имена, прогресс и ответы остаются здесь. Нет аккаунта, рекламы, отслеживания и передачи данных. Для чтения вслух используются голоса iOS на устройстве."))
                } icon: {
                    Image(systemName: "lock.shield.fill").foregroundStyle(.indigo)
                }
                if language != .english {
                    Text(language.pick(
                        de: "Der vollständige Hinweis liegt auf Englisch vor.",
                        en: "",
                        ru: "Полный текст политики доступен на английском."))
                        .foregroundStyle(.secondary)
                }
                ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, paragraph in
                    if paragraph.hasPrefix("#") {
                        Text(paragraph.drop(while: { $0 == "#" || $0 == " " }))
                            .font(.headline)
                    } else {
                        Text((try? AttributedString(markdown: paragraph.replacingOccurrences(of: "\n", with: " ")))
                             ?? AttributedString(paragraph))
                    }
                }
            }
            .textSelection(.enabled)
            .padding()
        }
        .navigationTitle(language.pick(de: "Datenschutz", en: "Privacy", ru: "Конфиденциальность"))
        .accessibilityIdentifier("app-privacy-notice")
    }
}
